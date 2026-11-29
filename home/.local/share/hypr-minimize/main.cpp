// hypr-minimize: makes the minimize button of every program work in Hyprland.
//
// Hyprland has no "minimized" state, so it ignores a program's own minimize
// request (the "—" button in Discord, VS Code, GTK apps...). This plugin
// catches that request and passes it on as Hyprland's "window.minimize"
// event, the same event a taskbar sends. hyprland.lua listens for it and
// hides the window like SUPER + S.
//
// Built for the installed Hyprland by ~/.local/bin/hypr-minimize at login.
// It must match that exact version: after a Hyprland update it is rebuilt,
// and until then Hyprland just refuses to load it, so nothing breaks.

#include <hyprland/src/plugins/PluginAPI.hpp>
#include <hyprland/src/desktop/view/window/Window.hpp>
#include <hyprland/src/desktop/state/ViewState.hpp>
#include <hyprland/src/event/EventBus.hpp>
#include <hyprland/src/managers/eventLoop/EventLoopManager.hpp>

#include <vector>

using namespace Desktop::View;

static HANDLE PHANDLE = nullptr;

// One listener per window, on the "state request" signal its program uses
// for maximize, fullscreen and minimize
struct SWatched {
    PHLWINDOWREF        window;
    CHyprSignalListener listener;
};
static std::vector<SWatched> g_watched;
static CHyprSignalListener   g_onOpen;

static void watch(const PHLWINDOW& w) {
    // forget closed windows, and don't watch a window twice
    std::erase_if(g_watched, [](const SWatched& x) { return x.window.expired(); });
    if (!w || std::ranges::any_of(g_watched, [&](const SWatched& x) { return x.window.lock() == w; }))
        return;
    PHLWINDOWREF ref = w;
    g_watched.push_back({ref, w->backend().m_events.stateRequest.listen([ref](const SBackendStateRequest& request) {
        if (!request.minimized.value_or(false))
            return;
        // Tell Hyprland right after this request is handled (not in the middle of it)
        g_pEventLoopManager->doLater([ref]() {
            if (validMapped(ref))
                Event::bus()->m_events.window.minimize.emit(ref.lock(), true);
        });
    })});
}

APICALL EXPORT std::string PLUGIN_API_VERSION() {
    return HYPRLAND_API_VERSION;
}

APICALL EXPORT PLUGIN_DESCRIPTION_INFO PLUGIN_INIT(HANDLE handle) {
    PHANDLE = handle;

    const std::string hash = __hyprland_api_get_hash();
    if (hash != __hyprland_api_get_client_hash())
        throw std::runtime_error("hypr-minimize: built for a different Hyprland version, rebuild it");

    for (const auto& w : Desktop::viewState()->windows())
        watch(w);
    g_onOpen = Event::bus()->m_events.window.open.listen([](PHLWINDOW w) { watch(w); });

    return {"hypr-minimize", "Minimize buttons send window.minimize (hidden like SUPER + S)", "DAGMON-Z", "1.0"};
}

APICALL EXPORT void PLUGIN_EXIT() {
    g_onOpen.reset();
    g_watched.clear();
}
