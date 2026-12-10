import Foundation

/// A wall seen from above: its center, its direction along the floor, and its width (meters).
struct WallSegment: Equatable {
    var centerX: Double
    var centerZ: Double
    var dirX: Double
    var dirZ: Double
    var width: Double
}

/// A room's footprint on the house drawing, in plan units (meters from a room scan).
struct PlanRect: Equatable {
    var x: Double
    var y: Double
    var w: Double
    var h: Double
}

/// Pure geometry for turning scanned walls into footprints. No RoomPlan here, so it is testable.
/// Rooms scanned in one session share one coordinate space, so their footprints line up.
enum ScanGeometry {
    /// The angle of the longest wall, so the drawing lines up with the house, not the compass.
    static func dominantAngle(_ walls: [WallSegment]) -> Double {
        guard let longest = walls.max(by: { $0.width < $1.width }) else { return 0 }
        return atan2(longest.dirZ, longest.dirX)
    }

    static func endpoints(_ wall: WallSegment) -> [(Double, Double)] {
        let length = (wall.dirX * wall.dirX + wall.dirZ * wall.dirZ).squareRoot()
        guard length > 0 else { return [(wall.centerX, wall.centerZ)] }
        let ux = wall.dirX / length, uz = wall.dirZ / length
        let half = wall.width / 2
        return [(wall.centerX - ux * half, wall.centerZ - uz * half),
                (wall.centerX + ux * half, wall.centerZ + uz * half)]
    }

    /// One footprint per room (nil for a room with no walls), shifted so the plan starts at 0, 0.
    static func footprints(rooms: [[WallSegment]]) -> [PlanRect?] {
        let angle = dominantAngle(rooms.flatMap { $0 })
        let c = cos(-angle), s = sin(-angle)
        let raw: [PlanRect?] = rooms.map { walls in
            let points = walls.flatMap(endpoints).map { (x, z) in (x * c - z * s, x * s + z * c) }
            guard let minX = points.map(\.0).min(), let maxX = points.map(\.0).max(),
                  let minY = points.map(\.1).min(), let maxY = points.map(\.1).max(),
                  maxX - minX > 0.3, maxY - minY > 0.3 else { return nil }
            return PlanRect(x: minX, y: minY, w: maxX - minX, h: maxY - minY)
        }
        let originX = raw.compactMap { $0?.x }.min() ?? 0
        let originY = raw.compactMap { $0?.y }.min() ?? 0
        return raw.map { rect in
            rect.map { PlanRect(x: $0.x - originX, y: $0.y - originY, w: $0.w, h: $0.h) }
        }
    }
}
