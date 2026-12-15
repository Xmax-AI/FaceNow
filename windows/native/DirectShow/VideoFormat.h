//
//  VideoFormat.h
//  FaceNow
//

#pragma once
#include <algorithm>
#include <array>
#include <cstdint>
#include <limits>

namespace FaceNowDirectShow {
enum class Pixel { RGB32, NV12, YUY2 };
inline constexpr Pixel Pixels[] = {Pixel::RGB32, Pixel::NV12, Pixel::YUY2};

struct Size {
    UINT width, height;
    bool operator==(Size other) const { return width == other.width && height == other.height; }
};

// Keep the publisher's actual format first. Always offer common capture sizes,
// including portrait, even when the camera is only displaying the waiting image.
inline constexpr Size StandardSizes[] = {
    {1920, 1080}, {1280, 720}, {640, 480}, {640, 360}, {960, 540},
    {1080, 1920}, {720, 1280}, {480, 640}, {1408, 1408}, {1152, 1536}, {1536, 1152}
};
inline constexpr int PixelCount = static_cast<int>(std::size(Pixels));
inline constexpr REFERENCE_TIME TicksPerSecond = 10'000'000;
inline constexpr REFERENCE_TIME FastestInterval = TicksPerSecond / 30;
inline constexpr REFERENCE_TIME SlowestInterval = TicksPerSecond;

struct Format {
    Size size;
    Pixel pixel = Pixel::RGB32;
    REFERENCE_TIME interval = FastestInterval;

    bool operator==(const Format& other) const {
        return size == other.size && pixel == other.pixel && interval == other.interval;
    }
    const GUID& Subtype() const {
        if (pixel == Pixel::NV12) return MEDIASUBTYPE_NV12;
        if (pixel == Pixel::YUY2) return MEDIASUBTYPE_YUY2;
        return MEDIASUBTYPE_RGB32;
    }
    WORD Bits() const { return pixel == Pixel::RGB32 ? 32 : pixel == Pixel::NV12 ? 12 : 16; }
    DWORD Compression() const { return pixel == Pixel::RGB32 ? BI_RGB : Subtype().Data1; }
    LONG Bytes() const { return static_cast<LONG>(size.width * size.height * Bits() / 8); }
    LONG BitRate(REFERENCE_TIME duration) const {
        auto rate = int64_t(Bytes()) * 8 * TicksPerSecond / duration;
        return static_cast<LONG>(std::min<int64_t>(rate, LONG_MAX));
    }
    HRESULT Write(CMediaType* type) const {
        *type = CMediaType{};
        auto info = reinterpret_cast<VIDEOINFOHEADER*>(type->AllocFormatBuffer(sizeof(VIDEOINFOHEADER)));
        if (!info) return E_OUTOFMEMORY;
        *info = {};
        info->AvgTimePerFrame = interval;
        info->dwBitRate = BitRate(interval);
        auto& bitmap = info->bmiHeader;
        bitmap.biSize = sizeof(BITMAPINFOHEADER);
        bitmap.biWidth = size.width;
        bitmap.biHeight = size.height;
        bitmap.biPlanes = 1;
        bitmap.biBitCount = Bits();
        bitmap.biCompression = Compression();
        bitmap.biSizeImage = Bytes();
        type->SetType(&MEDIATYPE_Video);
        type->SetSubtype(&Subtype());
        type->SetFormatType(&FORMAT_VideoInfo);
        type->SetSampleSize(Bytes());
        return S_OK;
    }
};

class Capabilities {
    std::array<Size, std::size(StandardSizes) + 1> sizes{};
    int count = 0;
public:
    explicit Capabilities(Size native) { Reset(native); }
    void Reset(Size native) {
        sizes[0] = native;
        count = 1;
        for (auto size : StandardSizes)
            if (!(size == native)) sizes[count++] = size;
    }
    Size Native() const { return sizes[0]; }
    int Count() const { return count * PixelCount; }
    Format At(int index) const { return {sizes[index / PixelCount], Pixels[index % PixelCount]}; }

    bool Read(const AM_MEDIA_TYPE& type, Format& result) const {
        if (type.majortype != MEDIATYPE_Video || type.formattype != FORMAT_VideoInfo ||
            type.cbFormat < sizeof(VIDEOINFOHEADER) || !type.pbFormat) return false;
        const auto& info = *reinterpret_cast<const VIDEOINFOHEADER*>(type.pbFormat);
        const auto& bitmap = info.bmiHeader;
        if (bitmap.biSize < sizeof(BITMAPINFOHEADER) || bitmap.biPlanes != 1 ||
            bitmap.biWidth <= 0 || bitmap.biHeight <= 0) return false;
        Size size{static_cast<UINT>(bitmap.biWidth), static_cast<UINT>(bitmap.biHeight)};
        if (std::find(sizes.begin(), sizes.begin() + count, size) == sizes.begin() + count) return false;
        auto interval = info.AvgTimePerFrame ? info.AvgTimePerFrame : FastestInterval;
        if (interval < FastestInterval || interval > SlowestInterval) return false;
        for (auto pixel : Pixels) {
            Format candidate{size, pixel, interval};
            if (candidate.Subtype() == type.subtype && candidate.Bits() == bitmap.biBitCount &&
                candidate.Compression() == bitmap.biCompression) {
                result = candidate;
                return true;
            }
        }
        return false;
    }
};

// Studio-range BT.601. DirectShow YUV is top-down. Average chroma over a
// horizontal pair for YUY2 and a 2x2 block for NV12. All offered sizes are even.
inline BYTE Luma(const BYTE* bgra) {
    return static_cast<BYTE>(16 + ((66 * bgra[2] + 129 * bgra[1] + 25 * bgra[0] + 128) >> 8));
}
inline void Chroma(int r, int g, int b, BYTE& u, BYTE& v) {
    u = static_cast<BYTE>((-38 * r - 74 * g + 112 * b + 32896) >> 8);
    v = static_cast<BYTE>((112 * r - 94 * g - 18 * b + 32896) >> 8);
}
inline void ConvertYuv(const BYTE* bgra, BYTE* output, const Format& format) {
    const auto [width, height] = format.size;
    if (format.pixel == Pixel::YUY2) {
        for (UINT i = 0; i < width * height; i += 2, bgra += 8, output += 4) {
            output[0] = Luma(bgra);
            output[2] = Luma(bgra + 4);
            auto pair = [&](int c) { return (bgra[c] + bgra[c + 4] + 1) >> 1; };
            Chroma(pair(2), pair(1), pair(0), output[1], output[3]);
        }
        return;
    }
    BYTE* uv = output + width * height;
    for (UINT y = 0; y < height; y += 2) {
        auto top = bgra + y * width * 4;
        auto bottom = top + width * 4;
        auto row = output + y * width;
        for (UINT x = 0; x < width; x += 2, top += 8, bottom += 8, uv += 2) {
            row[x] = Luma(top);
            row[x + 1] = Luma(top + 4);
            row[width + x] = Luma(bottom);
            row[width + x + 1] = Luma(bottom + 4);
            auto block = [&](int c) { return (top[c] + top[c + 4] + bottom[c] + bottom[c + 4] + 2) >> 2; };
            Chroma(block(2), block(1), block(0), uv[0], uv[1]);
        }
    }
}
}
