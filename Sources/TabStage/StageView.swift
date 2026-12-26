import SwiftUI
import TabStageCore

struct StageView: View {
    @ObservedObject var model: AppModel
    @ObservedObject var stage: StageWindowController
    let id: String
    @ViewState private var targeted = false

    var body: some View {
        let rgb = model.paper.rgb
        ZStack(alignment: .bottom) {
            Color(.sRGB, red: rgb.0, green: rgb.1, blue: rgb.2, opacity: 1)
            if let score = model.current {
                HStack(spacing: 0) {
                    ForEach(model.pages[id, default: []], id: \.self) { number in
                        let page = score.pages[number - 1]
                        PageView(page: page, url: model.store.url(page, in: score),
                                 crop: model.crop, paper: model.paper)
                    }
                }
            }
            if stage.hud {
                StageHUD(model: model, stage: stage).padding(.bottom, 28)
                    .transition(.opacity)
            }
            if targeted || model.busy {
                Label(model.busy ? "正在载入曲谱…" : "松开以切换曲谱", systemImage: "doc.on.doc")
                    .padding().background(.regularMaterial, in: Capsule()).frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .ignoresSafeArea()
        .animation(.easeOut(duration: 0.14), value: stage.hud)
        .dropDestination(for: URL.self) { urls, _ in
            model.load(urls)
            return !urls.isEmpty
        } isTargeted: { targeted = $0 }
    }
}

private struct StageHUD: View {
    @ObservedObject var model: AppModel
    let stage: StageWindowController

    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 14) {
                Text(model.current?.title ?? "").font(.headline).lineLimit(1).truncationMode(.middle)
                Text(model.status).monospacedDigit().foregroundStyle(.secondary).fixedSize()
            }
            HStack(spacing: 6) {
                control("chevron.left", "上一组  ←") { model.turn(-1) }.disabled(model.spread == 0)
                control("chevron.right", "下一组  →") { model.turn(1) }.disabled(model.spread + 1 >= model.groups)
                Divider()
                control("arrow.left.arrow.right", "交换屏幕顺序  S", model.swap).disabled(model.layout.slots.count < 2)
                control("laptopcomputer", "包含内置屏  B", model.toggleBuiltIn, on: model.includesMac).disabled(!model.canInclude)
                control("crop", "智能白边裁剪  C", { model.crop.toggle() }, on: model.crop)
                Divider()
                ForEach(Paper.allCases, id: \.rawValue) { paper in
                    Button { model.paper = paper } label: {
                        let rgb = paper.rgb
                        Circle().fill(Color(.sRGB, red: rgb.0, green: rgb.1, blue: rgb.2, opacity: 1))
                            .frame(width: 21, height: 21)
                            .overlay(Circle().stroke(.secondary.opacity(0.4)))
                            .padding(3)
                            .overlay(Circle().stroke(model.paper == paper ? Color.teal : .clear, lineWidth: 2))
                    }
                    .help("\(paper.title)  \(paper.rawValue)")
                }
                Divider()
                Button { stage.stop() } label: { Label("退出", systemImage: "xmark").padding(7) }
                    .help("返回曲谱库  Esc")
            }
            .buttonStyle(.plain).frame(height: 32)
        }
        .padding(.horizontal, 20).padding(.vertical, 14)
        .frame(maxWidth: 570)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 22))
        .overlay(RoundedRectangle(cornerRadius: 22).stroke(.primary.opacity(0.1)))
        .shadow(color: .black.opacity(0.15), radius: 12, y: 5)
    }

    private func control(_ icon: String, _ title: String, _ action: @escaping () -> Void, on: Bool = false) -> some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: 15, weight: .medium))
                .frame(width: 36, height: 32)
                .background(on ? Color.teal.opacity(0.3) : .clear, in: RoundedRectangle(cornerRadius: 8))
                .contentShape(Rectangle())
        }.help(title).accessibilityLabel(title)
    }
}
