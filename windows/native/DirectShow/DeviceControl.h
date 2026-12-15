//
//  DeviceControl.h
//  FaceNow
//

#pragma once

bool DeviceExists(bool* nameCurrent = nullptr, const wchar_t* cameraName = CameraName) {
    ComPtr<ICreateDevEnum> enumerator;
    Check(CoCreateInstance(CLSID_SystemDeviceEnum, nullptr, CLSCTX_INPROC_SERVER, IID_PPV_ARGS(&enumerator)), "open DirectShow device enumerator");
    ComPtr<IEnumMoniker> devices;
    HRESULT result = enumerator->CreateClassEnumerator(CLSID_VideoInputDeviceCategory, &devices, 0);
    if (result == S_FALSE) return false;
    Check(result, "enumerate DirectShow cameras");

    ComPtr<IMoniker> device;
    while (devices->Next(1, device.ReleaseAndGetAddressOf(), nullptr) == S_OK) {
        ComPtr<IPropertyBag> properties;
        if (FAILED(device->BindToStorage(nullptr, nullptr, IID_PPV_ARGS(&properties)))) continue;
        VARIANT value{};
        GUID id{};
        bool match = SUCCEEDED(properties->Read(L"CLSID", &value, nullptr)) && value.vt == VT_BSTR && value.bstrVal &&
            SUCCEEDED(CLSIDFromString(value.bstrVal, &id)) && id == DirectShowId;
        VariantClear(&value);
        if (!match) continue;
        if (nameCurrent) {
            *nameCurrent = SUCCEEDED(properties->Read(L"FriendlyName", &value, nullptr)) && value.vt == VT_BSTR && value.bstrVal &&
                std::wstring_view(value.bstrVal) == cameraName;
            VariantClear(&value);
        }
        return true;
    }
    return false;
}

bool HasRegistration() { return !InstalledSource().empty() || DeviceExists(); }

// Each helper sees the COM registration for its own process architecture.
// Only the x64 coordinator asks for elevation. The x86 helper inherits that token.
constexpr DWORD MissingCamera = 2;
constexpr DWORD StaleCamera = 3;

#ifdef _WIN64
DWORD RunX86(const wchar_t* action, bool overseas = false) {
    auto helper = Directory().parent_path() / L"directshow-x86" / L"FaceNow.CameraControl.exe";
    auto args = L"\"" + helper.wstring() + L"\" " + action;
    if (overseas) args += L" --overseas";
    STARTUPINFOW info{};
    info.cb = sizeof(info);
    PROCESS_INFORMATION child{};
    if (!CreateProcessW(helper.c_str(), args.data(), nullptr, nullptr, FALSE, CREATE_NO_WINDOW,
            nullptr, helper.parent_path().c_str(), &info, &child))
        throw Failure{HRESULT_FROM_WIN32(GetLastError()), "start 32-bit camera helper"};
    CloseHandle(child.hThread);
    DWORD code = 1;
    bool finished = WaitForSingleObject(child.hProcess, INFINITE) == WAIT_OBJECT_0 &&
        GetExitCodeProcess(child.hProcess, &code);
    CloseHandle(child.hProcess);
    if (!finished || code == 1 || code > StaleCamera)
        throw Failure{E_FAIL, "32-bit camera helper failed"};
    return code;
}
#else
int CheckRegistration(const wchar_t* cameraName) {
    const auto path = InstalledSource();
    bool nameCurrent = false;
    bool exists = DeviceExists(&nameCurrent, cameraName);
    if (!exists && path.empty()) return MissingCamera;
    return exists && nameCurrent && IsCurrentSource(path) ? 0 : StaleCamera;
}
#endif

void Status(const wchar_t* cameraName) {
    auto path = InstalledSource();
    bool installed = !path.empty() && fs::is_regular_file(path);
    bool nameCurrent = false;
    bool registered = DeviceExists(&nameCurrent, cameraName);
    bool current = installed && IsCurrentSource(path);
#ifdef _WIN64
    if (current && registered)
        current = RunX86(L"--check-registration", cameraName == OverseasCameraName) == 0;
#endif
    std::wstring endpoint;
    if (registered) {
        DWORD session = 0;
        if (!ProcessIdToSessionId(GetCurrentProcessId(), &session))
            throw Failure{HRESULT_FROM_WIN32(GetLastError()), "resolve DirectShow camera session"};
        endpoint = DirectShowEndpoint(session);
    }
    std::cout << "{\"installed\":" << (installed ? "true" : "false")
        << ",\"current\":" << (current ? "true" : "false")
        << ",\"registered\":" << (registered ? "true" : "false")
        << ",\"nameCurrent\":" << (nameCurrent ? "true" : "false")
        << ",\"symbolicLink\":" << Json(endpoint) << "}\n";
}

