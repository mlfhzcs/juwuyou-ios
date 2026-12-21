import SwiftUI

/// 全局设计系统：统一配色、圆角、阴影、渐变
enum Theme {
    // 品牌主色（粉紫渐变）
    static let primary = Color.pink
    static let primaryDeep = Color(red: 0.85, green: 0.15, blue: 0.45)
    static let accent = Color.purple
    static let accent2 = Color.blue

    static let gradPink = LinearGradient(
        colors: [Color.pink, Color(red: 0.85, green: 0.20, blue: 0.45)],
        startPoint: .topLeading, endPoint: .bottomTrailing)
    static let gradPurple = LinearGradient(
        colors: [Color.purple, Color.indigo],
        startPoint: .topLeading, endPoint: .bottomTrailing)
    static let gradBlue = LinearGradient(
        colors: [Color.blue, Color.cyan],
        startPoint: .topLeading, endPoint: .bottomTrailing)
    static let gradBrand = LinearGradient(
        colors: [Color.pink, Color.purple, Color.blue],
        startPoint: .topLeading, endPoint: .bottomTrailing)

    // 背景层
    static let bgTop = Color(red: 0.07, green: 0.07, blue: 0.10)
    static let bgBottom = Color(red: 0.12, green: 0.10, blue: 0.16)
    static let card = Color.white.opacity(0.07)
    static let cardStroke = Color.white.opacity(0.10)

    // 圆角
    static let rSmall: CGFloat = 10
    static let rMedium: CGFloat = 16
    static let rLarge: CGFloat = 22

    // 阴影
    static func shadow(_ color: Color = .black.opacity(0.35), radius: CGFloat = 10, y: CGFloat = 4) -> some ViewModifier {
        ThemeShadow(color: color, radius: radius, y: y)
    }
}

struct ThemeShadow: ViewModifier {
    let color: Color
    let radius: CGFloat
    let y: CGFloat
    func body(content: Content) -> some View {
        content.shadow(color: color, radius: radius, y: y)
    }
}

/// 玻璃拟态卡片背景
struct GlassCard: ViewModifier {
    var corner: CGFloat = Theme.rMedium
    var fill: Color = Theme.card
    func body(content: Content) -> some View {
        content
            .background(fill)
            .overlay(RoundedRectangle(cornerRadius: corner).stroke(Theme.cardStroke, lineWidth: 0.8))
            .cornerRadius(corner)
    }
}

/// 分区标题
struct SectionTitle: View {
    let title: String
    var subtitle: String? = nil
    var icon: String? = nil
    var body: some View {
        HStack(spacing: 8) {
            if let icon {
                Image(systemName: icon)
                    .foregroundStyle(Theme.gradPink)
                    .font(.headline)
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.title3.bold()).foregroundColor(.primary)
                if let subtitle { Text(subtitle).font(.caption).foregroundColor(.secondary) }
            }
            Spacer()
        }
    }
}
