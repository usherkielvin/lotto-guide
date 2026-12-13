import Foundation

/// Philippine peso amounts as text: "₱5,000.00", "₱124,187,419", "₱75M".
public enum PesoText {
    private static func formatter(fractionDigits: Int) -> NumberFormatter {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = true
        formatter.groupingSeparator = ","
        formatter.groupingSize = 3
        formatter.decimalSeparator = "."
        formatter.minimumFractionDigits = fractionDigits
        formatter.maximumFractionDigits = fractionDigits
        return formatter
    }

    /// "₱5,000.00"
    public static func amount(_ value: Decimal) -> String {
        let text = formatter(fractionDigits: 2).string(from: value as NSDecimalNumber) ?? "\(value)"
        return value < 0 ? "-₱" + text.dropFirst() : "₱" + text
    }

    /// "₱124,187,419" (whole pesos, for jackpots)
    public static func whole(_ value: Int64) -> String {
        "₱" + (formatter(fractionDigits: 0).string(from: NSNumber(value: value)) ?? "\(value)")
    }

    /// "₱124.2M", "₱1.9M", "₱65,244"
    public static func compact(_ value: Int64) -> String {
        if value >= 1_000_000_000 {
            return "₱" + trimmed(Double(value) / 1_000_000_000) + "B"
        }
        if value >= 1_000_000 {
            return "₱" + trimmed(Double(value) / 1_000_000) + "M"
        }
        return whole(value)
    }

    private static func trimmed(_ value: Double) -> String {
        let text = String(format: "%.1f", value)
        return text.hasSuffix(".0") ? String(text.dropLast(2)) : text
    }

    /// Reads what the user typed in an amount field ("1,500", "₱ 200.50"). Nil if it is not a number.
    public static func parse(_ text: String) -> Decimal? {
        let cleaned = text.filter { $0.isNumber || $0 == "." }
        guard !cleaned.isEmpty, cleaned.filter({ $0 == "." }).count <= 1 else { return nil }
        return Decimal(string: cleaned, locale: Locale(identifier: "en_US_POSIX"))
    }
}

