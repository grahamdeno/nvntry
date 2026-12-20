import SwiftUI

/// The house as the home screen: spaces drawn as a 3D floor plan, colored and labeled by status.
/// Each room is its own shape, so fills animate when status changes and VoiceOver reads each room.
/// The room that holds today's task lifts slightly with a warm amber floor.
struct DollhouseView: View {
    let spaces: [Space]
    var highlight: Space? = nil
    var showsLabels = true
    var onSelect: (Space) -> Void = { _ in }
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize

    private var planned: [Space] { spaces.filter { $0.isOnPlan } }

    var body: some View {
        GeometryReader { geo in
            let layout = DollhouseLayout(rooms: planned, size: geo.size)
            let ordered = layout.rooms.sorted { $0.depth < $1.depth }
            let hideAllLabels = !showsLabels || typeSize.isAccessibilitySize
            ZStack(alignment: .topLeading) {
                if let shadow = layout.floorShadow {
                    shadow.fill(Color.black.opacity(0.10))
                        .blur(radius: 10)
                        .offset(y: 8)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
                ForEach(ordered, id: \.space.persistentModelID) { room in
                    let lifted = room.space == highlight
                    roomWalls(room, lifted: lifted)
                    roomTop(room, lifted: lifted)
                }
                if !hideAllLabels {
                    ForEach(visibleLabels(in: layout), id: \.space.persistentModelID) { room in
                        let lifted = room.space == highlight
                        label(for: room, lifted: lifted)
                    }
                } else if showsLabels {
                    ForEach(ordered, id: \.space.persistentModelID) { room in
                        Image(systemName: room.state.symbol)
                            .imageScale(.small)
                            .foregroundStyle(room.state.iconColor)
                            .position(x: room.center.x, y: room.center.y - (room.space == highlight ? 8 : 0))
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

    @ViewBuilder
    private func roomWalls(_ room: DollhouseLayout.Room, lifted: Bool) -> some View {
        let dy: CGFloat = lifted ? -8 : 0
        room.leftWall.fill(Theme.wallLeft)
            .offset(y: dy)
        room.rightWall.fill(Theme.wallRight)
            .offset(y: dy)
        room.leftWall.stroke(Theme.wall.opacity(0.55), lineWidth: 1)
            .offset(y: dy)
        room.rightWall.stroke(Theme.wall.opacity(0.55), lineWidth: 1)
            .offset(y: dy)
    }

    @ViewBuilder
    private func roomTop(_ room: DollhouseLayout.Room, lifted: Bool) -> some View {
        let fill = lifted ? Theme.litFloor : room.state.floorColor
        ZStack {
            room.top.fill(fill)
            room.top.stroke(lifted ? Theme.soon : Theme.wall,
                            style: StrokeStyle(lineWidth: lifted ? 2.5 : 1.5, lineJoin: .round))
        }
        .offset(y: lifted ? -8 : 0)
        .shadow(color: lifted ? Theme.highlight.opacity(0.45) : .clear, radius: lifted ? 8 : 0, y: 2)
        .contentShape(room.top)
        .onTapGesture { onSelect(room.space) }
        .accessibilityElement()
        .accessibilityLabel(room.space.name)
        .accessibilityValue(room.state.word)
        .accessibilityHint("Opens this room")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { onSelect(room.space) }
    }

    private func label(for room: DollhouseLayout.Room, lifted: Bool) -> some View {
        HStack(spacing: 4) {
            Image(systemName: room.state.symbol).imageScale(.small)
                .foregroundStyle(room.state.iconColor)
            Text(room.space.name)
                .foregroundStyle(room.state == .ok ? Theme.text : room.state.textColor)
        }
        .font(.caption.weight(.semibold))
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .background(Theme.labelGround.opacity(0.92), in: Capsule())
        .fixedSize()
        .position(x: room.center.x, y: room.center.y - (lifted ? 8 : 0))
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// Keep labels that fit inside the room and do not collide with a neighbor already kept.
    private func visibleLabels(in layout: DollhouseLayout) -> [DollhouseLayout.Room] {
        var kept: [DollhouseLayout.Room] = []
        let candidates = layout.rooms.sorted { $0.labelWidth > $1.labelWidth }
        for room in candidates {
            guard room.labelWidth >= 58 else { continue }
            let rect = labelRect(for: room)
            if kept.contains(where: { labelRect(for: $0).insetBy(dx: -4, dy: -4).intersects(rect) }) {
                continue
            }
            kept.append(room)
        }
        return kept
    }

    private func labelRect(for room: DollhouseLayout.Room) -> CGRect {
        let width = min(max(room.space.name.count * 7 + 28, 52), Int(room.labelWidth))
        let lifted: CGFloat = room.space == highlight ? 8 : 0
        return CGRect(x: room.center.x - CGFloat(width) / 2,
                      y: room.center.y - 11 - lifted,
                      width: CGFloat(width),
                      height: 22)
    }
}

/// Where each room lands in the view, worked out once and used for drawing, tapping and labels.
struct DollhouseLayout {
    struct Room {
        let space: Space
        let state: DueState
        let top: Path
        let leftWall: Path
        let rightWall: Path
        let center: CGPoint
        let labelWidth: CGFloat
        let depth: Double
    }

    let rooms: [Room]
    let size: CGSize
    let floorShadow: Path?

    /// Changes whenever any room's status changes, so the fills animate.
    var stateKey: String { rooms.map { "\($0.state.rawValue)" }.joined() }

    init(rooms spaces: [Space], size: CGSize) {
        self.size = size
        guard !spaces.isEmpty else {
            rooms = []
            floorShadow = nil
            return
        }
        func iso(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: (x - y) * 0.866, y: (x + y) * 0.5) }
        func corners(_ s: Space) -> [CGPoint] {
            let x = s.planX, y = s.planY
            return [iso(x, y), iso(x + s.planW, y), iso(x + s.planW, y + s.planH), iso(x, y + s.planH)]
        }
        let wallDrop: CGFloat = 10
        let raw = spaces.flatMap { space -> [CGPoint] in
            let top = corners(space)
            return top + top.map { CGPoint(x: $0.x, y: $0.y + Double(wallDrop) / 20) }
        }
        let minX = raw.map(\.x).min() ?? 0, maxX = raw.map(\.x).max() ?? 1
        let minY = raw.map(\.y).min() ?? 0, maxY = raw.map(\.y).max() ?? 1
        let pad: CGFloat = 20
        let scale = min((size.width - pad * 2) / max(maxX - minX, 0.01),
                        (size.height - pad * 2 - wallDrop) / max(maxY - minY, 0.01))
        let offsetX = (size.width - (maxX - minX) * scale) / 2
        let offsetY = (size.height - (maxY - minY) * scale - wallDrop) / 2
        func map(_ p: CGPoint) -> CGPoint {
            CGPoint(x: (p.x - minX) * scale + offsetX, y: (p.y - minY) * scale + offsetY)
        }
        func polygon(_ points: [CGPoint]) -> Path {
            var path = Path()
            path.addLines(points)
            path.closeSubpath()
            return path
        }
        func drop(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x, y: p.y + wallDrop) }

        rooms = spaces.map { space in
            let top = corners(space).map(map)
            // 0 back, 1 right, 2 front, 3 left
            let left = [top[3], top[2], drop(top[2]), drop(top[3])]
            let right = [top[1], top[2], drop(top[2]), drop(top[1])]
            let xs = top.map(\.x)
            let width = (xs.max() ?? 0) - (xs.min() ?? 0)
            let center = map(iso(space.planX + space.planW / 2, space.planY + space.planH / 2))
            return Room(space: space,
                        state: space.worstState(),
                        top: polygon(top),
                        leftWall: polygon(left),
                        rightWall: polygon(right),
                        center: center,
                        labelWidth: width,
                        depth: space.planX + space.planY)
        }

        let mappedTops = spaces.flatMap { corners($0).map(map) }
        if let minSX = mappedTops.map(\.x).min(), let maxSX = mappedTops.map(\.x).max(),
           let maxSY = mappedTops.map(\.y).max() {
            var shadow = Path()
            shadow.addEllipse(in: CGRect(x: minSX, y: maxSY - 6, width: maxSX - minSX, height: 18))
            floorShadow = shadow
        } else {
            floorShadow = nil
        }
    }
}
