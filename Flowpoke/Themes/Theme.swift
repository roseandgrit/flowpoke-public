import SwiftUI
import Combine

/// Theme definition for Flowpoke
struct Theme: Identifiable, Equatable {
    let id: String
    let name: String
    let emoji: String

    // Colors
    let primary: Color
    let secondary: Color
    let accent: Color
    let background: Color
    let surface: Color
    let text: Color
    let textSecondary: Color

    // Style
    let cornerRadius: CGFloat
    let shadowRadius: CGFloat
    let blurRadius: CGFloat
    let hasParticles: Bool

    // Gradient (optional)
    let gradientColors: [Color]?
}

// MARK: - Built-in Themes

extension Theme {
    /// Purple gradient, soft glows - DEFAULT
    static let violetHour = Theme(
        id: "violet-hour",
        name: "Violet Hour",
        emoji: "💜",
        primary: Color(hex: "6B46C1"),
        secondary: Color(hex: "553C9A"),
        accent: Color(hex: "9F7AEA"),
        background: Color(hex: "1A1A2E"),
        surface: Color(hex: "2D2D44"),
        text: Color.white,
        textSecondary: Color(hex: "A0AEC0"),
        cornerRadius: 16,
        shadowRadius: 10,
        blurRadius: 0,
        hasParticles: false,
        gradientColors: [Color(hex: "6B46C1"), Color(hex: "9F7AEA")]
    )

    /// Playful, stars, light purples/pinks
    static let sparkle = Theme(
        id: "sparkle",
        name: "Sparkle",
        emoji: "✨",
        primary: Color(hex: "F9A8D4"),
        secondary: Color(hex: "EC4899"),
        accent: Color(hex: "FBBF24"),
        background: Color(hex: "FDF2F8"),
        surface: Color.white,
        text: Color(hex: "1F2937"),
        textSecondary: Color(hex: "6B7280"),
        cornerRadius: 20,
        shadowRadius: 8,
        blurRadius: 0,
        hasParticles: true,
        gradientColors: [Color(hex: "F9A8D4"), Color(hex: "FBBF24")]
    )

    /// Frosted glassmorphism, professional
    static let glass = Theme(
        id: "glass",
        name: "Glass",
        emoji: "🪟",
        primary: Color.white.opacity(0.8),
        secondary: Color.white.opacity(0.6),
        accent: Color(hex: "3B82F6"),
        background: Color.clear,
        surface: Color.white.opacity(0.15),
        text: Color.white,
        textSecondary: Color.white.opacity(0.7),
        cornerRadius: 16,
        shadowRadius: 0,
        blurRadius: 20,
        hasParticles: false,
        gradientColors: nil
    )

    /// Deep purple/black, neon accents
    static let midnight = Theme(
        id: "midnight",
        name: "Midnight",
        emoji: "🌙",
        primary: Color(hex: "1A1A2E"),
        secondary: Color(hex: "16213E"),
        accent: Color(hex: "E94560"),
        background: Color(hex: "0F0F1A"),
        surface: Color(hex: "1A1A2E"),
        text: Color.white,
        textSecondary: Color(hex: "8B8BA7"),
        cornerRadius: 12,
        shadowRadius: 15,
        blurRadius: 0,
        hasParticles: false,
        gradientColors: [Color(hex: "E94560"), Color(hex: "9F7AEA")]
    )

    /// Pastels, lavender, cozy
    static let soft = Theme(
        id: "soft",
        name: "Soft",
        emoji: "🌸",
        primary: Color(hex: "8B5CF6"),
        secondary: Color(hex: "A78BFA"),
        accent: Color(hex: "7C3AED"),
        background: Color(hex: "FAF5FF"),
        surface: Color.white,
        text: Color(hex: "1F2937"),
        textSecondary: Color(hex: "4B5563"),
        cornerRadius: 24,
        shadowRadius: 4,
        blurRadius: 0,
        hasParticles: false,
        gradientColors: [Color(hex: "C4B5FD"), Color(hex: "F9A8D4")]
    )

    /// Black/white, ultra minimal
    static let mono = Theme(
        id: "mono",
        name: "Mono",
        emoji: "🖤",
        primary: Color.white,
        secondary: Color(hex: "E5E5E5"),
        accent: Color(hex: "666666"),
        background: Color.black,
        surface: Color(hex: "1A1A1A"),
        text: Color.white,
        textSecondary: Color(hex: "888888"),
        cornerRadius: 8,
        shadowRadius: 0,
        blurRadius: 0,
        hasParticles: false,
        gradientColors: nil
    )

    /// Modern purple, clean lines - NEW DEFAULT for redesign
    static let amethyst = Theme(
        id: "amethyst",
        name: "Amethyst",
        emoji: "💎",
        primary: Color(hex: "8B5CF6"),
        secondary: Color(hex: "7C3AED"),
        accent: Color(hex: "A78BFA"),
        background: Color(hex: "18181B"),
        surface: Color(hex: "27272A").opacity(0.95),
        text: Color.white,
        textSecondary: Color(hex: "A1A1AA"),
        cornerRadius: 12,
        shadowRadius: 12,
        blurRadius: 0,
        hasParticles: false,
        gradientColors: [Color(hex: "8B5CF6"), Color(hex: "6366F1")]
    )

