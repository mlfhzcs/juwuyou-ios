import SwiftUI

struct SourceManagerView: View {
    @EnvironmentObject var sm: SourceManager
    @State private var name = ""
    @State private var api = ""
    @State private var showAdd = false
    @State private var showBatch = false
    @State private var batchText = ""
    @State private var importedTip = ""

    var body: some View {
        ZStack {
            Theme.bgTop.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 20) {
                    // 测速卡
                    speedCard
                    // 源列表
                    sourceList
                    // 添加入口
                    addButtons
                }
                .padding(.top, 12)
                .padding(.bottom, 30)
            }
        }
        .navigationTitle("源管理")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showAdd) { addSheet }
        .sheet(isPresented: $showBatch) { batchSheet }
    }

    // MARK: - 测速卡
    private var speedCard: some View {
        Button { Task { await sm.checkAll() } } label: {
            HStack(spacing: 14) {
                ZStack {
                    Circle().fill(Theme.gradPink).frame(width: 46, height: 46)
                    Image(systemName: "bolt.horizontal.circle.fill")
                        .font(.system(size: 24)).foregroundColor(.white)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Text("一键测速并选最快").font(.headline).foregroundColor(.white)
                    if let last = sm.lastCheck {
                        Text("上次检测 \(last.formatted(.relative(presentation: .named)))")
                            .font(.caption).foregroundColor(.white.opacity(0.75))
                    } else {
                        Text("自动测所有源延迟，切到最快").font(.caption).foregroundColor(.white.opacity(0.75))
                    }
                }
                Spacer()
                if sm.checking { ProgressView().tint(.white) }
                else { Image(systemName: "chevron.right").foregroundColor(.white.opacity(0.7)) }
            }
            .padding(16)
            .background(Theme.gradPurple.opacity(0.85))
            .clipShape(RoundedRectangle(cornerRadius: Theme.rMedium))
            .shadow(color: Theme.accent.opacity(0.35), radius: 10, y: 5)
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 16)
    }

    // MARK: - 源列表
    private var sourceList: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(title: "我的视频源", subtitle: "共 \(sm.sources.count) 个 · 点选切换", icon: "server.rack")
                .padding(.horizontal, 16)

            ForEach(sm.sources) { source in
                sourceRow(source)
            }
        }
    }

    private func sourceRow(_ source: VideoSource) -> some View {
        HStack(spacing: 12) {
            // 序号/图标
            ZStack {
                RoundedRectangle(cornerRadius: 10)
                    .fill(sm.currentID == source.id ? AnyView(Theme.gradPink) : AnyView(Theme.card))
                    .frame(width: 40, height: 40)
                Image(systemName: source.kind == .ddys ? "tv.fill" : "network")
                    .font(.system(size: 18)).foregroundColor(.white)
            }
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    Text(source.name)
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(source.enabled ? .primary : .secondary)
                    if sm.currentID == source.id {
                        Text("当前").font(.caption2.bold())
                            .padding(.horizontal, 7).padding(.vertical, 3)
                            .background(Theme.gradPink).foregroundColor(.white)
                            .clipShape(Capsule())
                    }
                }
                Text(source.api)
                    .font(.caption2).foregroundColor(.secondary).lineLimit(1)
                healthBadge(source)
            }
            Spacer()
            Toggle("", isOn: Binding(get: { source.enabled }, set: { _ in sm.toggle(source) }))
                .labelsHidden().tint(.pink)
        }
        .padding(12)
        .modifier(GlassCard(corner: 14))
        .contentShape(Rectangle())
        .onTapGesture { sm.select(source) }
        .padding(.horizontal, 16)
    }

    @ViewBuilder
    private func healthBadge(_ source: VideoSource) -> some View {
        if let h = sm.health[source.id], h.lastChecked != nil {
            Label(h.label, systemImage: h.ok ? "checkmark.circle.fill" : "xmark.circle.fill")
                .font(.caption2).foregroundColor(h.ok ? .green : .red)
        }
    }

    // MARK: - 添加按钮
    private var addButtons: some View {
        VStack(spacing: 12) {
            Button { showBatch = true } label: {
                Label("批量导入源（推荐）", systemImage: "square.and.arrow.down.on.square.fill")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity).padding(.vertical, 14)
                    .background(Theme.gradBlue.opacity(0.8)).foregroundColor(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
            }
            Button { showAdd = true } label: {
                Label("单个添加", systemImage: "plus.circle.fill")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity).padding(.vertical, 14)
                    .background(Theme.card).foregroundColor(.white)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.cardStroke, lineWidth: 0.8))
            }
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 16)
    }

    // MARK: - Sheet
    private var addSheet: some View {
        NavigationStack {
            ZStack {
                Theme.bgTop.ignoresSafeArea()
                Form {
                    Section("源名称") { TextField("例如：高清源", text: $name) }
                    Section("接口地址") {
                        TextField("https://EXAMPLE.COM/api.php", text: $api)
                            .textInputAutocapitalization(.never).keyboardType(.URL)
                    }
                    Section {
                        Button("保存") {
                            sm.add(name: name, api: api)
                            name = ""; api = ""; showAdd = false
                        }
                        .disabled(!api.hasPrefix("http"))
                    }
                }
            }
            .navigationTitle("添加源")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { showAdd = false } }
            }
        }
    }

    private var batchSheet: some View {
        NavigationStack {
            ZStack {
                Theme.bgTop.ignoresSafeArea()
                VStack(spacing: 14) {
                    Text("每行一个源，粘贴后点「导入并测速」。\n格式：名称,https://接口/api.php\n或直接一行一个 https 链接")
                        .font(.caption).foregroundColor(.secondary)
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    TextEditor(text: $batchText)
                        .font(.system(.footnote, design: .monospaced))
                        .scrollContentBackground(.hidden)
                        .background(Theme.card)
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Theme.cardStroke, lineWidth: 0.8))
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                        .textInputAutocapitalization(.never)

                    if !importedTip.isEmpty {
                        Text(importedTip).font(.caption).foregroundColor(.green)
                    }

                    Button {
                        let n = sm.batchImport(batchText)
                        importedTip = "已导入 \(n) 个源，正在测速…"
                        batchText = ""
                        Task {
                            await sm.checkAll()
                            await MainActor.run { showBatch = false }
                        }
                    } label: {
                        Label("导入并测速", systemImage: "bolt.fill").frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                    }
                    .buttonStyle(.borderedProminent).tint(.pink)
                    .disabled(!batchText.contains("http"))

                    Spacer()
                }
                .padding()
            }
            .navigationTitle("批量导入")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { showBatch = false } }
            }
        }
    }
}
