// Copyright (c) 2026 XMAX.AI PTE. LTD.
#include "AudioTimelineBuffer.h"
#include <stdatomic.h>
#include <stdbool.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>
#include <mach/mach_time.h>

#define CAPACITY 1048576u
#define SEAM_BIT (UINT64_C(1) << 63)
_Static_assert(ATOMIC_LLONG_LOCK_FREE == 2, "Audio callbacks require lock-free 64-bit atomics");
_Static_assert(ATOMIC_INT_LOCK_FREE == 2, "Audio callbacks require lock-free delay updates");

typedef struct {
    _Atomic uint64_t stamp;
    _Atomic uint64_t stereo;
    _Atomic uint64_t epoch;
} Slot;

typedef struct {
    uint64_t next;
    uint64_t checkedThrough;
    uint32_t run;
} SeamState;

struct AudioTimelineBuffer {
    Slot slots[CAPACITY];
    _Atomic uint64_t epoch;
    /// Exclusive end of the samples already claimed by the output callback.
    _Atomic uint64_t renderedThrough;
    _Atomic uint64_t clippedSamples;
    /// Render-owned mapping from device sample time to the producer's host-frame timeline.
    bool hasDeviceAnchor;
    double deviceAnchor;
    uint64_t hostAnchor;
    double sampleRate;
    double ticksToSeconds;
    /// The worker-written target hold in sample frames, limited to five seconds.
    _Atomic uint32_t targetDelay;
    /// Worker-written Float32 bits; integer atomics keep gain updates lock-free on both architectures.
    _Atomic uint32_t targetGainBits;
    /// Gain ramp state belongs exclusively to the serialized render callback.
    float currentGain;
    float renderTargetGain;
    uint32_t gainRemaining;
    /// Render-owned read positions; only the serialized AudioUnit callback accesses these fields.
    uint32_t currentDelay;
    uint32_t previousDelay;
    /// Remaining crossfade frames; source samples remain fixed on their automatic timeline.
    uint32_t fadeRemaining;
    /// The last reset observed by the render callback, preventing crossfades into old sessions.
    uint64_t renderEpoch;
    uint32_t seamFrames;
    SeamState currentSeam, previousSeam;
};

AudioTimelineBuffer* AudioTimelineBufferCreate(double sampleRate) {
    if (!isfinite(sampleRate) || sampleRate < 8000 || sampleRate > 192000) return NULL;
    AudioTimelineBuffer* buffer = calloc(1, sizeof(*buffer));
    if (!buffer) return NULL;
    buffer->sampleRate = sampleRate;
    mach_timebase_info_data_t info;
    mach_timebase_info(&info);
    buffer->ticksToSeconds = (double)info.numer / (double)info.denom / 1e9;
    for (uint32_t i = 0; i < CAPACITY; ++i) {
        atomic_init(&buffer->slots[i].stamp, 0);
        atomic_init(&buffer->slots[i].stereo, 0);
        atomic_init(&buffer->slots[i].epoch, 0);
    }
    atomic_init(&buffer->epoch, 1);
    atomic_init(&buffer->renderedThrough, 0);
    atomic_init(&buffer->clippedSamples, 0);
    atomic_init(&buffer->targetDelay, 0);
    float unity = 1;
    uint32_t unityBits;
    memcpy(&unityBits, &unity, sizeof(unityBits));
    atomic_init(&buffer->targetGainBits, unityBits);
    return buffer;
}

void AudioTimelineBufferDestroy(AudioTimelineBuffer* buffer) { free(buffer); }
void AudioTimelineBufferReset(AudioTimelineBuffer* buffer) { if (buffer) atomic_fetch_add(&buffer->epoch, 1); }

void AudioTimelineBufferSetPlaybackDelay(AudioTimelineBuffer* buffer, double seconds) {
    if (!buffer) return;
    double delay = isfinite(seconds) ? fmin(5, fmax(0, seconds)) : 0;
    atomic_store(&buffer->targetDelay, (uint32_t)llround(delay * buffer->sampleRate));
}

void AudioTimelineBufferSetOutputGain(AudioTimelineBuffer* buffer, float gain) {
    if (!buffer || !isfinite(gain)) return;
    float bounded = fminf(AUDIO_TIMELINE_BUFFER_MAX_OUTPUT_GAIN, fmaxf(0, gain));
    uint32_t bits;
    memcpy(&bits, &bounded, sizeof(bits));
    atomic_store(&buffer->targetGainBits, bits);
}

/// Reads one timestamp-tagged stereo slot; epoch changes and missing history always produce silence.
static bool ReadStereo(AudioTimelineBuffer* buffer, uint64_t frame, uint64_t epoch, float* samples, bool* seam) {
    Slot* slot = &buffer->slots[frame % CAPACITY];
    uint64_t stamp = atomic_load(&slot->stamp);
    uint64_t slotEpoch = atomic_load(&slot->epoch);
    uint64_t bits = atomic_load(&slot->stereo);
    if ((stamp & ~SEAM_BIT) != frame || slotEpoch != epoch || atomic_load(&slot->stamp) != stamp ||
        atomic_load(&slot->epoch) != epoch || atomic_load(&buffer->epoch) != epoch) {
        samples[0] = samples[1] = 0;
        return false;
    }
    if (seam) *seam = (stamp & SEAM_BIT) != 0;
    memcpy(samples, &bits, sizeof(bits));
    return true;
}