void CallRegistration(const fs::path& path, const char* operation) {
    HMODULE module = LoadLibraryExW(path.c_str(), nullptr, LOAD_LIBRARY_SEARCH_DLL_LOAD_DIR | LOAD_LIBRARY_SEARCH_SYSTEM32);
    if (!module) throw Failure{HRESULT_FROM_WIN32(GetLastError()), "load DirectShow camera DLL"};
    using Entry = HRESULT (STDAPICALLTYPE*)();
    auto entry = reinterpret_cast<Entry>(GetProcAddress(module, operation));
    HRESULT result = entry ? entry() : HRESULT_FROM_WIN32(GetLastError());
    FreeLibrary(module);
    Check(result, operation);
}

void Install(bool overseas) {
    auto previous = fs::path(InstalledSource());
    bool previousOverseas = false;
    DeviceExists(&previousOverseas, OverseasCameraName);
    auto destination = DeploySource();
    try {
        CallRegistration(destination, overseas ? "DllRegisterServerOverseas" : "DllRegisterServer");
#ifdef _WIN64
        if (RunX86(L"--install", overseas) != 0) throw Failure{E_FAIL, "register 32-bit camera"};
#endif
    } catch (...) {
        if (!previous.empty() && fs::is_regular_file(previous))
            CallRegistration(previous, previousOverseas ? "DllRegisterServerOverseas" : "DllRegisterServer");
        else
            CallRegistration(destination, "DllUnregisterServer");
        throw;
    }
    std::cout << "{\"installed\":true}\n";
}

void Enable(const wchar_t* cameraName) {
    bool nameCurrent = false;
    if (!fs::is_regular_file(InstalledSource()) || !DeviceExists(&nameCurrent, cameraName) || !nameCurrent)
        throw Failure{HRESULT_FROM_WIN32(ERROR_NOT_FOUND), "find the registered FaceNow DirectShow camera"};
    Status(cameraName);
}

void RemoveInstalledDirectShow() {
#ifdef _WIN64
    if (RunX86(L"--remove-elevated") != 0) throw Failure{E_FAIL, "remove 32-bit camera"};
#endif
    if (!HasRegistration()) return;
    // The packaged DLL can unregister a partial or damaged installation by its fixed class ID.
    CallRegistration(Directory() / SourceFile, "DllUnregisterServer");
    if (HasRegistration()) throw Failure{E_FAIL, "verify DirectShow camera removal"};
}

void Remove() {
    bool present = HasRegistration();
#ifdef _WIN64
    present = present || RunX86(L"--check-registration") != MissingCamera;
#endif
    if (present) {
        if (IsUserAnAdmin()) {
            RemoveInstalledDirectShow();
        } else {
            auto executable = ExecutablePath();
            SHELLEXECUTEINFOW info{};
            info.cbSize = sizeof(info);
            info.fMask = SEE_MASK_NOCLOSEPROCESS | SEE_MASK_NOASYNC;
            info.lpVerb = L"runas";
            info.lpFile = executable.c_str();
            info.lpParameters = L"--remove-elevated";
            info.nShow = SW_HIDE;
            if (!ShellExecuteExW(&info)) throw Failure{HRESULT_FROM_WIN32(GetLastError()), "elevate DirectShow camera removal"};
            if (!info.hProcess) throw Failure{E_FAIL, "start elevated DirectShow camera removal"};
            DWORD exitCode = 0;
            bool removed = WaitForSingleObject(info.hProcess, INFINITE) == WAIT_OBJECT_0 &&
                GetExitCodeProcess(info.hProcess, &exitCode) && exitCode == 0;
            CloseHandle(info.hProcess);
            if (!removed) throw Failure{E_FAIL, "remove DirectShow camera"};
        }
    }
    Status(CameraName);
}
