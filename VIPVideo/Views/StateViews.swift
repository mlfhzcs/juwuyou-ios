import SwiftUI

/// 品牌加载动画：渐变旋转环 + 播放键脉冲
struct LoadingView: View {
    var text: String = "加载中…"
    @State private var rotating = false
    @State private var pulsing = false

    var body: some View {
        VStack(spacing: 18) {
            ZStack {
                Circle()
                    .stroke(Theme.cardStroke, lineWidth: 4)
                    .frame(width: 64, height: 64)
                Circle()
                    .trim(from: 0, to: 0.7)
                    .stroke(Theme.gradPink, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                    .frame(width: 64, height: 64)
                    .rotationEffect(.degrees(rotating ? 360 : 0))
                    .animation(.linear(duration: 1).repeatForever(autoreverses: false), value: rotating)

                Image(systemName: "play.fill")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(Theme.gradPink)
                    .scaleEffect(pulsing ? 1.15 : 1.0)
                    .animation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true), value: pulsing)
            }
            Text(text)
                .font(.subheadline.weight(.medium))
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, minHeight: 200)
        .onAppear { rotating = true; pulsing = true }
    }
}

/// 空状态：可定制图标/标题/副标题/操作按钮
struct EmptyStateView: View {
    let icon: String
    let title: String
    var subtitle: String? = nil
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    @State private var floating = false

    var body: some View {
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(Theme.gradPurple.opacity(0.25))
                    .frame(width: 96, height: 96)
                Circle()
                    .stroke(Theme.cardStroke, lineWidth: 1)
                    .frame(width: 96, height: 96)
                Image(systemName: icon)
                    .font(.system(size: 38, weight: .semibold))
                    .foregroundStyle(Theme.gradPink)
            }
            .offset(y: floating ? -6 : 6)
            .animation(.easeInOut(duration: 1.8).repeatForever(autoreverses: true), value: floating)

            VStack(spacing: 6) {
                Text(title)
                    .font(.headline)
                    .foregroundColor(.primary)
                if let subtitle {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                }
            }

            if let actionTitle, let action {
                Button(action: action) {
                    HStack(spacing: 6) {
                        Image(systemName: "arrow.clockwise")
                        Text(actionTitle).font(.subheadline.weight(.semibold))
                    }
                    .padding(.horizontal, 20).padding(.vertical, 10)
                    .background(Theme.gradPink)
                    .foregroundColor(.white)
                    .clipShape(Capsule())
                    .shadow(color: Theme.primary.opacity(0.4), radius: 8, y: 4)
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 300)
        .padding()
        .onAppear { floating = true }
    }
}