static void Write(AudioTimelineBuffer* buffer, uint64_t first, const float* samples, uint32_t frames, float gain, bool seam) {
    if (!buffer || !samples || frames > CAPACITY || first >= SEAM_BIT - frames) return;
    uint64_t epoch = atomic_load(&buffer->epoch);
    for (uint32_t i = 0; i < frames; ++i) {
        Slot* slot = &buffer->slots[(first + i) % CAPACITY];
        float left = samples[i * 2] * gain, right = samples[i * 2 + 1] * gain;
        float stereo[2] = { isfinite(left) ? left : 0, isfinite(right) ? right : 0 };
        uint64_t bits;
        memcpy(&bits, stereo, sizeof(bits));
        atomic_store(&slot->stamp, UINT64_MAX);
        atomic_store(&slot->stereo, bits);
        atomic_store(&slot->epoch, epoch);
        atomic_store(&slot->stamp, (first + i) | ((seam && i == 0) ? SEAM_BIT : 0));
    }
}

void AudioTimelineBufferWrite(AudioTimelineBuffer* buffer, uint64_t first, const float* samples, uint32_t frames, float gain) {
    Write(buffer, first, samples, frames, gain, false);
}

uint32_t AudioTimelineBufferRead(AudioTimelineBuffer* buffer, uint64_t first, float* samples, uint32_t frames) {
    if (!samples || frames > CAPACITY) return 0;
    memset(samples, 0, (size_t)frames * 2 * sizeof(float));
    if (!buffer || frames > CAPACITY || first > UINT64_MAX - frames) return 0;
    uint64_t epoch = atomic_load(&buffer->epoch);
    uint32_t found = 0;
    for (uint32_t i = 0; i < frames; ++i) {
        found += ReadStereo(buffer, first + i, epoch, samples + i * 2, NULL);
    }
    return found;
}

void AudioTimelineBufferSchedule(AudioTimelineBuffer* buffer, double seconds, const float* samples, uint32_t frames) {
    AudioTimelineBufferSchedulePacket(buffer, seconds, samples, frames, false);
}

void AudioTimelineBufferSchedulePacket(AudioTimelineBuffer* buffer, double seconds, const float* samples, uint32_t frames, bool seam) {
    if (!buffer || !isfinite(seconds) || seconds < 0 || seconds * buffer->sampleRate >= (double)INT64_MAX) return;
    Write(buffer, (uint64_t)llround(seconds * buffer->sampleRate), samples, frames, 1, seam);
}

void AudioTimelineBufferEnableSeamSmoothing(AudioTimelineBuffer* buffer) {
    if (buffer) buffer->seamFrames = (uint32_t)llround(buffer->sampleRate * 0.002);
}

/// Tracks PCM runs while looking ahead at most 2 ms for a gap or explicit seam.
/// The scan only advances across buffered samples; the render callback never modifies them.
static bool ReadPlayout(AudioTimelineBuffer* buffer, uint64_t frame, uint64_t epoch,
                        SeamState* state, float* samples) {
    bool seam = false;
    bool found = ReadStereo(buffer, frame, epoch, samples, &seam);
    uint32_t length = buffer->seamFrames;
    if (!length) return found;
    if (!found) {
        *state = (SeamState){0};
        return false;
    }
    if (seam || state->next != frame) {
        state->run = 0;
        state->checkedThrough = frame + 1;
    }
    state->next = frame + 1;
    if (state->checkedThrough <= frame) state->checkedThrough = frame + 1;
    while (state->checkedThrough - frame < length) {
        uint64_t next = state->checkedThrough;
        Slot* slot = &buffer->slots[next % CAPACITY];
        if (atomic_load(&slot->stamp) != next || atomic_load(&slot->epoch) != epoch) break;
        ++state->checkedThrough;
    }
    float gain = (float)fmin(state->run, state->checkedThrough - frame - 1) / (float)(length - 1);
    samples[0] *= gain;
    samples[1] *= gain;
    if (state->run < length - 1) ++state->run;
    return true;
}

double AudioTimelineBufferRenderedThrough(const AudioTimelineBuffer* buffer) {
    return buffer ? (double)atomic_load(&buffer->renderedThrough) / buffer->sampleRate : 0;
}

uint64_t AudioTimelineBufferTakeClippedSamples(AudioTimelineBuffer* buffer) {
    return buffer ? atomic_exchange(&buffer->clippedSamples, 0) : 0;
}

