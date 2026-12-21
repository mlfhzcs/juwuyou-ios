import SwiftUI
import AVFoundation
import UIKit

/// AVPlayerLayer 包装，支持 m3u8 / mp4
struct PlayerLayerView: UIViewRepresentable {
    let player: AVPlayer

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.backgroundColor = .black
        let layer = AVPlayerLayer(player: player)
        layer.videoGravity = .resizeAspect
        layer.frame = view.bounds
        view.layer.addSublayer(layer)
        context.coordinator.layer = layer
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        context.coordinator.layer?.frame = uiView.bounds
    }

    func makeCoordinator() -> Coordinator { Coordinator() }
    final class Coordinator { var layer: AVPlayerLayer? }
}

struct PlayerContainer: View {
    let source: VideoSource?
    let video: Video
    let episode: Episode
    @Environment(\.dismiss) private var dismiss

    @State private var player: AVPlayer?
    @State private var isPlaying = false
    @State private var progress: Double = 0
    @State private var duration: Double = 0
    @State private var speed: Float = 1.0
    @State private var showControls = true
    @State private var timeObserver: Any?
    @State private var errorMessage: String?
    @State private var resolvedURL: String = ""

    // 去广告状态
    @State private var adBreak: AdBreak?
    @State private var adSkipped = false
    @State private var adSkippedAutomatically = false
    @State private var showSkipIntro = false
    @State private var adFilterEnabled = true

    private var lines: [PlayLine] { video.playLines }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if let player {
                PlayerLayerView(player: player)
                    .onTapGesture { withAnimation(.easeInOut(duration: 0.2)) { showControls.toggle() } }
                    .ignoresSafeArea()
            } else if let errorMessage {
                VStack(spacing: 14) {
                    Image(systemName: "exclamationmark.triangle")
                        .font(.system(size: 44)).foregroundStyle(Theme.gradPink)
                    Text(errorMessage).foregroundColor(.secondary).multilineTextAlignment(.center)
                    Button("关闭") { dismiss() }.buttonStyle(.borderedProminent).tint(.pink)
                }
            } else {
                ProgressView().tint(.pink)
            }

