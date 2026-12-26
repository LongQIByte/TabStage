import SwiftUI
import TabStageCore

extension Color {
    static let stageTeal = Color(red: 0.02, green: 0.49, blue: 0.46)
}

struct LibraryView: View {
    @ObservedObject var model: AppModel
    @ViewState private var targeted = false

    var body: some View {
        HStack(spacing: 0) {
            Sidebar(model: model).frame(width: 230)
            Divider()
            VStack(alignment: .leading, spacing: 16) {
                header
                DisplayBoard(model: model)
                switches
                Divider()
                PageShelf(model: model)
                bottom
            }
            .padding(.horizontal, 26).padding(.bottom, 23).padding(.top, 28)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(nsColor: .windowBackgroundColor))
        }
        .ignoresSafeArea(.container, edges: .top)
        .tint(.stageTeal)
        .overlay {
            if targeted {
                RoundedRectangle(cornerRadius: 16).fill(Color.stageTeal.opacity(0.12))
                    .strokeBorder(Color.stageTeal, lineWidth: 3).padding(5).allowsHitTesting(false)
            }
        }
        .dropDestination(for: URL.self) { urls, _ in
            model.load(urls)
            return !urls.isEmpty
        } isTargeted: { targeted = $0 }
        .alert("TabStage", isPresented: Binding(get: { model.error != nil }, set: { if !$0 { model.error = nil } })) {
            Button("知道了") { model.error = nil }
        } message: { Text(model.error ?? "") }
    }

    private var header: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 5) {
                Text(model.current?.title ?? "选择或导入曲谱")
                    .font(.system(size: 23, weight: .semibold)).lineLimit(1).truncationMode(.middle)
                HStack(spacing: 6) {
                    Image(systemName: model.groups == 1 ? "checkmark.circle.fill" : "rectangle.split.3x1")
                        .foregroundStyle(Color.stageTeal)
                    Text(model.status).monospacedDigit().foregroundStyle(.secondary)
                }
            }
            Spacer()
            if model.groups > 1 {
                Button { model.turn(-1) } label: { Image(systemName: "chevron.left") }.disabled(model.spread == 0)
                Button { model.turn(1) } label: { Image(systemName: "chevron.right") }.disabled(model.spread == model.groups - 1)
            }
            Menu {
                Toggle("智能白边裁剪", isOn: $model.crop)
                Picker("纸张", selection: $model.paper) {
                    ForEach(Paper.allCases, id: \.rawValue) { Text($0.title).tag($0) }
                }
                Divider()
                Button("恢复默认屏幕布局", action: model.resetLayout)
            } label: { Label("显示选项", systemImage: "slider.horizontal.3") }
            .fixedSize()
        }
    }

    private var switches: some View {
        HStack(spacing: 15) {
            Button(action: model.swap) {
                Label("交换屏幕顺序", systemImage: "arrow.left.arrow.right")
            }.disabled(model.layout.slots.count < 2)
            Spacer()
            Toggle("包含 MacBook 内置屏", isOn: Binding(get: { model.includesMac }, set: { _ in model.toggleBuiltIn() }))
                .disabled(!model.canInclude)
            Toggle("放入自动进入看谱模式", isOn: $model.autoOpen)
        }
        .toggleStyle(.switch).controlSize(.small)
    }

    private var bottom: some View {
        HStack(spacing: 18) {
            Button { model.choose() } label: {
                HStack(spacing: 10) {
                    Image(systemName: "tray.and.arrow.down").font(.title2)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("拖入图片、文件夹或 PDF").fontWeight(.medium)
                        Text("也可点此选择文件  ⌘O").font(.caption).foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 60)
                .contentShape(Rectangle())
                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.secondary.opacity(0.42),
                                                                          style: StrokeStyle(lineWidth: 1, dash: [5, 4])))
            }
            .buttonStyle(.plain).disabled(model.busy)
            Button(action: model.enter) {
                HStack(spacing: 10) {
                    if model.busy { ProgressView().controlSize(.small) }
                    else { Image(systemName: "arrow.up.left.and.arrow.down.right") }
                    Text(model.busy ? "正在载入…" : "进入多屏看谱模式").fontWeight(.semibold)
                    Image(systemName: "return").opacity(0.77)
                }
                .font(.system(size: 16)).frame(width: 273, height: 60)
                .foregroundStyle(.white).background(Color.stageTeal.gradient, in: RoundedRectangle(cornerRadius: 14))
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain).keyboardShortcut(.defaultAction)
            .opacity(model.canEnter ? 1 : 0.55)
            .disabled(!model.canEnter)
        }
    }
}

