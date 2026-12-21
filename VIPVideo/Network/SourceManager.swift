import Foundation
import SwiftUI

/// 单个源的健康状态
struct SourceHealth: Codable, Hashable {
    var ok = false
    var latencyMs = 0
    var lastChecked: Date?
    var message = ""

    var label: String {
        guard lastChecked != nil else { return "未检测" }
        return ok ? "可用 · \(latencyMs)ms" : "失效 · \(message)"
    }
}

final class SourceManager: ObservableObject {
    static let shared = SourceManager()

    @Published var sources: [VideoSource] = []
    @Published var currentID = ""
    @Published var health: [String: SourceHealth] = [:]
    @Published var checking = false
    @Published var lastCheck: Date?

    private let storeKey = "vipvideo.sources.v1"
    private let currentKey = "vipvideo.current.v1"
    private let healthKey = "vipvideo.health.v1"
    private let lastCheckKey = "vipvideo.lastcheck.v1"

    init() { load() }

    var current: VideoSource? { sources.first { $0.id == currentID && $0.enabled } }
    var enabledSources: [VideoSource] { sources.filter { $0.enabled } }

    // MARK: - 持久化
    func load() {
        if let data = UserDefaults.standard.data(forKey: storeKey),
           let decoded = try? JSONDecoder().decode([VideoSource].self, from: data),
           !decoded.isEmpty {
            sources = decoded
            // 把内置源中用户还没有的补进来（升级后自动获得新源）
            for builtin in VideoSource.builtins where !sources.contains(where: { $0.api == builtin.api }) {
                sources.append(builtin)
            }
        } else {
            sources = VideoSource.builtins
        }
        if let hdata = UserDefaults.standard.data(forKey: healthKey),
           let decoded = try? JSONDecoder().decode([String: SourceHealth].self, from: hdata) {
            health = decoded
        }
        lastCheck = UserDefaults.standard.object(forKey: lastCheckKey) as? Date

        let saved = UserDefaults.standard.string(forKey: currentKey) ?? ""
        if sources.contains(where: { $0.id == saved && $0.enabled }) {
            currentID = saved
        } else {
            currentID = sources.first { $0.enabled }?.id ?? ""
        }
    }

    func save() {
        if let data = try? JSONEncoder().encode(sources) {
            UserDefaults.standard.set(data, forKey: storeKey)
        }
        UserDefaults.standard.set(currentID, forKey: currentKey)
    }

    private func saveHealth() {
        if let data = try? JSONEncoder().encode(health) {
            UserDefaults.standard.set(data, forKey: healthKey)
        }
        UserDefaults.standard.set(lastCheck, forKey: lastCheckKey)
    }

    // MARK: - 批量导入（核心：粘贴一次搞定）
    /// 每行一个源，支持 `名称,https://...`、`名称 https://...` 或纯 `https://...`
    @discardableResult
    func batchImport(_ text: String) -> Int {
        let lines = text.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        var added = 0
        for line in lines {
            var name = ""
            var api = line
            if let comma = line.firstIndex(of: ",") {
                name = String(line[..<comma]).trimmingCharacters(in: .whitespaces)
                api = String(line[line.index(after: comma)...]).trimmingCharacters(in: .whitespaces)
            } else if let space = line.firstIndex(of: " ") {
                name = String(line[..<space]).trimmingCharacters(in: .whitespaces)
                api = String(line[line.index(after: space)...]).trimmingCharacters(in: .whitespaces)
            }
            guard api.hasPrefix("http") else { continue }
            if api.hasSuffix("/") { api = String(api.dropLast()) }
            guard !sources.contains(where: { $0.api == api }) else { continue }

            let item = VideoSource(
                key: "custom_\(UUID().uuidString.prefix(8))",
                name: name.isEmpty ? hostOf(api) : name,
                api: api,
                enabled: true
            )
            sources.append(item)
            added += 1
        }
        if added > 0 {
            if currentID.isEmpty { currentID = sources.first?.id ?? "" }
            save()
        }
        return added
    }

    private func hostOf(_ api: String) -> String {
        URL(string: api)?.host ?? api
    }

    // MARK: - 自动测活 + 自动选源
    func checkAll() async {
        if checking { return }
        checking = true
        defer { checking = false }

        let snapshot = sources
        let results: [(String, SourceHealth)] = await withTaskGroup(of: (String, SourceHealth).self) { group in
            for s in snapshot {
                group.addTask {
                    let start = Date()
                    let r = await APIClient.shared.probe(s)
                    let ms = Int(Date().timeIntervalSince(start) * 1000)
                    return (s.id, SourceHealth(ok: r.ok, latencyMs: ms,
                                               lastChecked: Date(), message: r.message))
                }
            }
            var acc: [(String, SourceHealth)] = []
            for await item in group { acc.append(item) }
            return acc
        }

        await MainActor.run {
            for (id, h) in results { health[id] = h }
            lastCheck = Date()
            saveHealth()
            autoSelectBest()
        }
    }

    /// 自动切到最优源：无广告源优先，其次按延迟
    func autoSelectBest() {
        let usable = sources.filter { $0.enabled && (health[$0.id]?.ok ?? false) }
        // 广告权重：名字含"无广告"的源优先
        func score(_ s: VideoSource) -> Int {
            let latency = health[s.id]?.latencyMs ?? Int.max
            return s.name.contains("无广告") ? latency / 2 : latency
        }
        let best = usable.min { score($0) < score($1) }
        if let best {
            currentID = best.id
            save()
        }
    }

    // MARK: - 单源操作
    func add(name: String, api: String) {
        let clean = api.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty, clean.hasPrefix("http") else { return }
        let item = VideoSource(
            key: "custom_\(UUID().uuidString.prefix(8))",
            name: name.isEmpty ? hostOf(clean) : name,
            api: clean.hasSuffix("/") ? String(clean.dropLast()) : clean,
            enabled: true
        )
        sources.append(item)
        currentID = item.id
        save()
    }

    func remove(_ source: VideoSource) {
        sources.removeAll { $0.id == source.id }
        health.removeValue(forKey: source.id)
        if currentID == source.id { currentID = sources.first { $0.enabled }?.id ?? "" }
        save(); saveHealth()
    }

    func toggle(_ source: VideoSource) {
        if let i = sources.firstIndex(where: { $0.id == source.id }) {
            sources[i].enabled.toggle()
            if !sources[i].enabled && currentID == source.id {
                currentID = sources.first { $0.enabled }?.id ?? ""
            }
            save()
        }
    }

    func select(_ source: VideoSource) {
        guard source.enabled else { return }
        currentID = source.id
        save()
    }
}
