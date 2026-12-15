//
//  CameraFilter.cpp
//  FaceNow
//

#include <streams.h>
#include <ks.h>
#include <ksmedia.h>
#include <mfapi.h>
#include <mfidl.h>
#include <wil/resource.h>
#include <wil/com.h>
#include <wrl/client.h>
#include <new>
#include <optional>
#include "../CameraSource/FramePipe.h"
#include "../Identity.h"
#include "../CameraPlaceholder.h"
#include "VideoFormat.h"

namespace {
#ifdef FACENOW_DIRECTSHOW_PROTOTYPE
constexpr GUID FilterId = {0x98eecdf2, 0xd88c, 0x4638, {0xa9, 0x35, 0xf2, 0x27, 0x17, 0x56, 0xeb, 0x6f}};
constexpr wchar_t FilterName[] = L"FaceNow DirectShow Test";
constexpr UINT DefaultWidth = 1280, DefaultHeight = 720;
constexpr uint32_t Placeholder = 0xff303030;
#else
constexpr auto FilterId = DirectShowId;
constexpr auto& FilterName = CameraName;
constexpr UINT DefaultWidth = 1920, DefaultHeight = 1080;
#endif
using namespace FaceNowDirectShow;

class CameraPin final : public CSourceStream, public IAMStreamConfig, public IKsPropertySet {
    std::wstring endpoint;
    Capabilities capabilities{{DefaultWidth, DefaultHeight}};
    std::optional<Format> selected;
    Format connected{{DefaultWidth, DefaultHeight}};
    std::vector<BYTE> bgra;
    bool negotiating = false;
    std::optional<FramePipe> frames;
    FaceNowFrames::WaitingCanvas waiting;
    ULONGLONG startedAt = 0;
    REFERENCE_TIME nextSample = 0;

    Format Current() {
        return IsConnected() ? connected : selected.value_or(capabilities.At(0));
    }

    HRESULT RefreshFormat() {
#ifndef FACENOW_DIRECTSHOW_PROTOTYPE
        // Connected pins keep the format their downstream buffers were allocated for.
        if (IsConnected() || negotiating || selected) return S_OK;
        UINT nextWidth = DefaultWidth, nextHeight = DefaultHeight;
        try {
            FramePipe configuration;
            configuration.ConfigureEndpoint(endpoint);
            bool publisherMissing = false;
            if (!configuration.TryReadFormat(nextWidth, nextHeight, &publisherMissing) && !publisherMissing)
                return S_OK;
        } catch (const std::bad_alloc&) { return E_OUTOFMEMORY; }
        if (!(capabilities.Native() == Size{nextWidth, nextHeight})) {
            capabilities.Reset({nextWidth, nextHeight});
            IncrementTypeVersion();
        }
#endif
        return S_OK;
    }

public:
    CameraPin(CSource* filter, HRESULT* result) : CSourceStream(FilterName, result, filter, L"Capture") {
        if (FAILED(*result)) return;
        DWORD session = 0;
        if (!ProcessIdToSessionId(GetCurrentProcessId(), &session)) {
            *result = HRESULT_FROM_WIN32(GetLastError());
            return;
        }
#ifdef FACENOW_DIRECTSHOW_PROTOTYPE
        endpoint = L"FaceNow.DirectShow.Prototype." + std::to_wstring(session);
#else
        endpoint = DirectShowEndpoint(session);
#endif
    }

    DECLARE_IUNKNOWN;
    STDMETHODIMP NonDelegatingQueryInterface(REFIID iid, void** object) override {
        if (iid == IID_IAMStreamConfig) return GetInterface(static_cast<IAMStreamConfig*>(this), object);
        if (iid == IID_IKsPropertySet) return GetInterface(static_cast<IKsPropertySet*>(this), object);
        return CSourceStream::NonDelegatingQueryInterface(iid, object);
    }

    HRESULT GetMediaType(int index, CMediaType* type) override {
        CAutoLock lock(m_pLock);
        if (index < 0) return E_INVALIDARG;
        if (selected) return index == 0 ? selected->Write(type) : VFW_S_NO_MORE_ITEMS;
        if (index >= capabilities.Count()) return VFW_S_NO_MORE_ITEMS;
        return capabilities.At(index).Write(type);
    }

