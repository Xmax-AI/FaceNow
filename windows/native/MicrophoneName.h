//
//  MicrophoneName.h
//  FaceNow
//

#pragma once
#include <mmdeviceapi.h>
#include <functiondiscoverykeys_devpkey.h>
#include <propvarutil.h>

namespace {
struct AudioProperty {
    PROPVARIANT value{};
    ~AudioProperty() { PropVariantClear(&value); }

    std::wstring_view Text() const {
        return value.vt == VT_LPWSTR && value.pwszVal ? value.pwszVal : L"";
    }
};

bool HasMicrophoneName(IMMDevice* device, std::wstring_view expectedName) {
    ComPtr<IPropertyStore> properties;
    Check(device->OpenPropertyStore(STGM_READ, &properties), "read microphone properties");
    AudioProperty name;
    Check(properties->GetValue(PKEY_Device_FriendlyName, &name.value), "read the microphone name");
    const auto actual = name.Text();
    return actual == expectedName || (actual.size() > expectedName.size() &&
        actual.substr(0, expectedName.size()) == expectedName && actual.substr(expectedName.size(), 2) == L" (");
}

void SetMicrophoneName(const wchar_t* endpointId, const wchar_t* name) {
    ComPtr<IMMDeviceEnumerator> enumerator;
    Check(CoCreateInstance(__uuidof(MMDeviceEnumerator), nullptr, CLSCTX_INPROC_SERVER, IID_PPV_ARGS(&enumerator)),
        "open audio devices");
    ComPtr<IMMDevice> device;
    Check(enumerator->GetDevice(endpointId, &device), "find the virtual microphone");
    ComPtr<IMMEndpoint> endpoint;
    Check(device.As(&endpoint), "identify the audio endpoint");
    EDataFlow flow;
    DWORD state;
    Check(endpoint->GetDataFlow(&flow), "read the audio endpoint direction");
    Check(device->GetState(&state), "read the audio endpoint state");
    if (flow != eCapture || state != DEVICE_STATE_ACTIVE)
        throw Failure{E_INVALIDARG, "select an active recording endpoint"};

    ComPtr<IPropertyStore> properties;
    Check(device->OpenPropertyStore(STGM_READ, &properties), "read the virtual microphone adapter");
    AudioProperty adapter;
    Check(properties->GetValue(PKEY_DeviceInterface_FriendlyName, &adapter.value), "read the audio adapter name");
    if (adapter.Text() != L"VB-Audio Virtual Cable")
        throw Failure{E_INVALIDARG, "select a VB-CABLE recording endpoint"};
    if (HasMicrophoneName(device.Get(), name)) return;

    AudioProperty before, desired;
    Check(properties->GetValue(PKEY_Device_DeviceDesc, &before.value), "read the original virtual microphone name");
    Check(InitPropVariantFromString(name, &desired.value), "prepare the virtual microphone name");

    ComPtr<IPropertyStore> writable;
    Check(device->OpenPropertyStore(STGM_READWRITE, &writable), "open the virtual microphone for renaming");
    Check(writable->SetValue(PKEY_Device_DeviceDesc, desired.value), "set the virtual microphone name");
    try {
        Check(writable->Commit(), "save the virtual microphone name");
        for (int attempt = 0; attempt < 12; ++attempt) {
            if (HasMicrophoneName(device.Get(), name)) return;
            Sleep(250);
        }
        throw Failure{E_FAIL, "verify the virtual microphone name"};
    } catch (...) {
        Check(writable->SetValue(PKEY_Device_DeviceDesc, before.value), "restore the original virtual microphone name");
        Check(writable->Commit(), "save the original virtual microphone name");
        throw;
    }
}
}
