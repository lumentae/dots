// no-suspend: stop Hyprland from sending the xdg_toplevel "suspended" state.
//
// Hyprland 0.57 sometimes leaves a window marked suspended after it is moved
// to another workspace, even though the window is now visible and focused.
// Clients that honour the state (kitty, Qt apps) then stop drawing: the old
// buffer stays stretched to the new size and typing doesn't show, until a
// workspace switch recomputes the state. Windows on hidden workspaces still
// get no frame callbacks, so they stay idle without the state.
#include <hyprland/src/plugins/PluginAPI.hpp>

namespace {
    HANDLE         g_handle = nullptr;
    CFunctionHook* g_hook   = nullptr;

    using SetSuspendedFn = uint32_t (*)(void*, bool);

    // Replaces CXDGToplevelResource::setSuspeneded (sic); asking for "not
    // suspended" also clears the state from windows that already have it
    uint32_t hkSetSuspended(void* toplevel, bool) {
        return reinterpret_cast<SetSuspendedFn>(g_hook->m_original)(toplevel, false);
    }

    void fail(const std::string& msg) {
        HyprlandAPI::addNotification(g_handle, "[no-suspend] " + msg, CHyprColor{1.0, 0.3, 0.3, 1.0}, 10000);
    }
}

APICALL EXPORT std::string PLUGIN_API_VERSION() {
    return HYPRLAND_API_VERSION;
}

APICALL EXPORT PLUGIN_DESCRIPTION_INFO PLUGIN_INIT(HANDLE handle) {
    g_handle = handle;

    if (std::string{__hyprland_api_get_hash()} != __hyprland_api_get_client_hash()) {
        fail("built for a different Hyprland version, not loaded");
        throw std::runtime_error("[no-suspend] version mismatch");
    }

    for (const auto& match : HyprlandAPI::findFunctionsByName(handle, "setSuspeneded")) {
        if (match.demangled.find("CXDGToplevelResource::setSuspeneded") == std::string::npos)
            continue;
        g_hook = HyprlandAPI::createFunctionHook(handle, match.address, reinterpret_cast<void*>(&hkSetSuspended));
        break;
    }

    if (!g_hook || !g_hook->hook())
        fail("couldn't hook CXDGToplevelResource::setSuspeneded; moved windows may stop drawing again");

    return {"no-suspend", "Never mark windows as suspended (works around stuck suspended state after moves)", "dots", "1.0"};
}

APICALL EXPORT void PLUGIN_EXIT() {}
