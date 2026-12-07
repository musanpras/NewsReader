import Foundation

/// Pure formatting helpers shared by presenters. Safe to call from any thread.
enum DisplayFormatter {
    /// Parses ISO-8601 timestamps with or without fractional seconds.
    static func timestamp(from string: String?) -> Date? {
        guard let string, !string.isEmpty else { return nil }
        if let date = try? Date(string, strategy: Date.ISO8601FormatStyle(includingFractionalSeconds: true)) {
            return date
        }
        return try? Date(string, strategy: .iso8601)
    }

    /// "3 hours ago" for recent items, an absolute date for anything older than a week.
    static func publishedDate(_ date: Date?, relativeTo now: Date = .now, locale: Locale = .current) -> String? {
        guard let date else { return nil }
        if now.timeIntervalSince(date) < 7 * 24 * 60 * 60 {
            let formatter = RelativeDateTimeFormatter()
            formatter.locale = locale
            formatter.unitsStyle = .full
            formatter.dateTimeStyle = .named
            formatter.formattingContext = .standalone
            return formatter.localizedString(for: min(date, now), relativeTo: now)
        }
        return date.formatted(Date.FormatStyle(date: .abbreviated, time: .omitted, locale: locale))
    }

    /// Normalises user search input: trims and collapses inner whitespace.
    static func normalizedQuery(_ raw: String) -> String {
        raw.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    /// Two-letter monogram from a name, e.g. "BBC News" → "BN".
    static func monogram(_ name: String) -> String {
        let letters = name
            .split(whereSeparator: { !$0.isLetter && !$0.isNumber })
            .prefix(2)
            .compactMap(\.first)
        return letters.isEmpty ? "?" : String(letters).uppercased()
    }

    static func countryName(code: String?, locale: Locale = .current) -> String? {
        guard let code, !code.isEmpty else { return nil }
        return locale.localizedString(forRegionCode: code.uppercased()) ?? code.uppercased()
    }

    static func languageName(code: String?, locale: Locale = .current) -> String? {
        guard let code, !code.isEmpty else { return nil }
        return locale.localizedString(forLanguageCode: code) ?? code.uppercased()
    }
}
