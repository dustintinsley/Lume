import Foundation
import StreymaCloudKit

/// The Streyma Cloud server this build talks to. Set only by build config: the
/// per-configuration `STREYMA_CLOUD_URL` build setting, overridden by
/// `STREYMA_CLOUD_URL` in `.env` (Scripts/inject-env.sh). Never user-editable.
nonisolated enum StreymaCloudConfig {
    static let infoPlistKey = "StreymaCloudServerURL"

    static let serverURL: URL = resolve(Bundle.main.object(forInfoDictionaryKey: infoPlistKey) as? String)

    /// Streyma's own server.
    static let streymaURL = StreymaCloudAPI.officialURL

    static var defaultURL: URL {
        streymaURL
    }

    static func resolve(_ raw: String?) -> URL {
        // Trailing slashes stripped: SyncedBackendChoice auto-join compares URLs for equality.
        guard let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "/")),
            !trimmed.hasPrefix("$("),
            let url = URL(string: trimmed),
            let scheme = url.scheme?.lowercased(), scheme == "https" || scheme == "http",
            url.host?.isEmpty == false
        else { return defaultURL }
        return url
    }

    /// Which server a URL is, for diagnostics: the exported report names the
    /// kind and never a custom server's address.
    enum ServerKind: String {
        case official
        case staging
        case custom
    }

    static var serverKind: ServerKind {
        serverKind(for: serverURL)
    }

    static func serverKind(for url: URL) -> ServerKind {
        switch comparable(url) {
        case comparable(streymaURL): .official
        case comparable(StreymaCloudAPI.stagingURL): .staging
        default: .custom
        }
    }

    static func comparable(_ url: URL) -> String {
        comparable(url.absoluteString)
    }

    /// Lowercased, trimmed and with the pre-rename addresses mapped to the
    /// current ones, so `cloud.streamen.app` (stored by builds before 1.3.0,
    /// and still served until that domain lapses) compares as `cloud.streyma.app`.
    static func comparable(_ url: String) -> String {
        let trimmed = trim(url)
        return legacyAliases[trimmed] ?? trimmed
    }

    private static func trim(_ url: String) -> String {
        url.trimmingCharacters(in: .whitespacesAndNewlines).lowercased().trimmingCharacters(in: CharacterSet(charactersIn: "/"))
    }

    private static let legacyAliases: [String: String] = [
        trim(StreymaCloudAPI.legacyOfficialURL.absoluteString): trim(StreymaCloudAPI.officialURL.absoluteString),
        trim(StreymaCloudAPI.legacyStagingURL.absoluteString): trim(StreymaCloudAPI.stagingURL.absoluteString),
    ]
}