    HRESULT CheckMediaType(const CMediaType* type) override {
        CAutoLock lock(m_pLock);
        Format candidate{};
        if (!capabilities.Read(*type, candidate)) return VFW_E_TYPE_NOT_ACCEPTED;
        if (selected && !(candidate == *selected)) return VFW_E_TYPE_NOT_ACCEPTED;
        return S_OK;
    }

    HRESULT SetMediaType(const CMediaType* type) override {
        Format candidate{};
        if (!capabilities.Read(*type, candidate)) return VFW_E_TYPE_NOT_ACCEPTED;
        const auto [width, height] = candidate.size;
        try {
            bgra.resize(candidate.pixel == Pixel::RGB32 ? 0 : size_t(width) * height * 4);
        } catch (const std::bad_alloc&) { return E_OUTOFMEMORY; }
#ifndef FACENOW_DIRECTSHOW_PROTOTYPE
        HRESULT configured = waiting.Configure(width, height);
        if (FAILED(configured)) return configured;
#endif
        HRESULT result = CSourceStream::SetMediaType(type);
        if (SUCCEEDED(result)) connected = candidate;
        return result;
    }

    STDMETHODIMP Connect(IPin* input, const AM_MEDIA_TYPE* type) override {
        CAutoLock lock(m_pLock);
        HRESULT result = RefreshFormat();
        if (FAILED(result)) return result;
        auto restoreNegotiation = wil::scope_exit([&, previous = negotiating] { negotiating = previous; });
        negotiating = true;
        return CSourceStream::Connect(input, type);
    }

    STDMETHODIMP EnumMediaTypes(IEnumMediaTypes** types) override {
        CAutoLock lock(m_pLock);
        HRESULT result = RefreshFormat();
        return FAILED(result) ? result : CSourceStream::EnumMediaTypes(types);
    }

    HRESULT DecideBufferSize(IMemAllocator* allocator, ALLOCATOR_PROPERTIES* requested) override {
        requested->cBuffers = std::max<LONG>(requested->cBuffers, 1);
        requested->cbBuffer = std::max<LONG>(requested->cbBuffer, connected.Bytes());
        ALLOCATOR_PROPERTIES actual{};
        HRESULT result = allocator->SetProperties(requested, &actual);
        if (FAILED(result)) return result;
        return actual.cbBuffer >= connected.Bytes() && actual.cBuffers >= requested->cBuffers ? S_OK : E_FAIL;
    }

    HRESULT OnThreadCreate() override {
        try {
            frames.emplace().ConfigureEndpoint(endpoint);
        } catch (const std::bad_alloc&) { return E_OUTOFMEMORY; }
        startedAt = GetTickCount64();
        nextSample = 0;
        return S_OK;
    }

    HRESULT OnThreadDestroy() override {
        frames.reset();
        return S_OK;
    }

