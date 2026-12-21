import Foundation

/// 视频条目：兼容苹果 CMS V10 返回的字段（值可能是字符串或数字）
struct Video: Identifiable, Hashable, Codable {
    var id: String { vod_id }

    var vod_id: String = ""
    var vod_name: String = ""
    var vod_pic: String = ""
    var vod_remarks: String = ""
    var vod_content: String = ""
    var vod_year: String = ""
    var vod_area: String = ""
    var vod_actor: String = ""
    var vod_director: String = ""
    var vod_class: String = ""
    var type_name: String = ""
    var vod_score: String = ""
    var vod_play_url: String = ""
    var vod_play_from: String = ""
    var vod_play_note: String = ""

    static func parse(_ dict: [String: Any]) -> Video {
        var v = Video()
        v.vod_id = J.flex(dict["vod_id"])
        v.vod_name = J.flex(dict["vod_name"])
        v.vod_pic = J.flex(dict["vod_pic"])
        v.vod_remarks = J.flex(dict["vod_remarks"])
        v.vod_content = J.flex(dict["vod_content"])
        v.vod_year = J.flex(dict["vod_year"])
        v.vod_area = J.flex(dict["vod_area"])
        v.vod_actor = J.flex(dict["vod_actor"])
        v.vod_director = J.flex(dict["vod_director"])
        v.vod_class = J.flex(dict["vod_class"])
        v.type_name = J.flex(dict["type_name"])
        v.vod_score = J.flex(dict["vod_score"])
        v.vod_play_url = J.flex(dict["vod_play_url"])
        v.vod_play_from = J.flex(dict["vod_play_from"])
        v.vod_play_note = J.flex(dict["vod_play_note"])
        return v
    }

    /// 把苹果 CMS 的 vod_play_url 解析为 [线路名: [剧集]]
    var playLines: [PlayLine] {
        let trimmed = vod_play_url.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return [] }

        var rawLines: [String] = []
        if trimmed.contains("$$$") {
            rawLines = trimmed.components(separatedBy: "$$$").filter { !$0.isEmpty }
        } else {
            rawLines = [trimmed]
        }

        var names = vod_play_from.components(separatedBy: "$$$").filter { !$0.isEmpty }
        var result: [PlayLine] = []
        for (i, raw) in rawLines.enumerated() {
            let parts = raw.split(separator: "$", maxSplits: 1, omittingEmptySubsequences: false)
            let lineName = i < names.count ? names[i] : (parts.first.map(String.init) ?? "线路\(i + 1)")
            let body = parts.count > 1 ? String(parts[1]) : String(parts.first ?? "")
            var episodes: [Episode] = []
            for chunk in body.split(separator: "#") {
                let seg = chunk.split(separator: "$", maxSplits: 1, omittingEmptySubsequences: false)
                if seg.count == 2 {
                    episodes.append(Episode(title: String(seg[0]), url: String(seg[1])))
                } else if seg.count == 1, !seg[0].isEmpty {
                    episodes.append(Episode(title: "播放", url: String(seg[0])))
                }
            }
            if !episodes.isEmpty {
                result.append(PlayLine(name: lineName, episodes: episodes))
            }
        }
        return result
    }
}

struct PlayLine: Identifiable, Hashable {
    var id: String { name }
    var name: String
    var episodes: [Episode]
}

struct Episode: Identifiable, Hashable {
    var id: String { url }
    var title: String
    var url: String
}

/// 分类
struct VodClass: Identifiable, Hashable, Codable {
    var id: String { typeID }
    var typeID: String
    var typeName: String
}

/// 网络层通用 JSON 取值（兼容 NSNumber / String / NSNull）
enum J {
    static func flex(_ value: Any?) -> String {
        guard let value else { return "" }
        if let str = value as? String { return str.trimmingCharacters(in: .whitespacesAndNewlines) }
        if let num = value as? NSNumber { return num.stringValue }
        if let arr = value as? [Any] { return arr.map { flex($0) }.joined(separator: ",") }
        return ""
    }
}

