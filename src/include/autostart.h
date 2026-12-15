#pragma once

#include <windows.h>
#include <string>

namespace ArhintSigner {
namespace AutoStart {

// Registry value name; must match APP_SHORT_NAME in installer/installer-arhint-signer.nsi
constexpr const wchar_t* RUN_VALUE_NAME = L"ArhintSignerWS";
constexpr const wchar_t* RUN_KEY_PATH = L"Software\\Microsoft\\Windows\\CurrentVersion\\Run";
// Command-line flag added to the Run entry so the app knows it was started at sign-in
// (must match the installer's Run entry)
constexpr const char* AUTOSTART_FLAG = "--autostart";

/**
 * Quoted full path of the running executable plus the autostart flag, for the Run entry.
 */
inline std::wstring getExecutableCommand() {
    wchar_t path[MAX_PATH * 4] = { 0 };
    DWORD len = GetModuleFileNameW(NULL, path, static_cast<DWORD>(sizeof(path) / sizeof(path[0])));
    if (len == 0 || len >= sizeof(path) / sizeof(path[0])) {
        return L"";
    }
    return L"\"" + std::wstring(path, len) + L"\" --autostart";
}

inline bool runValueExists(HKEY root) {
    HKEY hKey = nullptr;
    if (RegOpenKeyExW(root, RUN_KEY_PATH, 0, KEY_QUERY_VALUE, &hKey) != ERROR_SUCCESS) {
        return false;
    }
    LSTATUS status = RegQueryValueExW(hKey, RUN_VALUE_NAME, nullptr, nullptr, nullptr, nullptr);
    RegCloseKey(hKey);
    return status == ERROR_SUCCESS;
}

inline LSTATUS deleteRunValue(HKEY root) {
    HKEY hKey = nullptr;
    LSTATUS status = RegOpenKeyExW(root, RUN_KEY_PATH, 0, KEY_SET_VALUE, &hKey);
    if (status != ERROR_SUCCESS) {
        return status;
    }
    status = RegDeleteValueW(hKey, RUN_VALUE_NAME);
    RegCloseKey(hKey);
    return status == ERROR_FILE_NOT_FOUND ? ERROR_SUCCESS : status;
}

/**
 * True when the application is set to start when the user signs in to Windows
 * (per-user entry, or a machine-wide entry written by an older installer).
 */
inline bool isEnabled() {
    return runValueExists(HKEY_CURRENT_USER) || runValueExists(HKEY_LOCAL_MACHINE);
}

/**
 * Enables or disables start with Windows for the current user.
 * Returns false and fills errorMessage when the change could not be made.
 */
inline bool setEnabled(bool enable, std::wstring& errorMessage) {
    errorMessage.clear();

    if (enable) {
        std::wstring command = getExecutableCommand();
        if (command.empty()) {
            errorMessage = L"Could not determine the application path.";
            return false;
        }
        HKEY hKey = nullptr;
        LSTATUS status = RegCreateKeyExW(HKEY_CURRENT_USER, RUN_KEY_PATH, 0, nullptr, 0,
                                         KEY_SET_VALUE, nullptr, &hKey, nullptr);
        if (status == ERROR_SUCCESS) {
            status = RegSetValueExW(hKey, RUN_VALUE_NAME, 0, REG_SZ,
                                    reinterpret_cast<const BYTE*>(command.c_str()),
                                    static_cast<DWORD>((command.size() + 1) * sizeof(wchar_t)));
            RegCloseKey(hKey);
        }
        if (status != ERROR_SUCCESS) {
            errorMessage = L"Could not write the startup entry (error " + std::to_wstring(status) + L").";
            return false;
        }
        return true;
    }

    LSTATUS status = deleteRunValue(HKEY_CURRENT_USER);
    if (status != ERROR_SUCCESS && status != ERROR_FILE_NOT_FOUND) {
        errorMessage = L"Could not remove the startup entry (error " + std::to_wstring(status) + L").";
        return false;
    }

    // A machine-wide entry from an older installer needs administrator rights to remove
    if (runValueExists(HKEY_LOCAL_MACHINE)) {
        status = deleteRunValue(HKEY_LOCAL_MACHINE);
        if (status != ERROR_SUCCESS) {
            errorMessage = L"Start with Windows is also set for all users (HKLM) and can only be "
                           L"removed by an administrator, or by reinstalling without that option.";
            return false;
        }
    }
    return true;
}

} // namespace AutoStart
} // namespace ArhintSigner
