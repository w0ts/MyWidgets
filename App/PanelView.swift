#if os(macOS)
import SwiftUI

// MARK: - Claude usage panel (menu bar)

struct PanelView: View {
    @ObservedObject var model: UsageAppModel
    @State private var sidebarNote: String?
    @State private var sidebarNoteClearer: Task<Void, Never>?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let snap = model.snapshot {
                let bestID = Ranking.bestAccountID(snap.accounts)
                ColumnHeader().padding(.horizontal, 6)
                VStack(spacing: 0) {
                    ForEach(Array(snap.accounts.enumerated()), id: \.element.id) { i, acc in
                        AccountRow(account: acc, isBest: acc.id == bestID)
                            .padding(.vertical, 8)
                            .padding(.horizontal, 6)
                            .background(acc.id == bestID
                                        ? Color.green.opacity(0.10) : Color.clear)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                        if i < snap.accounts.count - 1 {
                            Divider().opacity(0.35)
                        }
                    }
                }
                HStack {
                    Text("Updated \(UsageStore.ageText(from: snap.generatedDate)) · ✓ = most headroom")
                        .font(.caption2).foregroundStyle(.secondary)
                    Spacer()
                    if model.refreshing { ProgressView().controlSize(.small) }
                    Button { model.refresh(force: true) } label: { Image(systemName: "arrow.clockwise") }
                        .buttonStyle(.borderless)
                        .disabled(model.refreshing)
                }
            } else {
                EmptyStateView().frame(height: 160)
                HStack {
                    Spacer()
                    Button { model.refresh(force: true) } label: { Image(systemName: "arrow.clockwise") }
                        .buttonStyle(.borderless)
                        .disabled(model.refreshing)
                }
            }

            if let err = model.lastError {
                Text(err).font(.caption2).foregroundStyle(.red).lineLimit(3)
            }

            Divider().opacity(0.35)

            // Escape hatch for the Apple bug where NotificationCenter (the
            // widget sidebar host) spins at 100% CPU. Lives here because the
            // menu-bar panel stays reachable even when the sidebar is stuck.
            HStack {
                Button(action: unstickSidebar) {
                    Label("Unstick widget sidebar", systemImage: "bandage")
                }
                .buttonStyle(.borderless)
                .font(.caption)
                .help("""
                Restart NotificationCenter, the Apple process that hosts the \
                widget sidebar. Use when the sidebar beachballs or burns CPU. \
                It respawns in a second; nothing is lost.
                """)
                Spacer()
                if let note = sidebarNote {
                    Text(note).font(.caption2).foregroundStyle(.secondary).lineLimit(2)
                }
            }
        }
        .padding(14)
        .frame(width: 360)
    }

    private func unstickSidebar() {
        sidebarNote = WidgetHostReset.restartSidebar()
        sidebarNoteClearer?.cancel()
        sidebarNoteClearer = Task {
            try? await Task.sleep(for: .seconds(6))
            if !Task.isCancelled { sidebarNote = nil }
        }
    }
}

#endif
