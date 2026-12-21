import Foundation

struct VideoListResult {
    var items: [Video] = []
    var pageCount: Int = 1
}

enum APIError: LocalizedError {
    case badURL
    case invalidResponse
    case emptySource
    case decodeFailed(String)

    var errorDescription: String? {
        switch self {
        case .badURL: return "接口地址无效"
        case .invalidResponse: return "服务器返回异常"
        case .emptySource: return "没有启用的视频源，请先在「源管理」添加并启用"
        case .decodeFailed(let msg): return "解析失败：\(msg)"
        }
    }
}

final class APIClient {
    static let shared = APIClient()
    private init() {}

    /// 苹果 CMS V10：ac=class 获取分类
    func fetchClasses(from source: VideoSource) async throws -> [VodClass] {
        if source.kind == .ddys {
            return [VodClass(typeID: "", typeName: "全部")]
        }
        // 优先用 class 接口
        if let data = try? await get(source, params: ["ac": "class"]),
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let raw = json["class"] as? [[String: Any]], !raw.isEmpty {
            let classes = raw.map {
                VodClass(typeID: J.flex($0["type_id"]), typeName: J.flex($0["type_name"]))
            }.filter { !$0.typeID.isEmpty }
            if !classes.isEmpty { return classes }
        }
        // 降级：从 videolist 里按 type_id/type_name 去重生成分类
        let data = try await get(source, params: ["ac": "videolist", "pg": "1"])
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let list = json["list"] as? [[String: Any]] else {
            throw APIError.decodeFailed("分类不是 JSON 对象")
        }
        var seen = Set<String>()
        var classes: [VodClass] = []
        for item in list {
            let tid = J.flex(item["type_id"])
            let tname = J.flex(item["type_name"])
            guard !tid.isEmpty, !tname.isEmpty, !seen.contains(tid) else { continue }
            seen.insert(tid)
            classes.append(VodClass(typeID: tid, typeName: tname))
        }
        return classes
    }

    /// 苹果 CMS V10：ac=videolist 获取列表/搜索/详情
    func fetchVideos(
        from source: VideoSource,
        categoryID: String? = nil,
        page: Int = 1,
        keyword: String? = nil,
        videoID: String? = nil
    ) async throws -> VideoListResult {
        if source.kind == .ddys {
            if let keyword, !keyword.isEmpty {
                let items = try await DDYSService.search(keyword: keyword)
                return VideoListResult(items: items, pageCount: 1)
            }
            return try await DDYSService.fetchList(page: page)
        }
        var params: [String: String] = ["ac": "videolist", "pg": "\(page)"]
        if let categoryID, !categoryID.isEmpty { params["t"] = categoryID }
        if let keyword, !keyword.isEmpty {
            params["wd"] = keyword
            params["pg"] = "\(page)"
        }
        if let videoID, !videoID.isEmpty {
            params = ["ac": "videolist", "ids": videoID]
        }
        let data = try await get(source, params: params)
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw APIError.decodeFailed("列表不是 JSON 对象")
        }
        let raw = json["list"] as? [[String: Any]] ?? []
        let items = raw.map { Video.parse($0) }
        let pageCount = Int(J.flex(json["pagecount"])) ?? 1
        return VideoListResult(items: items, pageCount: max(1, pageCount))
    }

    /// 直接从详情接口拿播放地址（列表接口有时不带 play_url）
    func fetchDetail(from source: VideoSource, id: String) async throws -> Video? {
        if source.kind == .ddys {
            return try await DDYSService.fetchDetail(slug: id)
        }
        let result = try await fetchVideos(from: source, videoID: id)
        return result.items.first
    }

    /// 测活：统一用 ac=videolist 判断（部分源 ac=class 返回 400，列表接口最可靠）
    func probe(_ source: VideoSource) async -> (ok: Bool, message: String) {
        if source.kind == .ddys {
            do {
                let r = try await DDYSService.fetchList(page: 1)
                return r.items.isEmpty ? (false, "无数据") : (true, "\(r.items.count)条·真实站")
            } catch { return (false, error.localizedDescription) }
        }
        do {
            let data = try await get(source, params: ["ac": "videolist", "pg": "1"])
            guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                return (false, "非 JSON")
            }
            let list = json["list"] as? [[String: Any]] ?? []
            let pages = Int(J.flex(json["pagecount"])) ?? 0
            if list.isEmpty { return (false, "无数据") }
            let hasPlay = list.first?.keys.contains("vod_play_url") ?? false
            return (true, "\(list.count)条/\(pages)页\(hasPlay ? "·带播放" : "")")
        } catch {
            return (false, error.localizedDescription)
        }
    }

    // MARK: - private
    private func get(_ source: VideoSource, params: [String: String]) async throws -> Data {
        guard var components = URLComponents(string: source.api) else { throw APIError.badURL }
        components.queryItems = params.map { URLQueryItem(name: $0.key, value: $0.value) }
        guard let url = components.url else { throw APIError.badURL }

        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
        request.httpMethod = "GET"
        request.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15", forHTTPHeaderField: "User-Agent")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<400).contains(http.statusCode) else {
            throw APIError.invalidResponse
        }
        return data
    }
}

