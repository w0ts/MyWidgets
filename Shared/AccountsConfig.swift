import Foundation
import CryptoKit

/// One configurable Claude account: how to find its token in the Keychain and
/// how to present it. Edited in the app's Accounts settings, read by both the
/// app and the widget (via the shared App Group container).
struct AccountSpec: Codable, Identifiable, Equatable {
    var id: String
    var label: String            // friendly name shown in widget/panel
    var cli: String              // CLI command name (informational, e.g. "claude")
    var keychainService: String  // Keychain generic-password service name

    init(id: String = UUID().uuidString, label: String, cli: String, keychainService: String) {
        self.id = id
        self.label = label
        self.cli = cli
        self.keychainService = keychainService
    }
}

enum AccountsConfig {
    static let fileName = "accounts.json"

    static var fileURL: URL? { ConfigStore.url(fileName) }

    /// Out of the box: the single default Claude Code login.
    static let defaultSpecs = [
        AccountSpec(id: "default", label: "Personal", cli: "claude",
                    keychainService: baseKeychainService)
    ]

    // MARK: - Keychain item names

    /// The item a login writes when `CLAUDE_CONFIG_DIR` is *unset*. Desktop
    /// apps spawn Claude Code unset too, so this one item is shared by every
    /// such login and holds whichever of them logged in last.
    static let baseKeychainService = "Claude Code-credentials"

    /// `NSHomeDirectory()` rather than `homeDirectoryForCurrentUser`: the latter
    /// is unavailable on watchOS, and this file compiles into the watch targets.
    private static var homeDirectory: URL { URL(fileURLWithPath: NSHomeDirectory()) }

    static var defaultConfigDir: String {
        homeDirectory.appendingPathComponent(".claude").path
    }

    /// Claude Code names its Keychain item after the config directory it runs
    /// out of: the first 8 hex digits of the SHA-256 of that directory's
    /// absolute path, appended to the base name.
    ///
    /// `~/.claude` is no exception. Pinning `CLAUDE_CONFIG_DIR` at it — the
    /// usual way to stop desktop-app logins overwriting the CLI's — gets the
    /// suffixed item like any other directory; only an unset variable writes
    /// the bare name.
    ///
    /// Worth deriving rather than typing: an item name that is merely *valid*
    /// but belongs to another account fails silently — the fetch succeeds and
    /// the row shows real numbers, just the wrong account's.
    static func keychainService(forConfigDir dir: String) -> String {
        let path = (dir as NSString).expandingTildeInPath
        let hex = SHA256.hash(data: Data(path.utf8))
            .map { String(format: "%02x", $0) }.joined()
        return "\(baseKeychainService)-\(hex.prefix(8))"
    }

    /// Item names that can hold `service`'s token, most specific first.
    ///
    /// The `~/.claude` login is reachable under two names — suffixed when
    /// `CLAUDE_CONFIG_DIR` pins it, bare when the variable is unset — and which
    /// one carries a live token depends on how the CLI was last launched. So
    /// either name is handed to the fetcher as a pair, and it picks the one that
    /// actually has a token; every other directory has exactly one name.
    static func keychainCandidates(forService service: String) -> [String] {
        let pinnedDefault = keychainService(forConfigDir: defaultConfigDir)
        switch service {
        case baseKeychainService: return [service, pinnedDefault]
        case pinnedDefault: return [service, baseKeychainService]
        default: return [service]
        }
    }

    /// The wrapper convention is `claudec` → `CLAUDE_CONFIG_DIR=~/.claudec`, so
    /// the CLI name alone is enough to suggest an item name when adding an
    /// account. A suggestion only — the field stays editable for setups that
    /// point somewhere else.
    static func suggestedKeychainService(forCLI cli: String) -> String {
        let name = cli.trimmingCharacters(in: .whitespacesAndNewlines)
        let dir = name.isEmpty || name == "claude" ? ".claude" : ".\(name)"
        return keychainService(forConfigDir: homeDirectory.appendingPathComponent(dir).path)
    }

    /// Names claimed by more than one account. Two accounts resolving to one
    /// item fetch the same token twice and report it as two accounts.
    static func duplicates(in names: [String]) -> Set<String> {
        var seen: Set<String> = [], dupes: Set<String> = []
        for n in names where !seen.insert(n).inserted { dupes.insert(n) }
        return dupes
    }

    static func load() -> [AccountSpec] {
        guard let data = ConfigStore.read(fileName),
              let specs = try? JSONDecoder().decode([AccountSpec].self, from: data),
              !specs.isEmpty else { return defaultSpecs }
        return specs
    }

    @discardableResult
    static func save(_ specs: [AccountSpec]) -> Bool {
        guard let url = ConfigStore.writeURL(fileName) else { return false }
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? enc.encode(specs) else { return false }
        return (try? data.write(to: url, options: .atomic)) != nil
    }
}
