import SwiftUI

/// Tab identities, so opening a config file can bring the Config tab forward.
enum SettingsTab: Hashable { case grafana, windguru, tide, webcams, claude, config }

// MARK: - Main window / root view

struct MainWindowView: View {
    #if os(macOS)
    @ObservedObject var model: UsageAppModel
    #endif
    @Binding var selection: SettingsTab

    var body: some View {
        // Claude usage summary intentionally NOT in the window — the menu-bar
        // panel and the widget already show it.
        #if os(macOS)
        // Grafana sits at the back, next to Config: it demands a self-hosted
        // Grafana, so most people never open it — the windguru tabs work out
        // of the box and get the front.
        TabView(selection: $selection) {
            WindguruSettingsView()
                .tabItem { Label("Windguru", systemImage: "wind") }
                .tag(SettingsTab.windguru)
            TideSettingsView()
                .tabItem { Label("Tide", systemImage: "water.waves") }
                .tag(SettingsTab.tide)
            CamSettingsView()
                .tabItem { Label("Webcams", systemImage: "video") }
                .tag(SettingsTab.webcams)
            AccountSettingsView(model: model)
                .tabItem { Label("Claude", systemImage: "person.2") }
                .tag(SettingsTab.claude)
            GrafanaSettingsView()
                .tabItem { Label("Grafana", systemImage: "chart.xyaxis.line") }
                .tag(SettingsTab.grafana)
            ConfigSettingsView()
                .tabItem { Label("Config", systemImage: "arrow.up.arrow.down.circle") }
                .tag(SettingsTab.config)
        }
        // Tabs are shorter than the window; without this a short tab's content
        // floats in the vertical centre instead of sitting under the tab bar.
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .padding(12)
        .frame(width: 620, height: 620)
        #else
        // Same back-of-the-list Grafana as on macOS (no Claude tab here).
        TabView(selection: $selection) {
            phoneTab(WindguruSettingsView(), "Windguru", "wind", .windguru)
            phoneTab(TideSettingsView(), "Tide", "water.waves", .tide)
            phoneTab(CamSettingsView(), "Webcams", "video", .webcams)
            phoneTab(GrafanaSettingsView(), "Grafana", "chart.xyaxis.line", .grafana)
            phoneTab(ConfigSettingsView(), "Config", "arrow.up.arrow.down.circle", .config)
        }
        #endif
    }

    #if !os(macOS)
    /// Each tab gets its own navigation stack so the title stays put while the
    /// form scrolls, and so an iPad lays them out sensibly.
    private func phoneTab<V: View>(_ view: V, _ title: String, _ icon: String,
                                   _ tag: SettingsTab) -> some View {
        NavigationStack {
            view
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
        }
        .tabItem { Label(title, systemImage: icon) }
        .tag(tag)
    }
    #endif
}
