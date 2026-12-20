import Combine
import Foundation
import SwiftData

/// App-wide messages: save failures and the Undo offer after Done.
@MainActor
final class AppStatus: ObservableObject {
    static let shared = AppStatus()
    @Published var errorMessage: String?
    @Published var undo: UndoOffer?
    /// Bumped to play a success or selection haptic from anywhere.
    @Published var successPulse = 0
    @Published var selectionPulse = 0
    /// The work just logged by Done, so the Undo toast can offer "Add cost".
    @Published var lastLog: WorkLog?

    struct UndoOffer: Identifiable {
        let id = UUID()
        let message: String
        let perform: () -> Void
    }

    func offerUndo(_ message: String, _ perform: @escaping () -> Void) {
        let offer = UndoOffer(message: message, perform: perform)
        undo = offer
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(6))
            if self.undo?.id == offer.id { self.undo = nil }
        }
    }
}

/// Changes to stored data, kept in one place so every change also reschedules reminders.
@MainActor
enum Actions {
    static func markDone(_ upkeep: Upkeep, cost: Double = 0, note: String = "", date: Date = Date(), in context: ModelContext) {
        let previousLastDone = upkeep.lastDone
        let previousPostponed = upkeep.postponedUntil
        let previousMiles = upkeep.lastDoneMiles
        let log = WorkLog(title: upkeep.title, date: date, cost: cost, note: note)
        context.insert(log)
        log.item = upkeep.item
        // Logging an older date never moves the schedule backward.
        if date > upkeep.lastDone { upkeep.lastDone = date }
        if let vehicle = upkeep.item?.vehicleRoot, vehicle.odometer > 0 { upkeep.lastDoneMiles = vehicle.odometer }
        upkeep.postponedUntil = nil
        save(context)
        AppStatus.shared.successPulse += 1
        AppStatus.shared.lastLog = log
        AppStatus.shared.offerUndo("\(upkeep.title) done") {
            upkeep.lastDone = previousLastDone
            upkeep.lastDoneMiles = previousMiles
            upkeep.postponedUntil = previousPostponed
            context.delete(log)
            save(context)
        }
    }

    static func postpone(_ upkeep: Upkeep, days: Int, in context: ModelContext) {
        let previous = upkeep.postponedUntil
        let base = max(Date(), upkeep.nextDue)
        upkeep.postponedUntil = Calendar.current.date(byAdding: .day, value: days, to: base)
        save(context)
        AppStatus.shared.selectionPulse += 1
        AppStatus.shared.lastLog = nil
        AppStatus.shared.offerUndo("\(upkeep.title) moved later") {
            upkeep.postponedUntil = previous
            save(context)
        }
    }

    /// House walk answer: sets when it was last done, without logging work.
    static func answer(_ upkeep: Upkeep, _ answer: LastDoneAnswer, in context: ModelContext) {
        upkeep.lastDone = answer.lastDone(intervalMonths: upkeep.intervalMonths)
        upkeep.postponedUntil = nil
        save(context)
        AppStatus.shared.selectionPulse += 1
    }

    static func logWork(on item: Item, title: String, date: Date, cost: Double, note: String, in context: ModelContext) {
        let log = WorkLog(title: title, date: date, cost: cost, note: note)
        context.insert(log)
        log.item = item
        save(context)
    }

    static func deleteLog(_ log: WorkLog, in context: ModelContext) {
        context.delete(log)
        save(context)
    }

    static func addAttachment(to item: Item, kind: AttachmentKind, filename: String, data: Data, in context: ModelContext) {
        let attachment = Attachment(kind: kind, filename: filename, data: data)
        context.insert(attachment)
        attachment.item = item
        save(context)
    }

    static func deleteAttachment(_ attachment: Attachment, in context: ModelContext) {
        context.delete(attachment)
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

    static func renameHome(_ home: Place, to name: String, in context: ModelContext) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        home.name = trimmed
        save(context)
    }

    /// Deletes a home only when another home remains, so the app never lands on an empty store by accident.
    static func deleteHome(_ home: Place, in context: ModelContext) {
        let homes = CurrentHome.homes((try? context.fetch(FetchDescriptor<Place>())) ?? [])
        guard homes.count > 1, homes.contains(where: { $0.persistentModelID == home.persistentModelID }) else { return }
        let deletedID = home.uid
        context.delete(home)
        save(context)
        if UserDefaults.standard.string(forKey: CurrentHome.key) == deletedID {
            let remaining = CurrentHome.homes((try? context.fetch(FetchDescriptor<Place>())) ?? [])
            UserDefaults.standard.set(remaining.first?.uid ?? "", forKey: CurrentHome.key)
        }
    }

    static func addSpace(named name: String, to place: Place, in context: ModelContext) {
        let existing = place.sortedSpaces
        let bottom = existing.filter { $0.isOnPlan }.map { $0.planY + $0.planH }.max() ?? 0
        let width = existing.filter { $0.isOnPlan }.map { $0.planW }.max() ?? 4
        let space = Space(name: name, sortIndex: (existing.map { $0.sortIndex }.max() ?? 0) + 1,
                          planX: 0, planY: bottom, planW: max(width * 0.6, 3), planH: max(width * 0.4, 2.5))
        context.insert(space)
        space.place = place
        save(context)
    }

    static func setArchived(_ item: Item, _ archived: Bool, in context: ModelContext) {
        item.archivedAt = archived ? Date() : nil
        save(context)
    }

    /// First run: a home with starter spaces and the picked things. The house walk then asks when
    /// each was last done.
    @discardableResult
    static func makeHome(name: String, isHouse: Bool, picked: [Defaults.Category], in context: ModelContext) -> Place {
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
        return place
    }