/// Keep contiguous device callbacks contiguous, even when host timestamp rounding varies.
static uint64_t RenderStart(AudioTimelineBuffer* buffer, const AudioTimeStamp* timeStamp) {
    uint64_t hostFrame = (uint64_t)llround((double)timeStamp->mHostTime * buffer->ticksToSeconds * buffer->sampleRate);
    double sample = timeStamp->mSampleTime;
    if (!(timeStamp->mFlags & kAudioTimeStampSampleTimeValid) || !isfinite(sample)) {
        buffer->hasDeviceAnchor = false;
        return hostFrame;
    }
    if (buffer->hasDeviceAnchor) {
        double delta = sample - buffer->deviceAnchor;
        double mapped = (double)buffer->hostAnchor + delta;
        if (delta >= 0 && isfinite(mapped) && fabs(mapped - (double)hostFrame) <= buffer->sampleRate) {
            return buffer->hostAnchor + (uint64_t)llround(delta);
        }
    }
    buffer->hasDeviceAnchor = true;
    buffer->deviceAnchor = sample;
    buffer->hostAnchor = hostFrame;
    return hostFrame;
}

OSStatus AudioTimelineBufferRender(void* context, AudioUnitRenderActionFlags* flags, const AudioTimeStamp* timeStamp,
                                  UInt32 bus, UInt32 frames, AudioBufferList* output) {
    (void)bus;
    AudioTimelineBuffer* buffer = context;
    if (!output) return kAudio_ParamError;
    for (UInt32 i = 0; i < output->mNumberBuffers; ++i) {
        if (output->mBuffers[i].mData) memset(output->mBuffers[i].mData, 0, output->mBuffers[i].mDataByteSize);
    }
    if (!buffer || !timeStamp || !(timeStamp->mFlags & kAudioTimeStampHostTimeValid) || output->mNumberBuffers != 1 ||
        !output->mBuffers[0].mData ||
        output->mBuffers[0].mDataByteSize < (size_t)frames * 2 * sizeof(float)) {
        if (flags) *flags |= kAudioUnitRenderAction_OutputIsSilence;
        return noErr;
    }
    uint64_t first = RenderStart(buffer, timeStamp);
    if (frames > CAPACITY || first > UINT64_MAX - frames) {
        if (flags) *flags |= kAudioUnitRenderAction_OutputIsSilence;
        return noErr;
    }
    atomic_store(&buffer->renderedThrough, first + frames);
    uint64_t epoch = atomic_load(&buffer->epoch);
    uint32_t target = atomic_load(&buffer->targetDelay);
    uint32_t fadeFrames = (uint32_t)llround(buffer->sampleRate * 0.02);
    uint32_t gainBits = atomic_load(&buffer->targetGainBits);
    float targetGain;
    memcpy(&targetGain, &gainBits, sizeof(targetGain));
    if (buffer->renderEpoch != epoch) {
        buffer->currentGain = buffer->renderTargetGain = targetGain;
        buffer->gainRemaining = 0;
    } else if (targetGain != buffer->renderTargetGain) {
        buffer->renderTargetGain = targetGain;
        buffer->gainRemaining = fadeFrames;
    }
    if (buffer->renderEpoch != epoch) {
        buffer->renderEpoch = epoch;
        buffer->currentSeam = buffer->previousSeam = (SeamState){0};
        buffer->currentDelay = buffer->previousDelay = target;
        buffer->fadeRemaining = 0;
    } else if (target != buffer->currentDelay) {
        buffer->previousSeam = buffer->currentSeam;
        buffer->currentSeam = (SeamState){0};
        buffer->previousDelay = buffer->currentDelay;
        buffer->currentDelay = target;
        buffer->fadeRemaining = fadeFrames;
    }
    uint32_t count = 0, clipped = 0;
    float* samples = output->mBuffers[0].mData;
    for (uint32_t i = 0; i < frames; ++i) {
        float current[2] = {0, 0}, previous[2] = {0, 0};
        uint64_t frame = first + i;
        bool found = frame >= buffer->currentDelay &&
            ReadPlayout(buffer, frame - buffer->currentDelay, epoch, &buffer->currentSeam, current);
        if (buffer->fadeRemaining) {
            bool hadPrevious = frame >= buffer->previousDelay &&
                ReadPlayout(buffer, frame - buffer->previousDelay, epoch, &buffer->previousSeam, previous);
            float progress = 1.0f - (float)buffer->fadeRemaining / (float)fadeFrames;
            samples[i * 2] = previous[0] * (1 - progress) + current[0] * progress;
            samples[i * 2 + 1] = previous[1] * (1 - progress) + current[1] * progress;
            --buffer->fadeRemaining;
            found = found || hadPrevious;
        } else {
            samples[i * 2] = current[0];
            samples[i * 2 + 1] = current[1];
        }
        if (buffer->gainRemaining) {
            buffer->currentGain += (buffer->renderTargetGain - buffer->currentGain) / (float)buffer->gainRemaining;
            --buffer->gainRemaining;
        }
        for (uint32_t channel = 0; channel < 2; ++channel) {
            float value = samples[i * 2 + channel] * buffer->currentGain;
            clipped += fabsf(value) > 1;
            samples[i * 2 + channel] = fminf(1, fmaxf(-1, value));
        }
        count += found;
    }
    if (clipped) atomic_fetch_add(&buffer->clippedSamples, clipped);
    if (!count && flags) *flags |= kAudioUnitRenderAction_OutputIsSilence;
    return noErr;
}
