import SwiftUI
import WidgetKit
#if os(macOS)
import AppUpdater
import ServiceManagement
#else
import UIKit
#endif

/// One app for macOS, iOS and iPadOS. The settings tabs are shared; what differs
/// is the shell around them (a resizable window plus a menu-bar panel on the Mac,
/// a plain scene on the phone) and Claude usage, which only a Mac can read.
@main
struct MyWidgetsApp: App {
    #if os(macOS)
    @StateObject private var model = UsageAppModel()
    @State private var updater = Updater(UpdateSource(
        name: "My Widgets", repo: "w0ts/MyWidgets", zipPrefix: "My-Widgets-", bundle: "MyWidgets.app"))
    #endif
    #if os(iOS)
    @Environment(\.scenePhase) private var scenePhase
    #endif
    @State private var selectedTab: SettingsTab = .windguru

    init() {
        #if os(macOS)
        unregisterLoginItem()
        updater.start()
        #else
        PhoneWatchSync.shared.start()
        #endif
    }

    var body: some Scene {
        #if os(macOS)
        // A real window (Dock icon, double-clickable) …
        Window("My Widgets", id: "main") {
            MainWindowView(model: model, selection: $selectedTab)
                .onOpenURL(perform: handle)
        }
        .windowResizability(.contentSize)
        .commands {
            CommandGroup(after: .appInfo) {
                if let title = updater.updateTitle {
                    Button(title) { updater.install() }.disabled(updater.installing)
                }
                Toggle("Check for Updates", isOn: Binding(get: { updater.isEnabled }, set: { _ in updater.toggle() }))
            }
        }

        // … plus the menu-bar panel for quick glances at Claude usage.
        MenuBarExtra {
            VStack(spacing: 0) {
                if let title = updater.updateTitle {
                    Button { updater.install() } label: { Label(title, systemImage: "arrow.down.circle") }
                        .disabled(updater.installing)
                        .padding(.top, 14)
                }
                PanelView(model: model)
            }
        } label: {
            if let best = model.snapshot.flatMap({ Ranking.best($0.accounts) }) {
                Image(systemName: "gauge.with.dots.needle.33percent")
                Text(best.cli)
            } else {
                Image(systemName: "gauge.with.dots.needle.100percent")
            }
        }
        .menuBarExtraStyle(.window)
        #else
        WindowGroup {
            MainWindowView(selection: $selectedTab)
                .onOpenURL(perform: handle)
                // Any visit to the app may have edited config; leaving is the
                // moment to hand the result to the watch. The .active push
                // catches up after a fresh pairing or install.
                .onChange(of: scenePhase) { _, phase in
                    if phase == .active || phase == .background {
                        PhoneWatchSync.shared.push()
                    }
                }
        }
        #endif
    }

    /// Two kinds of URL arrive here: a widget click, which carries the web link
    /// that widget was configured with, and a config file the system routed to us
    /// because we own the .mywidgets type.
    private func handle(_ url: URL) {
        if OpenedConfig.isConfigFile(url) {
            OpenedConfig.shared.import(url)
            selectedTab = .config
            return
        }
        guard url.scheme == "https" || url.scheme == "http" else { return }
        #if os(macOS)
        NSWorkspace.shared.open(url)
        #else
        UIApplication.shared.open(url)
        #endif
    }

    #if os(macOS)
    /// The app used to register itself as a login item (to keep the usage
    /// widget fresh without opening anything), which is no longer wanted. Only
    /// the app itself can remove its SMAppService registration, so actively
    /// unregister rather than merely not registering: installs that already
    /// carry the login item lose it on their next launch. A no-op afterwards.
    private func unregisterLoginItem() {
        guard SMAppService.mainApp.status == .enabled else { return }
        SMAppService.mainApp.unregister { _ in }
    }
    #endif
}
