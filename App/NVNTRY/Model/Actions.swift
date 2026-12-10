import Foundation
import SwiftData

/// Changes to stored data, kept in one place so every change also reschedules reminders.
@MainActor
enum Actions {
    static func markDone(_ upkeep: Upkeep, cost: Double = 0, note: String = "", date: Date = Date(), in context: ModelContext) {
        let log = WorkLog(title: upkeep.title, date: date, cost: cost, note: note)
        context.insert(log)
        log.item = upkeep.item
        upkeep.lastDone = date
        upkeep.postponedUntil = nil
        save(context)
    }

    static func postpone(_ upkeep: Upkeep, days: Int, in context: ModelContext) {
        let base = max(Date(), upkeep.nextDue)
        upkeep.postponedUntil = Calendar.current.date(byAdding: .day, value: days, to: base)
        save(context)
    }

    static func logWork(on item: Item, title: String, date: Date, cost: Double, note: String, in context: ModelContext) {
        let log = WorkLog(title: title, date: date, cost: cost, note: note)
        context.insert(log)
        log.item = item
        save(context)
    }

    static func addUpkeep(to item: Item, title: String, months: Int, lastDone: Date, detail: String = "", in context: ModelContext) {
        let upkeep = Upkeep(title: title, intervalMonths: months, detail: detail, lastDone: lastDone)
        context.insert(upkeep)
        upkeep.item = item
        save(context)
    }

    /// Adds a thing to a space, with the category's default lifespan and upkeeps.
    @discardableResult
    static func addThing(name: String, category: String, to space: Space?, parent: Item? = nil,
                         purchaseDate: Date? = nil, price: Double = 0, in context: ModelContext) -> Item {
        let item = Item(name: name, category: category)
        context.insert(item)
        item.space = parent == nil ? space : nil
        item.parent = parent
        item.purchaseDate = purchaseDate
        item.purchasePrice = price
        if let defaults = Defaults.category(named: category) {
            item.expectedLifeYears = defaults.lifeYears
            for starter in defaults.upkeeps {
                let upkeep = Upkeep(title: starter.title, intervalMonths: starter.months, detail: starter.detail)
                context.insert(upkeep)
                upkeep.item = item
            }
        }
        save(context)
        return item
    }

    static func addSpace(named name: String, to place: Place, in context: ModelContext) {
        let existing = place.sortedSpaces
        let bottom = existing.filter { $0.isOnPlan }.map { $0.planY + $0.planH }.max() ?? 0
        let space = Space(name: name, sortIndex: (existing.map { $0.sortIndex }.max() ?? 0) + 1,
                          planX: 0, planY: bottom, planW: 4, planH: 3)
        context.insert(space)
        space.place = place
        save(context)
    }

    static func setArchived(_ item: Item, _ archived: Bool, in context: ModelContext) {
        item.archivedAt = archived ? Date() : nil
        save(context)
    }

    /// First run: a home with starter spaces and the picked things. "Don't know" last-done
    /// dates start the clock today.
    static func makeHome(name: String, isHouse: Bool, picked: [Defaults.Category], in context: ModelContext) {
        let place = Place(name: name.isEmpty ? "Home" : name, kind: .home)
        context.insert(place)
        var byName: [String: Space] = [:]
        for (index, starter) in Defaults.spaces.enumerated() where isHouse || !starter.houseOnly {
            let space = Space(name: starter.name, sortIndex: index, planX: starter.x, planY: starter.y,
                              planW: starter.w, planH: starter.h)
            context.insert(space)
            space.place = place
            byName[starter.name] = space
        }
        for category in picked where isHouse || !category.houseOnly {
            addThing(name: category.name, category: category.name, to: byName[category.space], in: context)
        }
        save(context)
    }

    static func save(_ context: ModelContext) {
        try? context.save()
        Notifications.reschedule(context: context)
    }
}
