#if os(macOS)
import SwiftUI
import WidgetKit

// MARK: - Model (fetch engine + timer + login item)
//
// macOS only: reading a Claude Code credential means running the `security` CLI,
// which iOS has no equivalent for.

@MainActor
final class UsageAppModel: ObservableObject {
    @Published var snapshot: Snapshot? = UsageStore.load()
    @Published var refreshing = false
    @Published var lastError: String?

    private var timer: Timer?

    init() {
        refresh()  // honors the freshness guard below
        timer = Timer.scheduledTimer(withTimeInterval: 300, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refresh() }
        }
    }

    /// Ends the periodic refresh.
    func stop() {
        timer?.invalidate()
        timer = nil
    }

    /// Refresh Claude usage. `force` bypasses the freshness guard (used by
    /// the Refresh button); automatic calls skip if data is < 2 min old, so we
    /// never hammer the usage endpoint (which rate-limits with HTTP 429).
    func refresh(force: Bool = false) {
        guard !refreshing else { return }
        if !force, let g = snapshot?.generatedDate, Date().timeIntervalSince(g) < 120 { return }
        refreshing = true
        lastError = nil
        let previous = snapshot
        Task.detached(priority: .userInitiated) {
            let fresh = SelfFetch.refresh(previous: previous)
            await MainActor.run {
                self.refreshing = false
                guard let fresh else {
                    self.lastError = "could not fetch any account"
                    return
                }
                let merged = fresh.mergingTransientErrors(with: previous)
                if UsageStore.save(merged) {
                    self.snapshot = merged
                    WidgetCenter.shared.reloadTimelines(ofKind: "ClaudeUsageWidget")
                } else {
                    self.lastError = "could not save snapshot"
                }
            }
        }
    }
}

#endif
