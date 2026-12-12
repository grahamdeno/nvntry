import SwiftUI

/// The house as the home screen: spaces drawn as a 3D floor plan, colored and labeled by status.
/// Each room is its own shape, so fills animate when status changes and VoiceOver reads each room.
/// The room that holds today's task lifts slightly with a gold edge, tying it to the task card.
struct DollhouseView: View {
    let spaces: [Space]
    var highlight: Space? = nil
    var showsLabels = true
    var onSelect: (Space) -> Void = { _ in }
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var planned: [Space] { spaces.filter { $0.isOnPlan } }

    var body: some View {
        GeometryReader { geo in
            let layout = DollhouseLayout(rooms: planned, size: geo.size)
            ZStack(alignment: .topLeading) {
                ForEach(layout.rooms, id: \.space.persistentModelID) { room in
                    room.side.fill(Theme.floorSide)
                }
                ForEach(layout.rooms, id: \.space.persistentModelID) { room in
                    let lifted = room.space == highlight
                    ZStack {
                        room.top.fill(room.state.floorColor)
                        room.top.stroke(lifted ? Theme.accent : Theme.wall,
                                        style: StrokeStyle(lineWidth: lifted ? 3 : 2, lineJoin: .round))
                    }
                    .offset(y: lifted ? -6 : 0)
                    .contentShape(room.top)
                    .onTapGesture { onSelect(room.space) }
                    .accessibilityElement()
                    .accessibilityLabel(room.space.name)
                    .accessibilityValue(room.state.word)
                    .accessibilityHint("Opens this room")
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { onSelect(room.space) }
                }
                if showsLabels {
                    ForEach(layout.rooms, id: \.space.persistentModelID) { room in
                        let lifted = room.space == highlight
                        HStack(spacing: 4) {
                            Image(systemName: room.state.symbol).imageScale(.small)
                            Text(room.space.name)
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(room.state == .ok ? Theme.text : room.state.textColor)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Theme.labelGround.opacity(0.92), in: Capsule())
                        .fixedSize()
                        .position(x: room.center.x, y: room.center.y - (lifted ? 6 : 0))
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                    }
                }
            }
            .animation(reduceMotion ? nil : .spring(duration: 0.6, bounce: 0.2), value: highlight?.persistentModelID)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.6), value: layout.stateKey)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Drawing of your home")
    }
}

/// Where each room lands in the view, worked out once and used for drawing, tapping and labels.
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

    /// Changes whenever any room's status changes, so the fills animate.
    var stateKey: String { rooms.map { "\($0.state.rawValue)" }.joined() }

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
}
