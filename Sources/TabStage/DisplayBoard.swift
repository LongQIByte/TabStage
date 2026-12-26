import SwiftUI
import TabStageCore

struct DisplayBoard: View {
    @ObservedObject var model: AppModel
    @ViewState private var chooser: String?

    var body: some View {
        HStack(spacing: 0) {
            GeometryReader { proxy in
                let bounds = model.displays.reduce(CGRect.null) { $0.union($1.frame) }
                let factor = min(proxy.size.width / max(1, bounds.width), proxy.size.height / max(1, bounds.height))
                ZStack(alignment: .topLeading) {
                    ForEach(model.displays) { display in
                        let frame = display.frame
                        let w = max(1, frame.width * factor - 4)
                        let h = max(1, frame.height * factor - 4)
                        screenButton(display, location: "map") {
                            monitor(display, width: w, height: h)
                        }
                        .frame(width: w, height: h)
                        .position(x: proxy.size.width / 2 + (frame.midX - bounds.midX) * factor,
                                  y: proxy.size.height / 2 - (frame.midY - bounds.midY) * factor)
                    }
                }
                .frame(width: proxy.size.width, height: proxy.size.height)
            }
            .padding(17)
            .background {
                Canvas { context, size in
                    for x in stride(from: 9.0, to: size.width, by: 16.0) {
                        for y in stride(from: 9.0, to: size.height, by: 16.0) {
                            context.fill(Path(ellipseIn: CGRect(x: x, y: y, width: 1.5, height: 1.5)),
                                         with: .color(.secondary.opacity(0.20)))
                        }
                    }
                }
            }
            Divider()
            VStack(alignment: .leading, spacing: 11) {
                HStack {
                    Text("屏幕布局").font(.headline)
                    Spacer()
                    Text("\(model.layout.capacity) 页 / 组").font(.caption).foregroundStyle(.secondary)
                }
                ScrollView {
                    VStack(spacing: 8) {
                        ForEach(ordered) { display in
                            screenButton(display, location: "list") { detail(display) }
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                Text("点击屏幕可调整页数").font(.caption).foregroundStyle(.secondary)
            }.padding(16).frame(width: 241)
        }
        .frame(minHeight: 190, maxHeight: .infinity)
        .background(.background, in: RoundedRectangle(cornerRadius: 15))
        .clipShape(RoundedRectangle(cornerRadius: 15))
        .overlay(RoundedRectangle(cornerRadius: 15).stroke(.primary.opacity(0.10)))
    }

    private var ordered: [Display] {
        let enabled = model.layout.slots.map(\.display)
        let ids = Set(enabled.map(\.id))
        return enabled + model.displays.filter { !ids.contains($0.id) }
    }

    private func screenButton<Content: View>(_ display: Display, location: String,
                                              @ViewBuilder label: () -> Content) -> some View {
        let key = location + display.id
        let isOpen = Binding(get: { chooser == key }, set: { if !$0 && chooser == key { chooser = nil } })
        return Button { chooser = key } label: { label() }
            .buttonStyle(.plain)
            .help("调整\(display.name)每组显示的页数")
            .popover(isPresented: isOpen) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("\(display.name) · \(display.orientation)").font(.headline)
                    Divider()
                    ForEach(Capacity.allCases, id: \.rawValue) { value in
                        let chosen = model.preferences.overrides[display.id] ?? .auto
                        Button {
                            chooser = nil
                            model.setCapacity(value, for: display)
                        } label: {
                            HStack {
                                Text(value == .auto ? "自动（\(display.defaultCapacity) 页）" : value.title)
                                Spacer()
                                if chosen == value { Image(systemName: "checkmark").foregroundStyle(Color.stageTeal) }
                            }
                            .padding(5).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .disabled(value == .off && model.layout.slots.count == 1 && model.layout.slots.first?.id == display.id)
                    }
                }
                .padding(14).frame(width: 218)
            }
    }

    private func detail(_ screen: Display) -> some View {
        let index = model.layout.slots.firstIndex { $0.id == screen.id }
        let mode = model.preferences.overrides[screen.id] ?? .auto
        let pages = model.pages[screen.id, default: []]
        let summary = pages.isEmpty ? "空闲" : "第 " + pages.map(String.init).joined(separator: "、") + " 页"
        return HStack(spacing: 9) {
            Text(index.map { "\($0 + 1)" } ?? "–").monospacedDigit().fontWeight(.medium)
                .frame(width: 23, height: 23)
                .background(index == nil ? Color.secondary.opacity(0.13) : Color.stageTeal.opacity(0.15), in: Circle())
            VStack(alignment: .leading, spacing: 3) {
                Text(screen.name).lineLimit(1).font(.system(size: 12, weight: .medium))
                Text(index == nil ? "已排除" : "\(mode.title) · \(summary)").lineLimit(1).font(.caption).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.up.chevron.down").font(.caption).foregroundStyle(.secondary)
        }
        .padding(.horizontal, 4).padding(.vertical, 3)
        .foregroundStyle(index == nil ? Color.secondary : .primary)
        .contentShape(Rectangle())
    }

    private func monitor(_ screen: Display, width: CGFloat, height: CGFloat) -> some View {
        let active = model.layout.slots.contains { $0.id == screen.id }
        let pages = model.pages[screen.id, default: []]
        return VStack(spacing: 4) {
            if height > 48 {
                Text(screen.name).font(.system(size: 11, weight: .medium)).lineLimit(1).minimumScaleFactor(0.65)
            }
            if !active || pages.isEmpty {
                Text(active ? "空闲" : "已排除").font(.caption).lineLimit(1).minimumScaleFactor(0.60)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                HStack(spacing: 4) {
                    ForEach(pages, id: \.self) { number in
                        Text("第 \(number) 页").font(.system(size: 13, weight: .semibold))
                            .lineLimit(1).minimumScaleFactor(0.55)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .foregroundStyle(Color(red: 0.02, green: 0.32, blue: 0.31))
                            .background(.white.opacity(0.96), in: RoundedRectangle(cornerRadius: 4))
                    }
                }
            }
        }
        .padding(6).frame(width: width, height: height)
        .foregroundStyle(active ? Color.white : .secondary)
        .background {
            if active {
                RoundedRectangle(cornerRadius: 9).fill(Color.stageTeal.gradient)
            } else {
                RoundedRectangle(cornerRadius: 9).fill(.secondary.opacity(0.09))
                    .strokeBorder(.secondary.opacity(0.45), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
            }
        }.contentShape(Rectangle())
    }
}
