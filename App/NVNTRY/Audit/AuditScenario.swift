import SwiftData
import SwiftUI

/// Design-audit screenshot harness. Debug builds only: launched with -AUDIT_SCENARIO <name>, the app
/// opens on an in-memory store seeded for that screen, with no iCloud wait. Optional
/// -AUDIT_APPEARANCE light|dark and -AUDIT_TYPE ax2 fix the look. Release builds never see this.
///
/// Scenarios: setup (empty, first launch), walk (fresh home, walk offered), overdue (rich data,
/// walk offered), rich (rich data, overdue first), soon (nothing overdue, soon first),
/// caughtup (one overdue task to tap Done on), novehicles (rich data without vehicles).
enum AuditScenario {
    #if DEBUG
    static let current: String? = value(after: "-AUDIT_SCENARIO")
    static let appearance: String? = value(after: "-AUDIT_APPEARANCE")
    static let typeSize: String? = value(after: "-AUDIT_TYPE")

    private static func value(after flag: String) -> String? {
        let args = ProcessInfo.processInfo.arguments
        guard let index = args.firstIndex(of: flag), index + 1 < args.count else { return nil }
        return args[index + 1]
    }
    #else
    static let current: String? = nil
    #endif

    static var isActive: Bool { current != nil }
}

#if DEBUG
extension View {
    @ViewBuilder
    func auditEnvironment() -> some View {
        if AuditScenario.isActive {
            modifier(AuditEnvironment())
        } else {
            self
        }
    }
}

struct AuditEnvironment: ViewModifier {
    private var scheme: ColorScheme? {
        if AuditScenario.appearance == "dark" { return .dark }
        if AuditScenario.appearance == "light" { return .light }
        return nil
    }

    func body(content: Content) -> some View {
        Group {
            if AuditScenario.typeSize == "ax2" {
                content.dynamicTypeSize(.accessibility2)
            } else {
                content
            }
        }
        .preferredColorScheme(scheme)
        .onAppear { applyWindowStyle() }
    }

    /// Sheets and full-screen covers follow the window, so set it there too.
    private func applyWindowStyle() {
        let style: UIUserInterfaceStyle = scheme == .dark ? .dark : (scheme == .light ? .light : .unspecified)
        for scene in UIApplication.shared.connectedScenes {
            guard let windowScene = scene as? UIWindowScene else { continue }
            for window in windowScene.windows { window.overrideUserInterfaceStyle = style }
        }
    }
}

@MainActor
enum AuditSeed {
    static func prepare(_ scenario: String, in context: ModelContext) {
        let defaults = UserDefaults.standard
        defaults.set(true, forKey: "retiredRoomVehicles")
        defaults.set("", forKey: CurrentHome.key)
        let offersWalk = scenario == "walk" || scenario == "overdue"
        defaults.set(offersWalk, forKey: "needsHouseWalk")
        defaults.set(!offersWalk, forKey: "houseWalkOffered")
        switch scenario {
        case "setup":
            break
        case "walk":
            Actions.makeHome(name: "Maple House", isHouse: true,
                             picked: Defaults.catalog.filter { $0.onByDefault }, in: context)
        default:
            seedRich(scenario, in: context)
        }
        try? context.save()
    }

