//
//  NamePrefixCleaner.swift
//  Streamen
//
//  Settings › Library › Content › Hide Country Prefixes: shows "BBC One"
//  for a provider's "UK | BBC One", "[UK] BBC One" or "UK: BBC One". Only the
//  displayed name changes; the stored name, sorting and search keep the
//  provider's original.
//

import Foundation

nonisolated enum NamePrefixCleaner {
    static let enabledKey = "library.hideCountryPrefixes"
    static let enabledDefault = false

    /// A leading region or quality tag and its separator:
    /// "[UK]", "|UK|", "(US)", "UK |", "UK:", "US HD ▎", "4K |", "FR - ".
    private static let pattern = try? NSRegularExpression(
        pattern: #"^\s*(?:\[[^\]]{1,15}\]|\|[^|]{1,15}\||\([A-Z]{2,4}\)|(?:[A-Z]{2,3}|4K|8K)(?:[\s\-]?(?:HD|FHD|UHD|4K|SD|VIP|\+))?\s*[|:▎┃»•]|[A-Z]{2,3}\s+-\s)\s*"#
    )

    private static let cache = NSCache<NSString, NSString>()

    /// The name to show: `name` without its prefix while the setting is on.
    /// A name that is nothing but a prefix is left as it is.
    static func display(_ name: String, defaults: UserDefaults = .standard) -> String {
        guard defaults.bool(enabledKey, default: enabledDefault) else { return name }
        if let cached = cache.object(forKey: name as NSString) { return cached as String }
        let cleaned = strip(name)
        cache.setObject(cleaned as NSString, forKey: name as NSString)
        return cleaned
    }

    static func strip(_ name: String) -> String {
        guard let pattern else { return name }
        let range = NSRange(name.startIndex..., in: name)
        guard let match = pattern.firstMatch(in: name, range: range), match.range.length > 0,
              let matched = Range(match.range, in: name) else { return name }
        let rest = name[matched.upperBound...].trimmingCharacters(in: .whitespaces)
        return rest.isEmpty ? name : rest
    }
}
