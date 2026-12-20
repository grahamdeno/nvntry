import XCTest

/// Captures the screens the fresh-eyes design audit asks for. Each test launches NVNTRY with a seeded,
/// in-memory scenario (App/NVNTRY/Audit/AuditScenario.swift) and writes a PNG to AUDIT_OUT
/// (passed from CI as TEST_RUNNER_AUDIT_OUT), and attaches it to the test result as well.
final class ScreenshotAuditTests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = true
    }

    // MARK: - Screens

    func test01_setup() {
        let app = launch("setup")
        _ = app.staticTexts["Let's draw your home"].waitForExistence(timeout: 8)
        snap("01_setup_light")
    }

    func test02_houseWalkStandard() {
        let app = launch("walk")
        tap(app.buttons["Start"].firstMatch, "Start on the walk card")
        _ = app.navigationBars["House walk"].waitForExistence(timeout: 6)
        snap("02_house_walk_standard_light")
    }

    func test03_houseWalkSeparately() {
        let app = launch("walk", dark: true)
        tap(app.buttons["Start"].firstMatch, "Start on the walk card")
        _ = app.navigationBars["House walk"].waitForExistence(timeout: 6)
        var tries = 0
        while !app.buttons["Answer each task separately"].exists && tries < 15 {
            tap(app.buttons["Skip"].firstMatch, "Skip")
            settle(0.6)
            tries += 1
        }
        tap(app.buttons["Answer each task separately"], "Answer each task separately")
        settle(0.8)
        snap("03a_house_walk_separately_dark")
        tap(button(app, beginningWith: "Last done"), "Last done menu")
        snap("03_house_walk_separately_dark")
    }

    func test03b_houseWalkComplete() {
        let app = launch("walk", dark: true)
        tap(app.buttons["Start"].firstMatch, "Start on the walk card")
        _ = app.navigationBars["House walk"].waitForExistence(timeout: 6)
        var tries = 0
        while !app.staticTexts["That's the whole house"].exists && tries < 25 {
            let skip = app.buttons["Skip"].firstMatch
            if !skip.waitForExistence(timeout: 2) { break }
            skip.tap()
            settle(0.5)
            tries += 1
        }
        snap("03b_house_walk_complete_dark")
    }

    func test04_homeOverdueWalkOffer() {
        let app = launch("overdue")
        _ = app.staticTexts["Walk your home"].waitForExistence(timeout: 8)
        snap("04_home_overdue_walk_offer_light")
    }

    func test05_homeSoonDark() {
        _ = launch("soon", dark: true)
        snap("05_home_soon_dark")
    }

    func test06_homeCaughtUpUndo() {
        let app = launch("caughtup")
        snap("06a_home_one_overdue_before_done_light", after: 0.3)
        tap(app.buttons["Done"].firstMatch, "Done on the task card")
        _ = app.buttons["Undo"].waitForExistence(timeout: 4)
        snap("06_home_caught_up_undo_light", after: 0.7)
    }

    func test07_homeAX2() {
        _ = launch("rich", ax2: true)
        snap("07_home_ax2_light")
    }

    func test08_allUpkeep() {
        let app = launch("rich")
        let link = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "All upkeep")).firstMatch
        if link.waitForExistence(timeout: 6) {
            link.tap()
        } else {
            tap(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "All upkeep")).firstMatch, "All upkeep link")
        }
        _ = app.navigationBars["All upkeep"].waitForExistence(timeout: 6)
        snap("08_all_upkeep_light")
        app.swipeUp()
        snap("08b_all_upkeep_scrolled_light")
    }

    func test09_thingsSearch() {
        let app = launch("rich")
        openTab(app, "Things")
        snap("09a_things_light")
        var field = app.searchFields.firstMatch
        if !field.waitForExistence(timeout: 3) {
            app.swipeDown()
            field = app.searchFields.firstMatch
        }
        if !field.waitForExistence(timeout: 3), app.buttons["Search"].exists {
            app.buttons["Search"].firstMatch.tap()
            field = app.searchFields.firstMatch
        }
        if tap(field, "Search field") {
            field.typeText("LG")
        }
        snap("09_things_search_light")
    }

    func test10_spaceRoomDark() {
        let app = launch("rich", dark: true)
        tap(button(app, beginningWith: "Utility"), "Utility room")
        _ = app.navigationBars["Utility"].waitForExistence(timeout: 6)
        snap("10_space_room_dark")
    }

    func test11_thingDetailLight() {
        thingDetail(dark: false)
    }

    func test12_thingDetailDark() {
        thingDetail(dark: true)
    }

    func test13a_vehiclesEmpty() {
        let app = launch("novehicles")
        openTab(app, "Vehicles")
        snap("13a_vehicles_empty_light")
    }

    func test13b_vehiclesPopulated() {
        let app = launch("rich")
        openTab(app, "Vehicles")
        snap("13b_vehicles_populated_light")
    }

    func test14_recordsDark() {
        let app = launch("rich", dark: true)
        openTab(app, "Records")
        snap("14a_records_top_dark")
        let export = app.buttons["Prepare CSV export"]
        var swipes = 0
        while !(export.exists && export.isHittable) && swipes < 6 {
            app.swipeUp()
            settle(0.4)
            swipes += 1
        }
        tap(export, "Prepare CSV export")
        _ = button(app, beginningWith: "Share the two CSV").waitForExistence(timeout: 5)
        snap("14_records_dark")
    }

    func test15_addSheetDark() {
        let app = launch("rich", dark: true)
        openAddMenu(app)
        tap(app.buttons["Add a thing or space"].firstMatch, "Add a thing or space")
        _ = app.navigationBars["Add a thing"].waitForExistence(timeout: 6)
        snap("15_add_sheet_dark")
    }

    // MARK: - Helpers

    private func thingDetail(dark: Bool) {
        let suffix = dark ? "dark" : "light"
        let number = dark ? "12" : "11"
        let app = launch("rich", dark: dark)
        openTab(app, "Things")
        tap(button(app, beginningWith: "Refrigerator"), "Refrigerator row")
        _ = app.navigationBars["Refrigerator"].waitForExistence(timeout: 6)
        snap("\(number)_thing_detail_\(suffix)")
        app.swipeUp()
        snap("\(number)b_thing_detail_scrolled_\(suffix)")
        app.swipeUp()
        snap("\(number)c_thing_detail_bottom_\(suffix)")
    }

    private static let outDir: URL = {
        let path = ProcessInfo.processInfo.environment["AUDIT_OUT"] ?? "/tmp/nvntry-audit-screenshots"
        let url = URL(fileURLWithPath: path, isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }()

    private func launch(_ scenario: String, dark: Bool = false, ax2: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AUDIT_SCENARIO", scenario, "-AUDIT_APPEARANCE", dark ? "dark" : "light"]
        if ax2 { app.launchArguments += ["-AUDIT_TYPE", "ax2"] }
        app.launch()
        settle(2.0)
        return app
    }

    private func settle(_ seconds: TimeInterval) {
        let pause = expectation(description: "settle")
        pause.isInverted = true
        wait(for: [pause], timeout: seconds)
    }

    private func snap(_ name: String, after seconds: TimeInterval = 1.2) {
        settle(seconds)
        let shot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: shot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        do {
            try shot.pngRepresentation.write(to: Self.outDir.appendingPathComponent("\(name).png"))
        } catch {
            XCTFail("Could not write \(name).png: \(error)")
        }
    }

    @discardableResult
    private func tap(_ element: XCUIElement, _ what: String, timeout: TimeInterval = 8) -> Bool {
        guard element.waitForExistence(timeout: timeout) else {
            XCTFail("Not found: \(what)")
            return false
        }
        if element.isHittable {
            element.tap()
        } else {
            element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        }
        return true
    }

    private func button(_ app: XCUIApplication, beginningWith prefix: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", prefix)).firstMatch
    }

    private func openTab(_ app: XCUIApplication, _ name: String) {
        let inBar = app.tabBars.buttons[name]
        if inBar.waitForExistence(timeout: 6) {
            inBar.tap()
        } else {
            tap(app.buttons[name].firstMatch, "Tab \(name)")
        }
        settle(1.2)
    }

    private func openAddMenu(_ app: XCUIApplication) {
        let add = app.navigationBars.buttons["Add"]
        if add.waitForExistence(timeout: 5) {
            add.tap()
        } else {
            tap(app.buttons["Add"].firstMatch, "Add menu")
        }
        settle(0.8)
    }
}
