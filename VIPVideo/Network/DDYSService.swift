import Foundation

/// 低端影视（ddys.io）专用适配器。
/// 该站不是苹果 CMS，而是自建站：
///   列表  https://ddys.io/movie/ 或 /movie/page/N
///   详情  https://ddys.io/movie/{slug}  → 页面内 switchSource(id,'m3u8','m3u8')
/// 这里直接解析 HTML 提取条目和播放地址，产出统一的 Video 模型。
enum DDYSService {

    static let base = "https://ddys.io"

    // MARK: - 列表
    /// 解析 /movie/ 或 /movie/page/N 列表页，返回 [Video]
    static func parseList(_ html: String) -> [Video] {
        var result: [Video] = []
        // 普通字符串 + 转义引号，避免原始字符串里 # 与分隔符冲突
        let pattern = "<a[^>]+href=\"(/movie/[^\"#?]+)\"[^>]*>(.*?)</a>"
        guard let re = try? NSRegularExpression(pattern: pattern, options: [.dotMatchesLineSeparators]) else { return [] }
        let ns = html as NSString
        let matches = re.matches(in: html, options: [], range: NSRange(location: 0, length: ns.length))
        var seen = Set<String>()
        for m in matches {
            let href = ns.substring(with: m.range(at: 1))
            let block = ns.substring(with: m.range(at: 2))
            let slug = (href as NSString).lastPathComponent
            guard !slug.isEmpty, !seen.contains(slug) else { continue }
            guard let title = firstCapture(in: block, pattern: "<h[234][^>]*>(.*?)</h[234]>")
                    ?? firstCapture(in: block, pattern: "alt=\"([^\"]+)\"") else { continue }
            let cleanTitle = stripTags(title).trimmingCharacters(in: .whitespacesAndNewlines)
            guard !cleanTitle.isEmpty else { continue }
            seen.insert(slug)

            var v = Video()
            v.vod_id = slug
            v.vod_name = cleanTitle
            v.vod_pic = firstCapture(in: block, pattern: "src=\"([^\"]+\\.(?:jpg|jpeg|webp|png))\"")
                .map { $0.hasPrefix("http") ? $0 : base + $0 } ?? ""
            v.vod_remarks = firstCapture(in: block, pattern: "<span[^>]*class=\"[^\"]*(?:rating|score)[^\"]*\"[^>]*>(.*?)</span>")
                .map { stripTags($0) } ?? ""
            v.type_name = "低端影视"
            v.vod_play_from = "ddys"
            // 列表页无播放地址，留空；DetailView 会走 fetchDetail 解析真实 m3u8
            v.vod_play_url = ""
            result.append(v)
        }
        return result
    }

    /// 解析详情页里的 m3u8 播放源
    /// 形如：switchSource(85874, 'https://xxx/index.m3u8', 'm3u8')
    static func parseDetail(_ html: String) -> [Episode] {
        var episodes: [Episode] = []
        let pattern = "switchSource\\(\\s*\\d+\\s*,\\s*'([^']+)'\\s*,\\s*'(m3u8|mp4)'"
        guard let re = try? NSRegularExpression(pattern: pattern, options: []) else { return [] }
        let ns = html as NSString
        let matches = re.matches(in: html, options: [], range: NSRange(location: 0, length: ns.length))
        var seen = Set<String>()
        for (i, m) in matches.enumerated() {
            let url = ns.substring(with: m.range(at: 1))
            guard !seen.contains(url) else { continue }
            seen.insert(url)
            let isM3U8 = ns.substring(with: m.range(at: 2)) == "m3u8"
            episodes.append(Episode(title: "线路\(i + 1)\(isM3U8 ? "·m3u8" : "")", url: url))
        }
        return episodes
    }

    // MARK: - 网络
    static func fetchList(page: Int) async throws -> VideoListResult {
        let path = page <= 1 ? "/movie/" : "/movie/page/\(page)"
        let html = try await getString(path)
        let items = parseList(html)
        return VideoListResult(items: items, pageCount: 267)
    }

    static func search(keyword: String) async throws -> [Video] {
        let enc = keyword.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? keyword
        let data = try await get("/api/search-suggest?q=\(enc)")
        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let arr = json["data"] as? [[String: Any]] else { return [] }
        return arr.compactMap { d in
            let title = J.flex(d["title"])
            let url = J.flex(d["url"])
            let slug = (url as NSString).lastPathComponent
            guard !title.isEmpty, !slug.isEmpty else { return nil }
            var v = Video()
            v.vod_id = slug
            v.vod_name = title
            v.vod_year = J.flex(d["year"])
            v.vod_score = J.flex(d["rating"])
            v.type_name = J.flex(d["type"])
            v.vod_play_from = "ddys"
            v.vod_play_url = ""
            return v
        }
    }

    static func fetchDetail(slug: String) async throws -> Video? {
        let html = try await getString("/movie/\(slug)")
        let eps = parseDetail(html)
        guard !eps.isEmpty else { return nil }
        var v = Video()
        v.vod_id = slug
        v.vod_name = firstCapture(in: html, pattern: "<h1[^>]*>(.*?)</h1>")
            .map { stripTags($0) } ?? slug
        v.vod_pic = firstCapture(in: html, pattern: "src=\"([^\"]+\\.(?:jpg|jpeg|webp|png))\"")
            .map { $0.hasPrefix("http") ? $0 : base + $0 } ?? ""
        v.type_name = "低端影视"
        v.vod_play_from = eps.map { $0.title }.joined(separator: "$$$")
        // 每条线路用 $$$ 分隔，线路内是「标题$地址」，多线路时 playLines 会正确拆成多个 tab
        v.vod_play_url = eps.map { "\($0.title)$\($0.url)" }.joined(separator: "$$$")
        return v
    }

    // MARK: - 工具
    private static func get(_ path: String) async throws -> Data {
        guard let url = URL(string: base + path) else { throw APIError.badURL }
        var req = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 25)
        req.setValue("Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 Chrome/120", forHTTPHeaderField: "User-Agent")
        req.setValue(base + "/", forHTTPHeaderField: "Referer")
        let (data, resp) = try await URLSession.shared.data(for: req)
        guard let http = resp as? HTTPURLResponse, (200..<400).contains(http.statusCode) else {
            throw APIError.invalidResponse
        }
        return data
    }

    /// 返回 UTF-8 字符串（HTML 解析用）
    private static func getString(_ path: String) async throws -> String {
        let data = try await get(path)
        return String(data: data, encoding: .utf8)
            ?? String(decoding: data, as: UTF8.self)
    }

    private static func firstCapture(in text: String, pattern: String) -> String? {
        guard let re = try? NSRegularExpression(pattern: pattern, options: [.dotMatchesLineSeparators]),
              let m = re.firstMatch(in: text, options: [], range: NSRange(location: 0, length: (text as NSString).length)),
              m.numberOfRanges > 1 else { return nil }
        return (text as NSString).substring(with: m.range(at: 1))
    }

    private static func stripTags(_ s: String) -> String {
        guard let re = try? NSRegularExpression(pattern: "<[^>]+>", options: []) else { return s }
        let ns = s as NSString
        return re.stringByReplacingMatches(in: s, options: [], range: NSRange(location: 0, length: ns.length), withTemplate: "")
    }
}
