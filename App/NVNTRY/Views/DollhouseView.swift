import SwiftUI

/// The house as the home screen: spaces drawn as a 3D floor plan, colored and labeled by status.
/// Drawn from each space's plan position; a room scan will feed the same positions later.
struct DollhouseView: View {
    let spaces: [Space]
    @State private var zoom: CGFloat = 1
    @GestureState private var pinch: CGFloat = 1
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var planned: [Space] { spaces.filter { $0.isOnPlan } }

    var body: some View {
        Canvas { context, size in
            draw(in: context, size: size)
        }
        .frame(height: 280)
        .scaleEffect(min(max(zoom * pinch, 1), 3))
        .animation(reduceMotion ? nil : .snappy, value: zoom)
        .gesture(
            MagnifyGesture()
                .updating($pinch) { value, state, _ in state = value.magnification }
                .onEnded { value in zoom = min(max(zoom * value.magnification, 1), 3) }
        )
        .onTapGesture(count: 2) { zoom = 1 }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilitySummary)
    }

    private var accessibilitySummary: String {
        let parts = planned.map { "\($0.name), \($0.worstState().word)" }
        return "Drawing of your home. " + parts.joined(separator: ". ")
    }

    private func iso(_ x: Double, _ y: Double) -> CGPoint {
        CGPoint(x: (x - y) * 0.866, y: (x + y) * 0.5)
    }

    private func corners(_ s: Space, shift: Double = 0) -> [CGPoint] {
        let x = s.planX + shift, y = s.planY + shift
        return [iso(x, y), iso(x + s.planW, y), iso(x + s.planW, y + s.planH), iso(x, y + s.planH)]
    }

    private func draw(in context: GraphicsContext, size: CGSize) {
        let rooms = planned
        guard !rooms.isEmpty else { return }
        let depth = 0.7
        let all = rooms.flatMap { corners($0) + corners($0, shift: depth) }
        let minX = all.map(\.x).min() ?? 0, maxX = all.map(\.x).max() ?? 1
        let minY = all.map(\.y).min() ?? 0, maxY = all.map(\.y).max() ?? 1
        let pad: CGFloat = 16
        let scale = min((size.width - pad * 2) / max(maxX - minX, 1), (size.height - pad * 2) / max(maxY - minY, 1))
        let offsetX = (size.width - (maxX - minX) * scale) / 2
        let offsetY = (size.height - (maxY - minY) * scale) / 2

        func map(_ p: CGPoint) -> CGPoint {
            CGPoint(x: (p.x - minX) * scale + offsetX, y: (p.y - minY) * scale + offsetY)
        }
        func polygon(_ points: [CGPoint]) -> Path {
            var path = Path()
            path.addLines(points.map(map))
            path.closeSubpath()
            return path
        }

        for room in rooms {
            context.fill(polygon(corners(room, shift: depth)), with: .color(Theme.floorSide))
        }
        for room in rooms {
            let shape = polygon(corners(room))
            context.fill(shape, with: .color(room.worstState().floorColor))
            context.stroke(shape, with: .color(Theme.wall), style: StrokeStyle(lineWidth: 2, lineJoin: .round))
        }
        for room in rooms {
            let state = room.worstState()
            let center = map(iso(room.planX + room.planW / 2, room.planY + room.planH / 2))
            let label = Text("\(Image(systemName: state.symbol)) \(room.name)")
                .font(.caption.weight(.semibold))
                .foregroundStyle(state == .ok ? Theme.text : state.textColor)
            let resolved = context.resolve(label)
            let textSize = resolved.measure(in: size)
            let box = CGRect(x: center.x - textSize.width / 2 - 6, y: center.y - textSize.height / 2 - 3,
                             width: textSize.width + 12, height: textSize.height + 6)
            context.fill(Path(roundedRect: box, cornerRadius: box.height / 2), with: .color(Theme.labelGround.opacity(0.9)))
            context.draw(resolved, at: center)
        }
    }
}
