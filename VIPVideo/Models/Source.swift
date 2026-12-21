import Foundation

/// 采集站源配置。api 填苹果 CMS V10 的接口根地址，例如 https://EXAMPLE.COM/api.php
enum SourceKind: String, Codable {
    case maccms   // 苹果 CMS V10 标准接口
    case ddys     // 低端影视专用适配器
}

struct VideoSource: Identifiable, Codable, Hashable {
    var id: String { key }
    var key: String
    var name: String
    var api: String
    var enabled: Bool = true
    var kind: SourceKind = .maccms

    /// 内置源（2026-12-21 本机实测可用）
    static let builtins: [VideoSource] = [
        VideoSource(key: "builtin_juliang", name: "巨量资源（无广告·首选）", api: "https://api.juliang.live/api/provide/vod/", enabled: true, kind: .maccms),
        VideoSource(key: "builtin_ddys", name: "低端影视（真实站·无广告）", api: "https://ddys.io", enabled: true, kind: .ddys),
        VideoSource(key: "builtin_360zy", name: "360资源", api: "https://360zyzz.com/api.php/provide/vod/", enabled: true, kind: .maccms),
        VideoSource(key: "builtin_lzzy", name: "量子资源", api: "https://lzzyapi.com/api.php/provide/vod/", enabled: true, kind: .maccms),
        VideoSource(key: "builtin_jisuziyuan", name: "极速资源", api: "https://www.jisuziyuan.com/api.php/provide/vod/", enabled: true, kind: .maccms),
        VideoSource(key: "builtin_jinying", name: "金鹰资源", api: "https://jyzy1.com/provide/vod/from/jinyingm3u8/at/json", enabled: true, kind: .maccms),
        VideoSource(key: "builtin_mdzy", name: "魔都资源（备用）", api: "https://www.mdzyapi.com/api.php/provide/vod/", enabled: true, kind: .maccms),
        VideoSource(key: "builtin_bfzy", name: "暴风资源（备用）", api: "https://bfzyapi.com/api.php/provide/vod/", enabled: false, kind: .maccms)
    ]
}

