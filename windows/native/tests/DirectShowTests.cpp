// In-process capture against the actual sibling DLL. No COM registration, device
// selection, physical camera, screenshots or system settings are needed.
#include <windows.h>
#include <dshow.h>
#include <wrl/client.h>
#include <cstdio>
#include <memory>
#include <set>
#include <tuple>
#include <vector>
#include "../Identity.h"

using Microsoft::WRL::ComPtr;
namespace {
constexpr CLSID NullRendererId = {0xc1f400a4,0x3f08,0x11d3,{0x9f,0x0b,0x00,0x60,0x08,0x03,0x9e,0x37}};
constexpr CLSID GrabberId = {0xc1f400a0,0x3f08,0x11d3,{0x9f,0x0b,0x00,0x60,0x08,0x03,0x9e,0x37}};
// Qedit.h is not shipped in current Windows SDKs. Only these ISampleGrabber slots are used.
struct __declspec(uuid("6B652FFF-11FE-4fce-92AD-0266B5D7C78F")) Grabber : IUnknown {
    virtual HRESULT STDMETHODCALLTYPE SetOneShot(BOOL) = 0;
    virtual HRESULT STDMETHODCALLTYPE SetMediaType(const AM_MEDIA_TYPE*) = 0;
    virtual HRESULT STDMETHODCALLTYPE GetConnectedMediaType(AM_MEDIA_TYPE*) = 0;
    virtual HRESULT STDMETHODCALLTYPE SetBufferSamples(BOOL) = 0;
    virtual HRESULT STDMETHODCALLTYPE GetCurrentBuffer(long*, long*) = 0;
};
#define REQUIRE(x) do { if (!(x)) { std::fprintf(stderr, "DirectShow check failed at %d: %s\n", __LINE__, #x); throw 1; } } while (0)
#define OK(x) do { HRESULT hr_ = (x); if (hr_ != S_OK) { std::fprintf(stderr, "HRESULT 0x%08lX: %s\n", (ULONG)hr_, #x); throw 2; } } while (0)
struct Media {
    AM_MEDIA_TYPE* type = nullptr;
    ~Media() {
        if (!type) return;
        if (type->pUnk) type->pUnk->Release();
        CoTaskMemFree(type->pbFormat);
        CoTaskMemFree(type);
    }
    VIDEOINFOHEADER& Info() const {
        REQUIRE(type && type->formattype == FORMAT_VideoInfo && type->cbFormat >= sizeof(VIDEOINFOHEADER));
        return *reinterpret_cast<VIDEOINFOHEADER*>(type->pbFormat);
    }
};
ComPtr<IPin> Pin(IBaseFilter* filter, PIN_DIRECTION direction) {
    ComPtr<IEnumPins> pins;
    OK(filter->EnumPins(&pins));
    ComPtr<IPin> pin;
    PIN_DIRECTION actual;
    while (pins->Next(1, pin.ReleaseAndGetAddressOf(), nullptr) == S_OK) {
        OK(pin->QueryDirection(&actual));
        if (actual == direction) return pin;
    }
    throw 3;
}

// The publisher sends red above blue. Check edges as well as the center so
// vertical inversion, channel swaps, black borders and incorrect plane offsets fail.
bool Valid(const BYTE* bytes, int width, int height, WORD bits) {
    for (int x : {0, width / 2, width - 2}) for (int y : {0, height - 1}) {
        if (bits == 32) {
            const BYTE* pixel = bytes + ((height - 1 - y) * width + x) * 4;
            if (pixel[y ? 0 : 2] != 255 || pixel[y ? 2 : 0] != 0 || pixel[1] != 0) return false;
        } else {
            auto p = bytes + (y * width + x) * (bits == 12 ? 1 : 2);
            auto uv = bits == 12 ? bytes + width * height + (y / 2) * width + x : p + 1;
            if (p[0] != (y ? 41 : 82) || p[bits == 12 ? 1 : 2] != p[0] ||
                uv[0] != (y ? 240 : 90) || uv[bits == 12 ? 1 : 2] != (y ? 110 : 240)) return false;
        }
    }
    return true;
}

void Capture(IBaseFilter* camera, IPin* out, const BITMAPINFOHEADER& bitmap,
             AM_MEDIA_TYPE* changeTo = nullptr, AM_MEDIA_TYPE* previous = nullptr,
             bool fixedReceiver = false) {
    ComPtr<IGraphBuilder> graph;
    ComPtr<IBaseFilter> grab, sink;
    ComPtr<Grabber> reader;
    ComPtr<IMediaControl> control;
    OK(CoCreateInstance(CLSID_FilterGraph, nullptr, CLSCTX_INPROC_SERVER, IID_PPV_ARGS(&graph)));
    OK(CoCreateInstance(GrabberId, nullptr, CLSCTX_INPROC_SERVER, IID_PPV_ARGS(&grab)));
    OK(CoCreateInstance(NullRendererId, nullptr, CLSCTX_INPROC_SERVER, IID_PPV_ARGS(&sink)));
    OK(grab.As(&reader));
    OK(reader->SetBufferSamples(TRUE));
    if (fixedReceiver) OK(reader->SetMediaType(previous));
    OK(graph->AddFilter(camera, L"FaceNow"));
    OK(graph->AddFilter(grab.Get(), L"Sample"));
    OK(graph->AddFilter(sink.Get(), L"Discard"));
    OK(graph->ConnectDirect(out, Pin(grab.Get(), PINDIR_INPUT).Get(), nullptr));
    OK(graph->ConnectDirect(Pin(grab.Get(), PINDIR_OUTPUT).Get(), Pin(sink.Get(), PINDIR_INPUT).Get(), nullptr));
    ComPtr<IAMStreamConfig> config;
    if (changeTo) {
        OK(out->QueryInterface(IID_PPV_ARGS(&config)));
        if (fixedReceiver) {
            REQUIRE(config->SetFormat(changeTo) == VFW_E_INVALIDMEDIATYPE);
        } else {
            OK(config->SetFormat(changeTo));
        }
        ComPtr<IPin> peer;
        OK(out->ConnectedTo(&peer));
        Media current;
        OK(config->GetFormat(&current.type));
        REQUIRE(current.type->subtype == (fixedReceiver ? previous : changeTo)->subtype);
        REQUIRE(current.Info().bmiHeader.biSizeImage == bitmap.biSizeImage);
    }
    OK(graph.As(&control));
    const LONG size = bitmap.biSizeImage;
    std::vector<long> sample((size + 3) / 4);
    REQUIRE(SUCCEEDED(control->Run()));
    if (previous) REQUIRE(config->SetFormat(fixedReceiver ? changeTo : previous) == VFW_E_NOT_STOPPED);
    bool good = false;
    for (int retry = 0; retry < 80 && !good; ++retry) {
        Sleep(25);
        LONG actual = 0;
        if (reader->GetCurrentBuffer(&actual, nullptr) != S_OK || actual != size) continue;
        if (reader->GetCurrentBuffer(&actual, sample.data()) != S_OK || actual != size) continue;
        good = Valid(reinterpret_cast<BYTE*>(sample.data()), bitmap.biWidth, bitmap.biHeight, bitmap.biBitCount);
    }
    OK(control->Stop());
    REQUIRE(good);
    OK(graph->RemoveFilter(camera));
}

void Verify(IClassFactory* factory, int sourceWidth, int sourceHeight) {
    ComPtr<IBaseFilter> camera;
    OK(factory->CreateInstance(nullptr, IID_PPV_ARGS(&camera)));
    auto output = Pin(camera.Get(), PINDIR_OUTPUT);
    ComPtr<IAMStreamConfig> config;
    OK(output.As(&config));
    int count = 0, size = 0;
    OK(config->GetNumberOfCapabilities(&count, &size));
    REQUIRE(count >= 9 && size == sizeof(VIDEO_STREAM_CONFIG_CAPS));
    std::set<std::tuple<int,int,WORD>> seen;
    ComPtr<IEnumMediaTypes> types;
    OK(output->EnumMediaTypes(&types));
    VIDEO_STREAM_CONFIG_CAPS caps{};
    std::vector<std::unique_ptr<Media>> formats;
    for (int i = 0; i < count; ++i) {
        auto m = std::make_unique<Media>();
        OK(config->GetStreamCaps(i, &m->type, reinterpret_cast<BYTE*>(&caps)));
        Media listed;
        OK(types->Next(1, &listed.type, nullptr));
        auto b = m->Info().bmiHeader;
        REQUIRE(b.biWidth == listed.Info().bmiHeader.biWidth && b.biHeight == listed.Info().bmiHeader.biHeight);
        REQUIRE(m->type->subtype == listed.type->subtype && m->type->lSampleSize == b.biSizeImage);
        REQUIRE(b.biSizeImage == b.biWidth * b.biHeight * b.biBitCount / 8);
        REQUIRE(caps.MinOutputSize.cx == b.biWidth && caps.MaxOutputSize.cy == b.biHeight);
        REQUIRE(seen.emplace(b.biWidth, b.biHeight, b.biBitCount).second);
        REQUIRE(i || (b.biWidth == sourceWidth && b.biHeight == sourceHeight && b.biBitCount == 32));
        OK(output->QueryAccept(m->type));
        formats.push_back(std::move(m));
    }
    Media end;
    REQUIRE(types->Next(1, &end.type, nullptr) == S_FALSE);
    REQUIRE(config->GetStreamCaps(count, &end.type, reinterpret_cast<BYTE*>(&caps)) == S_FALSE);
    for (WORD bits : {32, 12, 16}) {
        REQUIRE(seen.count({1920,1080,bits}) && seen.count({1280,720,bits}) && seen.count({640,480,bits}));
    }
    auto& first = *formats.front();
    auto original = first.Info().bmiHeader;
    first.Info().bmiHeader.biWidth = 641;
    REQUIRE(FAILED(config->SetFormat(first.type)));
    first.Info().bmiHeader = original;
    for (const auto& m : formats) {
        auto b = m->Info().bmiHeader;
        if (b.biWidth == 640) m->Info().AvgTimePerFrame = 10000000 / 15;
        OK(config->SetFormat(m->type));
        Media actual;
        OK(config->GetFormat(&actual.type));
        REQUIRE(actual.type->subtype == m->type->subtype && actual.Info().AvgTimePerFrame == m->Info().AvgTimePerFrame);
        REQUIRE(actual.Info().bmiHeader.biWidth == b.biWidth && actual.Info().bmiHeader.biHeight == b.biHeight);
        std::printf("Capture %ldx%ld %u bits\n", b.biWidth, b.biHeight, b.biBitCount);
        Capture(camera.Get(), output.Get(), b);
    }
    // A client can also connect first and request another mode while stopped.
    for (const auto& m : formats) {
        auto b = m->Info().bmiHeader;
        if (b.biWidth == 640 && b.biHeight == 480 && m->type->subtype == MEDIASUBTYPE_YUY2) {
            OK(config->SetFormat(first.type));
            // Rejection must leave the original RGB connection delivering frames.
            Capture(camera.Get(), output.Get(), original, m->type, first.type, true);
            Capture(camera.Get(), output.Get(), b, m->type, first.type);
        }
    }
    std::printf("PASS %zu-bit: %d formats, synthetic %dx%d, sample layout and orientation OK\n",
        8 * sizeof(void*), count, sourceWidth, sourceHeight);
}
}