    HRESULT FillBuffer(IMediaSample* sample) override {
        BYTE* data = nullptr;
        HRESULT result = sample->GetPointer(&data);
        if (FAILED(result)) return result;
        if (sample->GetSize() < connected.Bytes()) return E_FAIL;

        const auto elapsed = static_cast<REFERENCE_TIME>(GetTickCount64() - startedAt) * 10'000;
        if (elapsed < nextSample) Sleep(static_cast<DWORD>((nextSample - elapsed + 9'999) / 10'000));
        try {
            const auto [width, height] = connected.size;
            const bool rgb = connected.pixel == Pixel::RGB32;
            // Draw RGB directly into the bottom-up DIB. YUV uses a reusable top-down canvas.
            const LONG stride = static_cast<LONG>(width * 4);
            auto top = rgb ? data + (height - 1) * stride : bgra.data();
            const LONG pitch = rgb ? -stride : stride;
            if (!frames->Draw(top, stride * height, pitch, width, height)) {
#ifdef FACENOW_DIRECTSHOW_PROTOTYPE
                std::fill_n(reinterpret_cast<uint32_t*>(rgb ? data : bgra.data()), width * height, Placeholder);
#else
                waiting.Draw(top, pitch);
#endif
            }
            if (!rgb) ConvertYuv(bgra.data(), data, connected);
        } catch (const std::bad_alloc&) { return E_OUTOFMEMORY; }

        auto start = std::max(nextSample, elapsed);
        nextSample = start + connected.interval;
        sample->SetTime(&start, &nextSample);
        sample->SetSyncPoint(TRUE);
        return sample->SetActualDataLength(connected.Bytes());
    }

    STDMETHODIMP SetFormat(AM_MEDIA_TYPE* type) override {
        if (!type) return E_POINTER;
        if (type->cbFormat && !type->pbFormat) return E_INVALIDARG;
        CAutoLock lock(m_pLock);
        HRESULT result = RefreshFormat();
        if (FAILED(result)) return result;
        Format requested{};
        if (!capabilities.Read(*type, requested)) return VFW_E_TYPE_NOT_ACCEPTED;
        const bool unchanged = IsConnected() && requested == connected;
        if (!unchanged && !IsStopped()) return VFW_E_NOT_STOPPED;

        // ReconnectEx may return success even if the receiver subsequently rejects
        // the type and the graph loses its original connection. Require explicit
        // acceptance before changing either the pin or its advertised format.
        if (IsConnected() && !unchanged && GetConnected()->QueryAccept(type) != S_OK)
            return VFW_E_INVALIDMEDIATYPE;

        auto previous = selected;
        selected = requested;
        IncrementTypeVersion();
        if (unchanged || !IsConnected()) return S_OK;

        result = m_pFilter->ReconnectPin(this, type);
        if (FAILED(result)) {
            selected = previous;
            IncrementTypeVersion();
        }
        return result;
    }

    STDMETHODIMP GetFormat(AM_MEDIA_TYPE** type) override {
        if (!type) return E_POINTER;
        *type = nullptr;
        CAutoLock lock(m_pLock);
        HRESULT result = RefreshFormat();
        if (FAILED(result)) return result;
        CMediaType format;
        result = Current().Write(&format);
        if (FAILED(result)) return result;
        *type = CreateMediaType(&format);
        return *type ? S_OK : E_OUTOFMEMORY;
    }

    STDMETHODIMP GetNumberOfCapabilities(int* count, int* size) override {
        if (!count || !size) return E_POINTER;
        CAutoLock lock(m_pLock);
        HRESULT result = RefreshFormat();
        if (FAILED(result)) return result;
        *count = capabilities.Count();
        *size = sizeof(VIDEO_STREAM_CONFIG_CAPS);
        return S_OK;
    }

    STDMETHODIMP GetStreamCaps(int index, AM_MEDIA_TYPE** type, BYTE* outputCaps) override {
        if (!type || !outputCaps) return E_POINTER;
        *type = nullptr;
        if (index < 0) return E_INVALIDARG;
        CAutoLock lock(m_pLock);
        // Sample the publisher once per enumeration, not on every format queried.
        if (index == 0) {
            HRESULT result = RefreshFormat();
            if (FAILED(result)) return result;
        }
        if (index >= capabilities.Count()) return S_FALSE;
        const auto mode = capabilities.At(index);
        CMediaType media;
        HRESULT result = mode.Write(&media);
        if (FAILED(result)) return result;
        *type = CreateMediaType(&media);
        if (!*type) return E_OUTOFMEMORY;
        VIDEO_STREAM_CONFIG_CAPS caps{};
        caps.guid = FORMAT_VideoInfo;
        caps.InputSize = caps.MinCroppingSize = caps.MaxCroppingSize = caps.MinOutputSize = caps.MaxOutputSize =
            {static_cast<LONG>(mode.size.width), static_cast<LONG>(mode.size.height)};
        caps.CropGranularityX = caps.CropGranularityY = caps.OutputGranularityX = caps.OutputGranularityY = 1;
        caps.MinFrameInterval = FastestInterval;
        caps.MaxFrameInterval = SlowestInterval;
        caps.MinBitsPerSecond = mode.BitRate(SlowestInterval);
        caps.MaxBitsPerSecond = mode.BitRate(FastestInterval);
        memcpy(outputCaps, &caps, sizeof(caps));
        return S_OK;
    }

    STDMETHODIMP Set(REFGUID, DWORD, void*, DWORD, void*, DWORD) override { return E_NOTIMPL; }

    STDMETHODIMP Get(REFGUID set, DWORD property, void*, DWORD, void* data, DWORD size, DWORD* returned) override {
        if (set != AMPROPSETID_Pin) return E_PROP_SET_UNSUPPORTED;
        if (property != AMPROPERTY_PIN_CATEGORY) return E_PROP_ID_UNSUPPORTED;
        if (!data && !returned) return E_POINTER;
        if (returned) *returned = sizeof(GUID);
        if (!data) return S_OK;
        if (size < sizeof(GUID)) return HRESULT_FROM_WIN32(ERROR_INSUFFICIENT_BUFFER);
        memcpy(data, &PIN_CATEGORY_CAPTURE, sizeof(GUID));
        return S_OK;
    }

    STDMETHODIMP QuerySupported(REFGUID set, DWORD property, DWORD* support) override {
        if (set != AMPROPSETID_Pin) return E_PROP_SET_UNSUPPORTED;
        if (property != AMPROPERTY_PIN_CATEGORY) return E_PROP_ID_UNSUPPORTED;
        if (!support) return E_POINTER;
        *support = KSPROPERTY_SUPPORT_GET;
        return S_OK;
    }
};

class CameraFilter final : public CSource {
public:
    CameraFilter(IUnknown* outer, HRESULT* result) : CSource(FilterName, outer, FilterId, result) {
        if (SUCCEEDED(*result)) new CameraPin(this, result); // CSource owns its pins.
    }

