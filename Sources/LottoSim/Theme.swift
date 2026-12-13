import LottoCore
import SwiftUI

/// Brand colors. Ball text colors were picked for at least 4.5:1 contrast on their fill.
enum Brand {
    /// Deep lottery blue: accent, official result balls.
    static let blue = Color(red: 0.07, green: 0.27, blue: 0.62)
    /// Blue for text, links and tint: lifted in dark mode, where `blue` on black is under 3:1.
    static let accent = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.45, green: 0.62, blue: 1.0, alpha: 1)
            : UIColor(red: 0.07, green: 0.27, blue: 0.62, alpha: 1)
    })
    /// Gold: the player's picks and the jackpot.
    static let gold = Color(red: 0.98, green: 0.76, blue: 0.18)
    /// Win green and loss red, used with icons and text, never color alone.
    static let win = Color(red: 0.10, green: 0.55, blue: 0.27)
    static let loss = Color(red: 0.75, green: 0.16, blue: 0.16)

    static let heroGradient = LinearGradient(
        colors: [Color(red: 0.05, green: 0.18, blue: 0.47), Color(red: 0.13, green: 0.36, blue: 0.78)],
        startPoint: .topLeading, endPoint: .bottomTrailing)
}

/// A lottery ball.
struct NumberBall: View {
    enum Style { case pick, official, matched, empty, plain }

    let text: String
    var style: Style = .pick
    var size: CGFloat = 36
    /// Balls grow with Dynamic Type; BallRow wraps them when a row no longer fits.
    @ScaledMetric(relativeTo: .body) private var scale: CGFloat = 1

    init(_ text: String?, style: Style = .pick, size: CGFloat = 36) {
        self.text = text ?? ""
        self.style = text == nil ? .empty : style
        self.size = size
    }

    var body: some View {
        Text(text)
            .font(.system(size: size * scale * 0.42, weight: .bold, design: .rounded))
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .foregroundStyle(foreground)
            .frame(width: size * scale, height: size * scale)
            .background {
                Circle()
                    .fill(fill)
                    .overlay {
                        if style == .pick || style == .official || style == .matched {
                            Circle()
                                .fill(
                                    LinearGradient(
                                        colors: [.white.opacity(0.24), .clear, .black.opacity(0.10)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                        }
                    }
            }
            .overlay(Circle().strokeBorder(stroke, style: StrokeStyle(lineWidth: 1.5, dash: style == .empty ? [3, 3] : [])))
            .accessibilityLabel(text.isEmpty ? "Empty" : text)
    }

    private var fill: Color {
        switch style {
        case .pick: Brand.gold
        case .official: Brand.blue
        case .matched: Brand.win
        case .empty: .clear
        case .plain: Color(.secondarySystemFill)
        }
    }

    private var foreground: Color {
        switch style {
        case .pick: .black
        case .official, .matched: .white
        case .empty, .plain: .primary
        }
    }

    private var stroke: Color {
        switch style {
        case .empty: .secondary
        default: .clear
        }
    }
}

/// A rounded, grouped-background card with a crisp hairline border.
struct CardModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.06), lineWidth: 0.5)
            )
    }
}

/// Shared grouped card container for stacked rows separated by dividers.
struct GroupedCard<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(spacing: 0) { content }
            .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.06), lineWidth: 0.5)
            )
    }
}

/// Compact pill badge for status, schedule slots, or metadata.
struct StatusPill: View {
    let text: String
    var foreground: Color = Brand.accent
    var background: Color = Brand.accent.opacity(0.12)

    var body: some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .monospacedDigit()
            .lineLimit(1)
            .foregroundStyle(foreground)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(background, in: Capsule())
    }
}

extension View {
    func card() -> some View { modifier(CardModifier()) }
}

/// Inline message for errors and confirmations.
struct NoticeView: View {
    enum Tone { case error, success, info }
    let text: String
    var tone: Tone = .error

    var body: some View {
        Label(text, systemImage: icon)
            .font(.subheadline)
            .foregroundStyle(color)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(color.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private var icon: String {
        switch tone {
        case .error: "exclamationmark.triangle.fill"
        case .success: "checkmark.circle.fill"
        case .info: "info.circle.fill"
        }
    }

    private var color: Color {
        switch tone {
        case .error: Brand.loss
        case .success: Brand.win
        case .info: .accentColor
        }
    }
}

/// Empty and error states for lists.
struct EmptyStateView: View {
    let title: String
    let systemImage: String
    let message: String

    var body: some View {
        ContentUnavailableView(title, systemImage: systemImage, description: Text(message))
    }
}

/// Full-width error with a retry button, for when there is nothing cached to show.
struct ErrorRetryView: View {
    let message: String
    let retry: () async -> Void

    var body: some View {
        ContentUnavailableView {
            Label("Results unavailable", systemImage: "wifi.exclamationmark")
        } description: {
            Text(message)
        } actions: {
            Button("Try again") { Task { await retry() } }
                .buttonStyle(.borderedProminent)
        }
    }
}

/// The scrolling layout every tab shares: one gutter, one card spacing, compact large title, and the
/// system safe area (never a hand-sized spacer) so the tab bar cannot cover the last card.
struct Screen<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 16) { content }
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle(title)
        .toolbarTitleDisplayMode(.inlineLarge)
    }
}

/// Text for an error thrown by the results API.
func errorText(_ error: Error) -> String {
    (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
}