int wmain(int argc, wchar_t** argv) {
    if (argc != 3 || FAILED(CoInitializeEx(nullptr, COINIT_MULTITHREADED))) return 4;
    int result = 0;
    try {
        wchar_t path[MAX_PATH]{};
        REQUIRE(GetModuleFileNameW(nullptr, path, MAX_PATH) < MAX_PATH);
        std::wstring dll(path);
        dll = dll.substr(0, dll.rfind(L'\\') + 1) + L"FaceNow.CameraSource.dll";
        auto module = LoadLibraryExW(dll.c_str(), nullptr, LOAD_LIBRARY_SEARCH_DLL_LOAD_DIR | LOAD_LIBRARY_SEARCH_SYSTEM32);
        REQUIRE(module && GetProcAddress(module, "DllRegisterServer") &&
            GetProcAddress(module, "DllRegisterServerOverseas") && GetProcAddress(module, "DllUnregisterServer"));
        auto get = reinterpret_cast<HRESULT(STDAPICALLTYPE*)(REFCLSID,REFIID,void**)>(GetProcAddress(module, "DllGetClassObject"));
        REQUIRE(get);
        ComPtr<IClassFactory> factory;
        OK(get(DirectShowId, IID_PPV_ARGS(&factory)));
        Verify(factory.Get(), _wtoi(argv[1]), _wtoi(argv[2]));
    } catch (int error) { result = error; }
    CoUninitialize();
    return result;
}