            // 去广告提示
            VStack {
                HStack {
                    Spacer()
                    if adSkipped {
                        Label(adSkippedAutomatically ? "已自动跳过片头广告" : "已跳过片头",
                              systemImage: "checkmark.shield.fill")
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 14).padding(.vertical, 8)
                            .background(Capsule().fill(Color.green.opacity(0.9)))
                            .foregroundColor(.white)
                            .transition(.move(edge: .top).combined(with: .opacity))
                    }
                    Spacer()
                }
                .padding(.top, 70)
                Spacer()
            }
            .animation(.easeInOut, value: adSkipped)
            .allowsHitTesting(false)

            // 跳过片头按钮（右下角）
            if showSkipIntro && !adSkipped {
                VStack {
                    Spacer()
                    HStack {
                        Spacer()
                        Button { skipIntro() } label: {
                            HStack(spacing: 6) {
                                Text("跳过片头 \(Int(adBreak?.duration ?? 0))s")
                                Image(systemName: "chevron.right")
                            }
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 18).padding(.vertical, 11)
                            .background(Theme.gradPink)
                            .foregroundColor(.white)
                            .clipShape(Capsule())
                            .shadow(color: Theme.primary.opacity(0.5), radius: 10, y: 4)
                        }
                        .buttonStyle(.plain)
                        .padding(.trailing, 22)
                        .padding(.bottom, showControls ? 250 : 44)
                    }
                }
                .transition(.opacity)
            }

            // 控制面板
            if showControls {
                VStack {
                    topBar
                    Spacer()
                    bottomPanel
                }
                .transition(.opacity)
            }
        }
        .onAppear { setupPlayer() }
        .onDisappear { cleanup() }
    }

    // MARK: - 顶部栏
    private let speedOptions: [Float] = [0.75, 1.0, 1.25, 1.5, 2.0]

    private var topBar: some View {
        HStack(spacing: 12) {
            dismissButton
            titleStack
            Spacer()
            speedMenu
        }
        .padding(.horizontal, 18)
        .padding(.top, 20)
    }

    private var dismissButton: some View {
        Button { dismiss() } label: {
            Image(systemName: "chevron.left")
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(.white)
                .frame(width: 36, height: 36)
                .background(Color.black.opacity(0.45))
                .clipShape(Circle())
        }
        .buttonStyle(.plain)
    }

    private var titleStack: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(video.vod_name).font(.subheadline.weight(.semibold)).foregroundColor(.white).lineLimit(1)
            Text(episode.title).font(.caption2).foregroundColor(.white.opacity(0.7)).lineLimit(1)
        }
    }

    private var speedMenu: some View {
        Menu {
            Toggle(isOn: $adFilterEnabled) {
                Label("自动去广告", systemImage: "shield.lefthalf.filled")
            }
            Divider()
            Section("播放速度") {
                ForEach(speedOptions, id: \.self) { s in
                    Button { setSpeed(s) } label: {
                        HStack {
                            Text(speedLabel(s))
                            if abs(speed - s) < 0.01 { Image(systemName: "checkmark") }
                        }
                    }
                }
            }
        } label: {
            Image(systemName: "ellipsis.circle.fill")
                .font(.system(size: 22))
                .foregroundColor(.white)
                .frame(width: 36, height: 36)
                .background(Color.black.opacity(0.45))
                .clipShape(Circle())
        }
    }

    private func speedLabel(_ s: Float) -> String {
        let n = String(format: "%.2f", s)
        return "\(n)x"
    }

    // MARK: - 底部控制面板
    private var bottomPanel: some View {
        VStack(spacing: 16) {
            // 进度条
            VStack(spacing: 6) {
                HStack {
                    Text(formatTime(progress)).font(.caption2.monospacedDigit()).foregroundColor(.white.opacity(0.85))
                    Spacer()
                    Text(formatTime(duration)).font(.caption2.monospacedDigit()).foregroundColor(.white.opacity(0.85))
                }
                Slider(value: $progress, in: 0...max(duration, 1)) { editing in
                    if !editing { seek() }
                }
                .tint(.pink)
            }

            // 播放控制
            HStack(spacing: 44) {
                Button {
                    player?.seek(to: CMTime(seconds: max(0, progress - 10), preferredTimescale: 600))
                } label: {
                    Image(systemName: "gobackward.10")
                        .font(.system(size: 26)).foregroundColor(.white)
                }
                Button {
                    if isPlaying { player?.pause() } else { player?.play() }
                    isPlaying.toggle()
                } label: {
                    ZStack {
                        Circle().fill(Theme.gradPink).frame(width: 62, height: 62)
                        Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 24, weight: .bold)).foregroundColor(.white)
                            .offset(x: isPlaying ? 0 : 2)
                    }
                    .shadow(color: Theme.primary.opacity(0.5), radius: 12, y: 5)
                }
                Button {
                    player?.seek(to: CMTimeAdd(player?.currentTime() ?? .zero, CMTime(seconds: 10, preferredTimescale: 600)))
                } label: {
                    Image(systemName: "goforward.10")
                        .font(.system(size: 26)).foregroundColor(.white)
                }
            }
            .buttonStyle(.plain)

            // 选集
            if !lines.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Label("选集", systemImage: "square.grid.3x3.fill")
                            .font(.caption.weight(.semibold)).foregroundColor(.white.opacity(0.9))
                        Spacer()
                        Text("\(lines[0].episodes.count) 集").font(.caption2).foregroundColor(.white.opacity(0.6))
                    }
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(lines[0].episodes.prefix(80)) { ep in
                                Button { switchEpisode(ep) } label: {
                                    Text(ep.title)
                                        .font(.caption.weight(.medium))
                                        .padding(.horizontal, 12).padding(.vertical, 8)
                                        .background(ep.url == episode.url ? AnyView(Theme.gradPink) : AnyView(Color.white.opacity(0.14)))
                                        .foregroundColor(.white)
                                        .clipShape(RoundedRectangle(cornerRadius: 9))
                                        .overlay(RoundedRectangle(cornerRadius: 9)
                                            .stroke(ep.url == episode.url ? Color.clear : Color.white.opacity(0.15), lineWidth: 0.8))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }
        }
        .padding(18)
        .background(.ultraThinMaterial)
        .environment(\.colorScheme, .dark)
        .overlay(RoundedRectangle(cornerRadius: 22).stroke(Color.white.opacity(0.12), lineWidth: 0.8))
        .clipShape(RoundedRectangle(cornerRadius: 22))
        .padding(.horizontal, 12)
        .padding(.bottom, 14)
    }

    // MARK: - 播放器生命周期
    private func setupPlayer() {
        guard let url = URL(string: episode.url.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? episode.url) else {
            errorMessage = "播放地址无效"
            return
        }
        resolvedURL = episode.url
        let item = AVPlayerItem(url: url)
        let p = AVPlayer(playerItem: item)
        player = p
        p.play()
        isPlaying = true

        detectAd(url: episode.url)

        timeObserver = p.addPeriodicTimeObserver(forInterval: CMTime(seconds: 0.5, preferredTimescale: 600), queue: .main) { t in
            progress = t.seconds
            if adFilterEnabled, let ad = adBreak, !adSkipped, t.seconds >= 0.5, t.seconds < ad.end {
                autoSkip(to: ad.end)
            }
            if let ad = adBreak, !adSkipped {
                showSkipIntro = t.seconds < ad.end + 2
            }
        }
        Task {
            if let d = try? await item.asset.load(.duration), d.isValid {
                duration = d.seconds
            }
        }
    }

    private func switchEpisode(_ ep: Episode) {
        guard let url = URL(string: ep.url) else { return }
        adBreak = nil; adSkipped = false; adSkippedAutomatically = false; showSkipIntro = false
        let item = AVPlayerItem(url: url)
        player?.replaceCurrentItem(with: item)
        player?.play()
        isPlaying = true
        detectAd(url: ep.url)
    }

    private func detectAd(url: String) {
        guard adFilterEnabled else { return }
        Task {
            if let ad = await M3U8AdDetector.detectIntroAd(from: url) {
                await MainActor.run { adBreak = ad }
            }
        }
    }

    private func autoSkip(to time: Double) {
        adSkipped = true
        adSkippedAutomatically = true
        showSkipIntro = false
        player?.seek(to: CMTime(seconds: time + 0.3, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero)
    }

    private func skipIntro() {
        guard let ad = adBreak else { return }
        autoSkip(to: ad.end)
    }

    private func seek() {
        player?.seek(to: CMTime(seconds: progress, preferredTimescale: 600))
    }

    private func setSpeed(_ s: Float) {
        speed = s
        player?.rate = s
    }

    private func cleanup() {
        if let observer = timeObserver { player?.removeTimeObserver(observer) }
        player?.pause()
        player = nil
    }

    private func formatTime(_ t: Double) -> String {
        guard t.isFinite, t >= 0 else { return "00:00" }
        let m = Int(t) / 60, s = Int(t) % 60
        return String(format: "%02d:%02d", m, s)
    }
}
