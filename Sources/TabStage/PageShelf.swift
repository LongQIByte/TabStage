import SwiftUI
import TabStageCore

struct PageShelf: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Text("曲谱页面").font(.headline)
                if model.pasteSession != nil {
                    Text("继续按 ⌘V 追加图片").foregroundStyle(.secondary)
                    Button("完成粘贴", action: model.finishPasting)
                } else {
                    Text("拖动调整页序").font(.callout).foregroundStyle(.secondary)
                }
                Spacer()
                Button { model.choose(append: true) } label: {
                    Label("添加页面", systemImage: "plus")
                }.disabled(model.current == nil || model.busy)
            }
            if let score = model.current {
                ScrollView(.horizontal) {
                    LazyHStack(spacing: 15) {
                        ForEach(Array(score.pages.enumerated()), id: \.element.id) { i, page in
                            cell(score, page, i)
                        }
                    }
                    .padding(.horizontal, 4)
                }.frame(height: 145)
            } else {
                Text("导入后在这里预览与整理页面").foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 145)
            }
        }
    }

    private func cell(_ score: Score, _ page: ScorePage, _ i: Int) -> some View {
        let selected = i / max(1, model.layout.capacity) == model.spread
        return VStack(spacing: 5) {
            PageView(page: page, url: model.store.url(page, in: score))
                .frame(width: 86, height: 108).background(.white)
                .clipShape(RoundedRectangle(cornerRadius: 4))
                .shadow(color: .black.opacity(0.11), radius: 2, y: 1)
                .padding(3)
                .overlay(RoundedRectangle(cornerRadius: 7).stroke(selected ? Color.stageTeal : .clear, lineWidth: 1.5))
                .contentShape(Rectangle())
                .onTapGesture { model.turn(i / max(1, model.layout.capacity) - model.spread) }
                .draggable(page.id.uuidString)
                .dropDestination(for: String.self) { strings, _ in
                    guard let source = strings.first.flatMap(UUID.init(uuidString:)),
                          score.pages.contains(where: { $0.id == source }) else { return false }
                    model.edit(score.id) { $0.move(source, to: page.id) }
                    return true
                }
            HStack(spacing: 10) {
                Text("\(i + 1)").monospacedDigit()
                Spacer()
                Button {
                    model.edit(score.id) { item in
                        if let index = item.pages.firstIndex(where: { $0.id == page.id }) {
                            item.pages[index].turns = (item.pages[index].turns + 1) % 4
                        }
                    }
                } label: { Image(systemName: "rotate.right") }.help("顺时针旋转 90°")
                Button {
                    model.edit(score.id) { $0.pages.removeAll { $0.id == page.id } }
                } label: { Image(systemName: "minus.circle") }
                    .disabled(score.pages.count < 2).help("移除此页")
            }
            .buttonStyle(.plain).font(.caption).foregroundStyle(.secondary).padding(.horizontal, 3)
        }.frame(width: 94)
    }
}