    private static func seedRich(_ scenario: String, in context: ModelContext) {
        let now = Date()
        let calendar = Calendar.current
        func shift(months: Int = 0, days: Int = 0) -> Date {
            let moved = calendar.date(byAdding: .month, value: months, to: now) ?? now
            return calendar.date(byAdding: .day, value: days, to: moved) ?? moved
        }

        let extras: Set<String> = ["Washer", "Range and oven", "Toilet", "Tub or shower"]
        let picked = Defaults.catalog.filter { $0.onByDefault || extras.contains($0.name) }
        let home = Actions.makeHome(name: "Maple House", isHouse: true, picked: picked, in: context)
        let things = home.sortedSpaces.flatMap { $0.activeItems }
        func thing(_ name: String) -> Item? { things.first { $0.name == name } }
        let allUpkeeps = things.flatMap { $0.allUpkeeps }

        // Everything starts comfortably later (15 or more days out), at varied points in its interval.
        for (index, upkeep) in allUpkeeps.enumerated() {
            let daysAgo = upkeep.intervalMonths * 30 * (1 + index % 4) / 10
            upkeep.lastDone = shift(days: -daysAgo)
        }
        func due(_ title: String, inDays days: Int) {
            guard let upkeep = allUpkeeps.first(where: { $0.title == title }) else { return }
            upkeep.lastDone = shift(months: -upkeep.intervalMonths, days: days)
        }
        switch scenario {
        case "soon":
            due("Test smoke and CO alarms", inDays: 3)
            due("Clean the dishwasher filter", inDays: 6)
            due("Clean the gutters", inDays: 11)
        case "caughtup":
            due("Replace the HVAC filter", inDays: -4)
        default:
            due("Replace the HVAC filter", inDays: -12)
            due("Clean the dryer vent duct", inDays: -5)
            due("Test smoke and CO alarms", inDays: 0)
            due("Clean the dishwasher filter", inDays: 5)
            due("Clean the gutters", inDays: 10)
            due("Replace the fridge water filter", inDays: 12)
        }

        func describe(_ name: String, make: String, model: String, serial: String = "", boughtMonthsAgo: Int,
                      price: Double, warrantyEnd: Date? = nil, notes: String = "") {
            guard let item = thing(name) else { return }
            item.make = make
            item.modelNumber = model
            item.serial = serial
            item.purchaseDate = shift(months: -boughtMonthsAgo)
            item.purchasePrice = price
            item.warrantyEnd = warrantyEnd
            item.notes = notes
        }
        describe("Refrigerator", make: "LG", model: "LRMVS3006S", serial: "107KRWT2K891", boughtMonthsAgo: 78,
                 price: 2_899, warrantyEnd: shift(days: 45), notes: "Water filter LT1000P. Compressor covered for 10 years.")
        describe("HVAC system", make: "Carrier", model: "24ACC636A003", serial: "3417E21877", boughtMonthsAgo: 133,
                 price: 6_400, warrantyEnd: shift(months: -13), notes: "Filter 16x25x1, MERV 8.")
        describe("Water heater", make: "Rheem", model: "XG50T06EC36U1", serial: "Q121704512", boughtMonthsAgo: 102,
                 price: 1_249, warrantyEnd: shift(months: -30))
        describe("Dishwasher", make: "Bosch", model: "SHPM88Z75N", serial: "FD9907", boughtMonthsAgo: 38, price: 1_149,
                 warrantyEnd: shift(months: -26))
        describe("Washer", make: "LG", model: "WM4000HBA", serial: "611KWRX4P103", boughtMonthsAgo: 1, price: 891.08,
                 warrantyEnd: shift(months: 11))
        describe("Dryer", make: "LG", model: "DLEX4000B", serial: "611KWDB2Q477", boughtMonthsAgo: 1, price: 891.08,
                 warrantyEnd: shift(months: 11))
        describe("Garage door opener", make: "Chamberlain", model: "B6765T", boughtMonthsAgo: 50, price: 398)
        describe("Fire extinguisher", make: "Kidde", model: "FA110", boughtMonthsAgo: 26, price: 24.97)
        describe("Smoke and CO alarms", make: "First Alert", model: "SC5", boughtMonthsAgo: 40, price: 189)
        describe("Range and oven", make: "GE", model: "JGB735SPSS", boughtMonthsAgo: 70, price: 1_099)

        if let fridge = thing("Refrigerator") {
            let ice = Item(name: "Ice maker")
            context.insert(ice)
            ice.parent = fridge
            ice.make = "LG"
            ice.modelNumber = "AEQ73110210"
        }

        func log(_ item: Item?, _ title: String, monthsAgo: Int, days: Int = 0, cost: Double, note: String = "") {
            guard let item else { return }
            let entry = WorkLog(title: title, date: shift(months: -monthsAgo, days: -days), cost: cost, note: note)
            context.insert(entry)
            entry.item = item
        }
        log(thing("Refrigerator"), "Replace the fridge water filter", monthsAgo: 6, days: 12, cost: 54.99, note: "LT1000P")
        log(thing("Refrigerator"), "Ice maker repair", monthsAgo: 14, cost: 189, note: "Replaced the fill valve.")
        log(thing("Refrigerator"), "Clean the condenser coils", monthsAgo: 9, cost: 0)
        log(thing("HVAC system"), "HVAC tune-up", monthsAgo: 4, cost: 189, note: "Coolant topped up.")
        log(thing("HVAC system"), "Replace the HVAC filter", monthsAgo: 3, days: 12, cost: 38.97)
        log(thing("Gutters"), "Clean the gutters", monthsAgo: 5, cost: 175)
        log(thing("Water heater"), "Flush the water heater", monthsAgo: 8, cost: 0)
        log(thing("Dryer"), "Clean the dryer vent duct", monthsAgo: 12, days: 5, cost: 129)

        guard scenario != "novehicles" else { return }
        let truck = Actions.addVehicle(name: "F-150", make: "Ford", model: "F-150 XLT", odometer: 68_420,
                                       withUpkeep: true, to: home, in: context)
        truck.odometerFirst = 60_020
        truck.odometerFirstDate = shift(days: -150)
        if scenario != "caughtup", let oil = (truck.upkeeps ?? []).first(where: { $0.title == "Oil change" }) {
            oil.lastDone = shift(months: -5)
            oil.lastDoneMiles = 63_900
        }
        log(truck, "Oil change", monthsAgo: 5, cost: 79.99, note: "Synthetic 5W-30")
        let suv = Actions.addVehicle(name: "RAV4", make: "Toyota", model: "RAV4 Hybrid", odometer: 24_180,
                                     withUpkeep: true, to: home, in: context)
        suv.odometerFirst = 21_900
        suv.odometerFirstDate = shift(days: -120)
        log(suv, "New tires", monthsAgo: 2, cost: 1_104, note: "Michelin CrossClimate 2")
    }
}
#else
extension View {
    func auditEnvironment() -> some View { self }
}
#endif