private struct Sidebar: View {
    @ObservedObject var model: AppModel
    @ViewState private var editing: UUID?
    @ViewState private var newTitle = ""
    @ViewState private var removing: Score?
    @FocusState private var searching: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            HStack(spacing: 9) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 44, height: 44)
                VStack(alignment: .leading, spacing: 1) {
                    Text("TabStage").font(.system(size: 19, weight: .bold, design: .rounded))
                    Text("吉他谱多屏展台").font(.caption).foregroundStyle(.secondary)
                }
            }.padding(.top, 38)
            HStack {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("搜索曲谱", text: $model.query).textFieldStyle(.plain).focused($searching)
                    .onSubmit {
                        searching = false
                        if !model.query.isEmpty, let first = filtered.first { model.select(first.id) }
                        if !filtered.isEmpty { model.enter() }
                    }
                if !model.query.isEmpty {
                    Button { model.query = "" } label: { Image(systemName: "xmark.circle.fill") }.buttonStyle(.plain)
                }
            }
            .padding(8).background(.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 9))
            HStack {
                Text("曲谱库").fontWeight(.medium)
                Spacer()
                Text("最近打开").font(.caption)
            }.foregroundStyle(.secondary)
            ScrollView {
                LazyVStack(spacing: 5) {
                    ForEach(filtered) { score in row(score) }
                    if filtered.isEmpty { Text(model.query.isEmpty ? "还没有曲谱" : "没有匹配的曲谱").foregroundStyle(.secondary).padding(.top) }
                }
            }
            Divider()
            Group {
                Button { model.choose() } label: { action("导入新谱", "plus.circle", "⌘O") }
                Button { searching = false; model.paste() } label: { action("粘贴曲谱", "doc.on.clipboard", "⌘V") }
            }.buttonStyle(.plain).disabled(model.busy)
        }
        .padding(.horizontal, 15).padding(.bottom, 25).background(.regularMaterial)
        .alert("重命名曲谱", isPresented: Binding(get: { editing != nil }, set: { if !$0 { editing = nil } })) {
            TextField("曲名", text: $newTitle)
            Button("取消", role: .cancel) {}
            Button("保存") {
                if let editing { model.edit(editing) { $0.title = newTitle.trimmingCharacters(in: .whitespacesAndNewlines) } }
            }.disabled(newTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .alert("从曲谱库删除「\(removing?.title ?? "")」？",
               isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }), presenting: removing) { score in
            Button("取消", role: .cancel) {}
            Button("移到废纸篓", role: .destructive) { model.delete(score) }
        } message: { _ in Text("只移除应用保存的副本，原文件保留。") }
    }

    private var filtered: [Score] {
        model.scores.filter { model.query.isEmpty || $0.title.localizedStandardContains(model.query) }
    }

    private func action(_ title: String, _ icon: String, _ keys: String) -> some View {
        HStack {
            Label(title, systemImage: icon)
            Spacer()
            Text(keys).foregroundStyle(.secondary)
        }.padding(.horizontal, 5).contentShape(Rectangle())
    }

    private func row(_ score: Score) -> some View {
        let selected = model.selection == score.id
        return HStack(spacing: 7) {
            Image(systemName: "music.note.list").foregroundStyle(selected ? Color.white : Color.secondary)
            Text(score.title).lineLimit(2).frame(maxWidth: .infinity, alignment: .leading)
            Text("\(score.pages.count) 页").font(.caption).fixedSize()
                .padding(.horizontal, 6).padding(.vertical, 3)
                .background(.primary.opacity(0.1), in: Capsule())
        }
        .padding(10).frame(minHeight: 47)
        .foregroundStyle(selected ? Color.white : Color.primary)
        .background(selected ? Color.stageTeal : Color.clear, in: RoundedRectangle(cornerRadius: 10))
        .contentShape(Rectangle())
        .onTapGesture(count: 2) { searching = false; model.select(score.id); model.enter() }
        .onTapGesture { searching = false; model.select(score.id) }
        .contextMenu {
            Button("重命名…") { newTitle = score.title; editing = score.id }
            Button("在 Finder 中显示") {
                NSWorkspace.shared.activateFileViewerSelecting([model.store.directory(score)])
            }
            Divider()
            Button("删除…", role: .destructive) { removing = score }
        }
    }
}