    static CUnknown* WINAPI Create(IUnknown* outer, HRESULT* result) {
        try { return new CameraFilter(outer, result); }
        catch (const std::bad_alloc&) { *result = E_OUTOFMEMORY; return nullptr; }
    }
};

HRESULT RegisterCaptureCategory(bool install, const wchar_t* cameraName = FilterName) {
    Microsoft::WRL::ComPtr<IFilterMapper2> mapper;
    HRESULT result = CoCreateInstance(CLSID_FilterMapper2, nullptr, CLSCTX_INPROC_SERVER, IID_PPV_ARGS(&mapper));
    if (FAILED(result)) return result;
    if (!install) return mapper->UnregisterFilter(&CLSID_VideoInputDeviceCategory, nullptr, FilterId);

    REGPINTYPES types[] = {
        {&MEDIATYPE_Video, &MEDIASUBTYPE_RGB32}, {&MEDIATYPE_Video, &MEDIASUBTYPE_NV12},
        {&MEDIATYPE_Video, &MEDIASUBTYPE_YUY2}
    };
    REGFILTERPINS2 pin{REG_PINFLAG_B_OUTPUT, 1, ARRAYSIZE(types), types, 0, nullptr, &PIN_CATEGORY_CAPTURE};
    REGFILTER2 filter{};
    filter.dwVersion = 2;
    filter.dwMerit = MERIT_DO_NOT_USE;
    filter.cPins2 = 1;
    filter.rgPins2 = &pin;
    return mapper->RegisterFilter(FilterId, cameraName, nullptr, &CLSID_VideoInputDeviceCategory, nullptr, &filter);
}
}

CFactoryTemplate g_Templates[] = {{FilterName, &FilterId, CameraFilter::Create, nullptr, nullptr}};
int g_cTemplates = ARRAYSIZE(g_Templates);

extern "C" BOOL WINAPI DllEntryPoint(HINSTANCE, ULONG, LPVOID);
BOOL WINAPI DllMain(HINSTANCE module, DWORD reason, LPVOID reserved) {
    return DllEntryPoint(module, reason, reserved);
}

static HRESULT RegisterServer(const wchar_t* cameraName) {
    HRESULT result = AMovieDllRegisterServer2(TRUE);
    if (FAILED(result)) return result;
    const HRESULT apartment = CoInitialize(nullptr);
    result = apartment;
    if (SUCCEEDED(apartment) || apartment == RPC_E_CHANGED_MODE) {
        result = RegisterCaptureCategory(true, cameraName);
        if (SUCCEEDED(apartment)) CoUninitialize();
    }
    if (FAILED(result)) AMovieDllRegisterServer2(FALSE);
    return result;
}

STDAPI DllRegisterServer() {
    return RegisterServer(FilterName);
}

STDAPI DllRegisterServerOverseas() {
#ifdef FACENOW_DIRECTSHOW_PROTOTYPE
    return RegisterServer(FilterName);
#else
    return RegisterServer(OverseasCameraName);
#endif
}

STDAPI DllUnregisterServer() {
    const HRESULT apartment = CoInitialize(nullptr);
    HRESULT result = apartment;
    if (SUCCEEDED(apartment) || apartment == RPC_E_CHANGED_MODE) {
        result = RegisterCaptureCategory(false);
        if (SUCCEEDED(apartment)) CoUninitialize();
    }
    if (FAILED(result) && result != HRESULT_FROM_WIN32(ERROR_FILE_NOT_FOUND) &&
        result != HRESULT_FROM_WIN32(ERROR_PATH_NOT_FOUND) && result != VFW_E_NOT_FOUND) return result;
    return AMovieDllRegisterServer2(FALSE);
}
