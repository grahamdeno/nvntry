import XCTest
@testable import NVNTRY

final class ScanGeometryTests: XCTestCase {
    /// A 4 by 3 meter room: four walls around a center at (cx, cz), axis-aligned.
    private func box(cx: Double, cz: Double, w: Double, h: Double) -> [WallSegment] {
        [
            WallSegment(centerX: cx, centerZ: cz - h / 2, dirX: 1, dirZ: 0, width: w),
            WallSegment(centerX: cx, centerZ: cz + h / 2, dirX: 1, dirZ: 0, width: w),
            WallSegment(centerX: cx - w / 2, centerZ: cz, dirX: 0, dirZ: 1, width: h),
            WallSegment(centerX: cx + w / 2, centerZ: cz, dirX: 0, dirZ: 1, width: h),
        ]
    }

    func testSingleRoomStartsAtOrigin() {
        let rects = ScanGeometry.footprints(rooms: [box(cx: 10, cz: -5, w: 4, h: 3)])
        let rect = try! XCTUnwrap(rects.first ?? nil)
        XCTAssertEqual(rect.x, 0, accuracy: 0.001)
        XCTAssertEqual(rect.y, 0, accuracy: 0.001)
        XCTAssertEqual(rect.w, 4, accuracy: 0.001)
        XCTAssertEqual(rect.h, 3, accuracy: 0.001)
    }

    func testTwoRoomsKeepTheirPlaceRelativeToEachOther() {
        let rects = ScanGeometry.footprints(rooms: [box(cx: 0, cz: 0, w: 4, h: 3), box(cx: 4, cz: 0, w: 4, h: 3)])
        let a = try! XCTUnwrap(rects[0]), b = try! XCTUnwrap(rects[1])
        XCTAssertEqual(b.x - a.x, 4, accuracy: 0.001)
        XCTAssertEqual(b.y, a.y, accuracy: 0.001)
    }

    func testRotatedHouseIsStraightened() {
        // The same room turned 30 degrees still comes out 4 by 3.
        let angle = Double.pi / 6
        let walls = box(cx: 0, cz: 0, w: 4, h: 3).map { wall -> WallSegment in
            let c = cos(angle), s = sin(angle)
            return WallSegment(centerX: wall.centerX * c - wall.centerZ * s, centerZ: wall.centerX * s + wall.centerZ * c,
                               dirX: wall.dirX * c - wall.dirZ * s, dirZ: wall.dirX * s + wall.dirZ * c, width: wall.width)
        }
        let rect = try! XCTUnwrap(ScanGeometry.footprints(rooms: [walls]).first ?? nil)
        XCTAssertEqual(rect.w, 4, accuracy: 0.01)
        XCTAssertEqual(rect.h, 3, accuracy: 0.01)
    }

    func testRoomWithoutWallsHasNoFootprint() {
        let rects = ScanGeometry.footprints(rooms: [[], box(cx: 0, cz: 0, w: 4, h: 3)])
        XCTAssertNil(rects[0])
        XCTAssertNotNil(rects[1])
    }
}