    /// A vehicle belongs to a home, not to a room. Typical upkeep comes by time or miles.
    @discardableResult
    static func addVehicle(name: String, make: String, model: String, odometer: Double, withUpkeep: Bool,
                           to home: Place, in context: ModelContext) -> Item {
        let vehicle = Item(name: name, category: "Vehicle")
        context.insert(vehicle)
        vehicle.kindRaw = "vehicle"
        vehicle.vehicleHome = home
        vehicle.make = make
        vehicle.modelNumber = model
        if odometer > 0 {
            vehicle.odometer = odometer
            vehicle.odometerFirst = odometer
            vehicle.odometerUpdated = Date()
            vehicle.odometerFirstDate = Date()
        }
        if withUpkeep {
            for starter in Defaults.vehicleUpkeeps {
                let upkeep = Upkeep(title: starter.title, intervalMonths: starter.months, detail: starter.detail)
                context.insert(upkeep)
                upkeep.intervalMiles = starter.miles
                upkeep.lastDoneMiles = odometer
                upkeep.item = vehicle
            }
        }
        save(context)
        return vehicle
    }

    static func updateOdometer(_ vehicle: Item, to miles: Double, in context: ModelContext) {
        guard miles > 0 else { return }
        if vehicle.odometerFirstDate == nil || miles < vehicle.odometerFirst {
            vehicle.odometerFirst = miles
            vehicle.odometerFirstDate = Date()
        }
        vehicle.odometer = miles
        vehicle.odometerUpdated = Date()
        save(context)
    }

    /// One-time tidy-ups for data made by earlier test builds: every home gets an id, and the old
    /// "Vehicle" thing in a room moves to Owned before (vehicles now live on their own tab).
    static func upgradeOldData(in context: ModelContext) {
        let places = (try? context.fetch(FetchDescriptor<Place>())) ?? []
        var changed = false
        for place in places where place.uid.isEmpty {
            place.uid = UUID().uuidString
            changed = true
        }
        if !UserDefaults.standard.bool(forKey: "retiredRoomVehicles") {
            let items = (try? context.fetch(FetchDescriptor<Item>())) ?? []
            for item in items where item.category == "Vehicle" && !item.isVehicle && item.archivedAt == nil {
                item.archivedAt = Date()
                changed = true
            }
            UserDefaults.standard.set(true, forKey: "retiredRoomVehicles")
        }
        if changed { save(context) }
    }

    /// Saves a reviewed room scan. Scanned rooms get their real footprint (matched to existing spaces
    /// by name). For a first floor, spaces not scanned leave the drawing but keep their things. For
    /// another floor, the new rooms go beside the existing drawing. Picked appliances are added once.
    static func applyScan(_ rooms: [ScannedRoom], anotherFloor: Bool, to place: Place, in context: ModelContext) {
        let existing = place.sortedSpaces
        func same(_ a: String, _ b: String) -> Bool {
            a.trimmingCharacters(in: .whitespaces).caseInsensitiveCompare(b.trimmingCharacters(in: .whitespaces)) == .orderedSame
        }
        var shiftX = 0.0
        if anotherFloor {
            shiftX = (existing.filter { $0.isOnPlan }.map { $0.planX + $0.planW }.max() ?? 0) + 2
        } else {
            for space in existing where !rooms.contains(where: { same($0.name, space.name) }) {
                space.planW = 0
                space.planH = 0
            }
        }
        // Spaces that no scanned room matches by name: their things can move into the scanned rooms.
        let unscanned = existing.filter { space in !rooms.contains(where: { same($0.name, space.name) }) }
        var used = Set<PersistentIdentifier>()
        var nextIndex = (existing.map { $0.sortIndex }.max() ?? 0) + 1
        for room in rooms {
            let name = room.name.trimmingCharacters(in: .whitespaces).isEmpty ? "Room" : room.name
            let space: Space
            // Each existing space matches at most one scanned room, so two rooms never land in one space.
            // On another floor, rooms already on the drawing are never reused, so an upstairs Bath stays separate.
            if let match = existing.first(where: {
                same($0.name, name) && !used.contains($0.persistentModelID) && !(anotherFloor && $0.isOnPlan)
            }) {
                space = match
                used.insert(match.persistentModelID)
            } else {
                space = Space(name: name, sortIndex: nextIndex)
                nextIndex += 1
                context.insert(space)
                space.place = place
            }
            if let rect = room.rect {
                space.planX = rect.x + shiftX
                space.planY = rect.y
                space.planW = rect.w
                space.planH = rect.h
            }
            for thing in room.things where thing.include {
                let already = space.activeItems.contains {
                    same($0.name, thing.name) || (!thing.category.isEmpty && $0.category == thing.category)
                }
                if already { continue }
                // A starter thing of the same kind in a room that wasn't scanned moves here, instead of a second copy.
                if !anotherFloor, !thing.category.isEmpty,
                   let starter = unscanned.filter({ !$0.isOnPlan }).flatMap({ $0.activeItems })
                       .first(where: { $0.category == thing.category && $0.space != space }) {
                    starter.space = space
                } else {
                    addThing(name: thing.name, category: thing.category, to: space, in: context)
                }
            }
        }
        UserDefaults.standard.set(true, forKey: "hasSavedScan")
        save(context)
    }

    static func save(_ context: ModelContext) {
        do {
            try context.save()
        } catch {
            AppStatus.shared.errorMessage = "NVNTRY couldn't save that change. Try it again. If it keeps happening, close and reopen the app. (\(error.localizedDescription))"
        }
        Notifications.reschedule(context: context)
    }
}
