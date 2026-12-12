import Foundation

/// Bundled category defaults: typical lifespans and upkeep intervals.
/// Compiled into the app (roadmap: steps that can't be undone). Every value is a common
/// rule of thumb, not a promise, so the app always says "check your manual".
enum Defaults {
    static let source = "Typical intervals and lifespans from common home-maintenance guidance (InterNACHI life-expectancy chart and manufacturer manuals). Check your manual."

    struct StarterUpkeep {
        let title: String
        let months: Int
        let detail: String
        var miles: Double = 0
    }

    struct Category: Identifiable {
        var id: String { name }
        let name: String
        let space: String
        let lifeYears: Double
        let upkeeps: [StarterUpkeep]
        let houseOnly: Bool
        let onByDefault: Bool
    }

    struct StarterSpace {
        let name: String
        let x: Double
        let y: Double
        let w: Double
        let h: Double
        let houseOnly: Bool
    }

    // Plan units: a simple layout the house drawing can show before any room scan.
    static let spaces: [StarterSpace] = [
        StarterSpace(name: "Kitchen", x: 0, y: 0, w: 7, h: 4.5, houseOnly: false),
        StarterSpace(name: "Living", x: 7, y: 0, w: 5, h: 7.5, houseOnly: false),
        StarterSpace(name: "Utility", x: 0, y: 4.5, w: 3, h: 3, houseOnly: false),
        StarterSpace(name: "Bath", x: 3, y: 4.5, w: 4, h: 3, houseOnly: false),
        StarterSpace(name: "Bedroom", x: 7, y: 7.5, w: 5, h: 4, houseOnly: false),
        StarterSpace(name: "Garage", x: 0, y: 7.5, w: 7, h: 4, houseOnly: true),
        StarterSpace(name: "Outside", x: 0, y: 0, w: 0, h: 0, houseOnly: true),
    ]

    static let catalog: [Category] = [
        Category(name: "HVAC system", space: "Utility", lifeYears: 15, upkeeps: [
            StarterUpkeep(title: "Replace the HVAC filter", months: 3, detail: "Note the filter size so you buy the right one."),
            StarterUpkeep(title: "HVAC tune-up", months: 12, detail: "A yearly check by a technician."),
        ], houseOnly: false, onByDefault: true),
        Category(name: "Water heater", space: "Utility", lifeYears: 10, upkeeps: [
            StarterUpkeep(title: "Flush the water heater", months: 12, detail: "Drains sediment from the tank."),
            StarterUpkeep(title: "Test the relief valve", months: 12, detail: "Lift the lever briefly; water should flow and stop."),
        ], houseOnly: false, onByDefault: true),
        Category(name: "Refrigerator", space: "Kitchen", lifeYears: 13, upkeeps: [
            StarterUpkeep(title: "Replace the fridge water filter", months: 6, detail: ""),
            StarterUpkeep(title: "Clean the condenser coils", months: 12, detail: ""),
        ], houseOnly: false, onByDefault: true),
        Category(name: "Dishwasher", space: "Kitchen", lifeYears: 10, upkeeps: [
            StarterUpkeep(title: "Clean the dishwasher filter", months: 3, detail: ""),
        ], houseOnly: false, onByDefault: true),
        Category(name: "Range hood", space: "Kitchen", lifeYears: 15, upkeeps: [
            StarterUpkeep(title: "Clean the range hood filter", months: 3, detail: ""),
        ], houseOnly: false, onByDefault: false),
        Category(name: "Fire extinguisher", space: "Kitchen", lifeYears: 12, upkeeps: [
            StarterUpkeep(title: "Check the extinguisher gauge", months: 12, detail: "The needle should be in the green."),
        ], houseOnly: false, onByDefault: true),
        Category(name: "Washer", space: "Utility", lifeYears: 11, upkeeps: [
            StarterUpkeep(title: "Run a washer cleaning cycle", months: 1, detail: ""),
        ], houseOnly: false, onByDefault: false),
        Category(name: "Dryer", space: "Utility", lifeYears: 13, upkeeps: [
            StarterUpkeep(title: "Clean the dryer vent duct", months: 12, detail: "Lint build-up is a fire risk."),
        ], houseOnly: false, onByDefault: true),
        Category(name: "Smoke and CO alarms", space: "Living", lifeYears: 10, upkeeps: [
            StarterUpkeep(title: "Test smoke and CO alarms", months: 1, detail: "Press each test button."),
            StarterUpkeep(title: "Replace alarm batteries", months: 12, detail: ""),
        ], houseOnly: false, onByDefault: true),
        Category(name: "Garage door opener", space: "Garage", lifeYears: 12, upkeeps: [
            StarterUpkeep(title: "Lubricate and test the garage door", months: 12, detail: "Check that it reverses when blocked."),
        ], houseOnly: true, onByDefault: true),
        Category(name: "Range and oven", space: "Kitchen", lifeYears: 15, upkeeps: [
            StarterUpkeep(title: "Clean the oven", months: 6, detail: ""),
        ], houseOnly: false, onByDefault: false),
        Category(name: "Sink", space: "Kitchen", lifeYears: 0, upkeeps: [
            StarterUpkeep(title: "Check under the sink for leaks", months: 6, detail: ""),
        ], houseOnly: false, onByDefault: false),
        Category(name: "Toilet", space: "Bath", lifeYears: 0, upkeeps: [
            StarterUpkeep(title: "Check the toilet for leaks", months: 12, detail: "A running toilet wastes water; check the flapper."),
        ], houseOnly: false, onByDefault: false),
        Category(name: "Tub or shower", space: "Bath", lifeYears: 0, upkeeps: [
            StarterUpkeep(title: "Check the caulk around the tub", months: 12, detail: "Re-caulk where it has cracked or peeled."),
        ], houseOnly: false, onByDefault: false),
        Category(name: "Fireplace", space: "Living", lifeYears: 0, upkeeps: [
            StarterUpkeep(title: "Chimney inspection", months: 12, detail: "Before the first fire of the season."),
        ], houseOnly: false, onByDefault: false),
        Category(name: "Gutters", space: "Outside", lifeYears: 20, upkeeps: [
            StarterUpkeep(title: "Clean the gutters", months: 6, detail: ""),
        ], houseOnly: true, onByDefault: true),
    ]

    /// Typical vehicle upkeep, by time or miles, whichever comes first. Check your owner's manual.
    static let vehicleUpkeeps: [StarterUpkeep] = [
        StarterUpkeep(title: "Oil change", months: 6, detail: "Or as your owner's manual says.", miles: 5_000),
        StarterUpkeep(title: "Rotate the tires", months: 6, detail: "", miles: 6_000),
        StarterUpkeep(title: "Replace the engine air filter", months: 12, detail: "", miles: 15_000),
        StarterUpkeep(title: "Check tire pressure", months: 1, detail: "Including the spare."),
        StarterUpkeep(title: "Replace the wiper blades", months: 12, detail: ""),
        StarterUpkeep(title: "Registration and inspection", months: 12, detail: "Check your state's dates."),
    ]

    static func category(named name: String) -> Category? {
        catalog.first { $0.name == name }
    }
}