    /// Rainbow gradient, playful vibes with purple undertones
    static let rainbow = Theme(
        id: "rainbow",
        name: "Rainbow",
        emoji: "🌈",
        primary: Color(hex: "7C3AED"),      // Purple primary
        secondary: Color(hex: "5B21B6"),    // Deeper purple
        accent: Color(hex: "8B5CF6"),       // Violet accent
        background: Color(hex: "FEF3F8"),   // Soft pink-white bg
        surface: Color.white.opacity(0.9),
        text: Color(hex: "4C1D95"),         // Dark purple text - readable!
        textSecondary: Color(hex: "6D28D9"), // Medium purple secondary
        cornerRadius: 16,
        shadowRadius: 12,
        blurRadius: 0,
        hasParticles: true,
        gradientColors: [
            Color(hex: "F472B6"),  // Pink
            Color(hex: "FB923C"),  // Orange
            Color(hex: "FACC15"),  // Yellow
            Color(hex: "4ADE80"),  // Green
            Color(hex: "38BDF8"),  // Sky blue
            Color(hex: "A78BFA"),  // Purple
            Color(hex: "E879F9")   // Magenta/pink
        ]
    )

    /// All available themes
    static let allThemes: [Theme] = [
        .amethyst,  // New default
        .violetHour,
        .rainbow,   // New rainbow theme!
        .sparkle,
        .glass,
        .midnight,
        .soft,
        .mono
    ]
}

// MARK: - Color Hex Extension

extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3: // RGB (12-bit)
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: // RGB (24-bit)
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: // ARGB (32-bit)
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (1, 1, 1, 0)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}

// MARK: - Themed ScrollView

/// A ScrollView with a theme-matching scroll indicator
struct ThemedScrollView<Content: View>: View {
    let axes: Axis.Set
    let theme: Theme
    let content: Content

    @State private var contentHeight: CGFloat = 0
    @State private var scrollOffset: CGFloat = 0
    @State private var viewHeight: CGFloat = 0

    init(_ axes: Axis.Set = .vertical, theme: Theme, @ViewBuilder content: () -> Content) {
        self.axes = axes
        self.theme = theme
        self.content = content()
    }

    var body: some View {
        GeometryReader { outerGeo in
            ScrollView(axes, showsIndicators: false) {
                content
                    .background(
                        GeometryReader { innerGeo -> Color in
                            DispatchQueue.main.async {
                                contentHeight = innerGeo.size.height
                                scrollOffset = outerGeo.frame(in: .global).minY - innerGeo.frame(in: .global).minY
                            }
                            return Color.clear
                        }
                    )
            }
            .onAppear {
                viewHeight = outerGeo.size.height
            }
            .onChange(of: outerGeo.size.height) { _, newHeight in
                viewHeight = newHeight
            }
            .overlay(alignment: .trailing) {
                // Only show scrollbar if content is taller than view
                if contentHeight > viewHeight {
                    themedScrollBar
                        .padding(.vertical, 4)
                        .padding(.trailing, 2)
                }
            }
        }
    }

    @ViewBuilder
    private var themedScrollBar: some View {
        let scrollableHeight = contentHeight - viewHeight
        let scrollProgress = scrollableHeight > 0 ? scrollOffset / scrollableHeight : 0
        let thumbHeight = max(30, viewHeight * (viewHeight / contentHeight))
        let trackHeight = viewHeight - 8
        let thumbOffset = (trackHeight - thumbHeight) * min(1, max(0, scrollProgress))

        ZStack(alignment: .top) {
            // Track
            RoundedRectangle(cornerRadius: 3)
                .fill(theme.accent.opacity(0.15))
                .frame(width: 6)

            // Thumb
            RoundedRectangle(cornerRadius: 3)
                .fill(theme.accent.opacity(0.5))
                .frame(width: 6, height: thumbHeight)
                .offset(y: thumbOffset)
        }
        .frame(height: trackHeight)
    }
}

// MARK: - Theme Manager

class ThemeManager: ObservableObject {
    static let shared = ThemeManager()

    @Published var current: Theme = .amethyst {
        didSet {
            saveThemePreference()
        }
    }

    private init() {
        loadThemePreference()
    }

    private func loadThemePreference() {
        if let themeId = UserDefaults.standard.string(forKey: "selectedTheme"),
           let theme = Theme.allThemes.first(where: { $0.id == themeId }) {
            current = theme
        }
    }

    private func saveThemePreference() {
        UserDefaults.standard.set(current.id, forKey: "selectedTheme")
    }

    func setTheme(_ theme: Theme) {
        withAnimation(.easeInOut(duration: 0.3)) {
            current = theme
        }
    }
}
