import SwiftUI
import TabStageCore

struct PageView: View {
    let page: ScorePage
    let url: URL
    var crop = false
    var paper: Paper = .white
    @Environment(\.displayScale) private var scale
    @ViewState private var image: CGImage?
    @ViewState private var failure: String?

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let key = "\(page.id)-\(page.turns)-\(size)-\(scale)-\(crop)-\(paper.rawValue)"
            ZStack {
                if let image {
                    Image(decorative: image, scale: scale)
                        .resizable().interpolation(.high).scaledToFit()
                } else if let failure {
                    Label(failure, systemImage: "exclamationmark.triangle")
                        .font(.caption).foregroundStyle(.orange).padding(6)
                } else {
                    ProgressView().controlSize(.small)
                }
            }
            .frame(width: size.width, height: size.height)
            .task(id: key) {
                image = nil
                failure = nil
                guard size.width > 0, size.height > 0 else { return }
                do {
                    let result = try await PageRenderer.shared.render(page: page, url: url, points: size,
                                                                      scale: scale, crop: crop, paper: paper)
                    try Task.checkCancellation()
                    image = result
                } catch {
                    if !Task.isCancelled { failure = error.localizedDescription }
                }
            }
        }
    }
}
