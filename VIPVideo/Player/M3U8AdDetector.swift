import Foundation

/// 检测到的片头广告段：start=广告起点，end=正片起点
struct AdBreak {
    var start: Double = 0
    var end: Double = 0
    var duration: Double { max(0, end - start) }
}

/// 解析 m3u8 定位 TS 切片广告。
///
/// 采集站的片头广告通常是独立 TS 切片，广告结束后用
/// `#EXT-X-DISCONTINUITY` 切回正片。第一个 discontinuity 的累计时间
/// 就是正片起点；检测不到时由调用方用固定秒数兜底。
enum M3U8AdDetector {

    /// 下载并解析 m3u8，返回片头广告段（无广告返回 nil）
    static func detectIntroAd(from urlString: String) async -> AdBreak? {
        guard let url = URL(string: urlString) else { return nil }
        do {
            var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 12)
            request.setValue("Mozilla/5.0 (iPhone)", forHTTPHeaderField: "User-Agent")
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, (200..<400).contains(http.statusCode) else { return nil }
            // m3u8 一般是 UTF-8；个别 GBK 站用 lossy 兜底
            let text = String(data: data, encoding: .utf8)
                ?? String(decoding: data, as: UTF8.self)
            return parse(text)
        } catch {
            return nil
        }
    }

    /// 解析播放列表文本，找出开头广告段
    static func parse(_ text: String) -> AdBreak? {
        let lines = text.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }

        var elapsed: Double = 0          // 已累计的切片时长
        var currentDuration: Double = 0  // 当前切片的 EXTINF
        var firstDiscontinuity: Double? = nil
        var segmentCount = 0

        for line in lines {
            if line.hasPrefix("#EXTINF:") {
                let raw = line.dropFirst("#EXTINF:".count)
                let value = raw.split(separator: ",", maxSplits: 1).first.map(String.init) ?? ""
                currentDuration = Double(value.trimmingCharacters(in: .whitespaces)) ?? 0
            } else if line.hasPrefix("#EXT-X-DISCONTINUITY") {
                // 只在第一个 discontinuity 记录；广告段结束点
                if firstDiscontinuity == nil {
                    firstDiscontinuity = elapsed
                }
            } else if !line.isEmpty && !line.hasPrefix("#") {
                // 真正的切片 URL 行：把本切片时长累加
                elapsed += currentDuration
                currentDuration = 0
                segmentCount += 1
            }
        }

        guard let end = firstDiscontinuity else { return nil }
        // 广告段应在片头、时长合理（3 秒 ~ 5 分钟），否则视为正常切流不处理
        guard end >= 3, end <= 300, segmentCount >= 2 else { return nil }
        return AdBreak(start: 0, end: end)
    }

    /// 从 m3u8 里提取分片 URL（用于逐片黑帧/时长分析，保留给进阶去广告）
    static func segmentURLs(from text: String, base: URL) -> [URL] {
        text.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty && !$0.hasPrefix("#") }
            .compactMap { URL(string: $0, relativeTo: base)?.absoluteURL }
    }
}
