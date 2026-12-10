import SwiftUI

/// The house as the home screen: spaces drawn as a 3D floor plan, colored and labeled by status.
/// Tap a room to open it. VoiceOver gets one "Open" action per room.
struct DollhouseView: View {
    let spaces: [Space]
    var onSelect: (Space) -> Void = { _ in }

    private var planned: [Space] { spaces.filter { $0.isOnPlan } }

    var body: some View {
        GeometryReader { geo in
            let layout = DollhouseLayout(rooms: planned, size: geo.size)
            Canvas { context, _ in
                layout.draw(in: context)
            }
            .contentShape(Rectangle())
            .onTapGesture { point in
                if let room = layout.room(at: point) { onSelect(room) }
            }
        }
        .frame(height: 280)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilitySummary)
        .accessibilityHint("Tap a room to open it.")
        .accessibilityActions {
            ForEach(planned) { room in
                Button("Open \(room.name)") { onSelect(room) }
            }
        }
    }

    private var accessibilitySummary: String {
        let parts = planned.map { "\($0.name), \($0.worstState().word)" }
        return "Drawing of your home. " + parts.joined(separator: ". ")
    }
}

/// Where each room lands in the view, worked out once and used for both drawing and tapping.
struct DollhouseLayout {
    struct Room {
        let space: Space
        let state: DueState
        let top: Path
        let side: Path
        let center: CGPoint
    }

    let rooms: [Room]
    let size: CGSize

    init(rooms spaces: [Space], size: CGSize) {
        self.size = size
        guard !spaces.isEmpty else { rooms = []; return }
        func iso(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: (x - y) * 0.866, y: (x + y) * 0.5) }
        func corners(_ s: Space, shift: Double) -> [CGPoint] {
            let x = s.planX + shift, y = s.planY + shift
            return [iso(x, y), iso(x + s.planW, y), iso(x + s.planW, y + s.planH), iso(x, y + s.planH)]
        }
        let span = spaces.map { max($0.planX + $0.planW, $0.planY + $0.planH) }.max() ?? 1
        let depth = max(span * 0.04, 0.2)
        let all = spaces.flatMap { corners($0, shift: 0) + corners($0, shift: depth) }
        let minX = all.map(\.x).min() ?? 0, maxX = all.map(\.x).max() ?? 1
        let minY = all.map(\.y).min() ?? 0, maxY = all.map(\.y).max() ?? 1
        let pad: CGFloat = 16
        let scale = min((size.width - pad * 2) / max(maxX - minX, 0.01), (size.height - pad * 2) / max(maxY - minY, 0.01))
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
        rooms = spaces.map { space in
            Room(space: space,
                 state: space.worstState(),
                 top: polygon(corners(space, shift: 0)),
                 side: polygon(corners(space, shift: depth)),
                 center: map(iso(space.planX + space.planW / 2, space.planY + space.planH / 2)))
        }
    }

    func room(at point: CGPoint) -> Space? {
        rooms.last { $0.top.contains(point) }?.space
    }

    func draw(in context: GraphicsContext) {
        for room in rooms {
            context.fill(room.side, with: .color(Theme.floorSide))
        }
        for room in rooms {
            context.fill(room.top, with: .color(room.state.floorColor))
            context.stroke(room.top, with: .color(Theme.wall), style: StrokeStyle(lineWidth: 2, lineJoin: .round))
        }
        for room in rooms {
            let label = Text("\(Image(systemName: room.state.symbol)) \(room.space.name)")
                .font(.caption.weight(.semibold))
                .foregroundStyle(room.state == .ok ? Theme.text : room.state.textColor)
            let resolved = context.resolve(label)
            let textSize = resolved.measure(in: size)
            let box = CGRect(x: room.center.x - textSize.width / 2 - 6, y: room.center.y - textSize.height / 2 - 3,
                             width: textSize.width + 12, height: textSize.height + 6)
            context.fill(Path(roundedRect: box, cornerRadius: box.height / 2), with: .color(Theme.labelGround.opacity(0.9)))
            context.draw(resolved, at: room.center)
        }
    }
}
