import Foundation
import SwiftData

// CloudKit rules for every model: every stored property has a default or is optional,
// every relationship is optional, and nothing is marked unique.

enum PlaceKind: String, CaseIterable {
    case home
    case vehicle
}

@Model
final class Place {
    var name: String = ""
    var kindRaw: String = "home"
    var createdAt: Date = Date()
    @Relationship(deleteRule: .cascade, inverse: \Space.place)
    var spaces: [Space]? = []

    init(name: String, kind: PlaceKind = .home) {
        self.name = name
        self.kindRaw = kind.rawValue
        self.createdAt = Date()
    }

    var sortedSpaces: [Space] {
        (spaces ?? []).sorted { $0.sortIndex < $1.sortIndex }
    }

    var thingCount: Int {
        sortedSpaces.reduce(0) { $0 + $1.activeItems.count }
    }
}

@Model
final class Space {
    var name: String = ""
    var sortIndex: Int = 0
    // Position on the house drawing, in plan units. Zero width means "not on the drawing".
    var planX: Double = 0
    var planY: Double = 0
    var planW: Double = 0
    var planH: Double = 0
    var place: Place?
    @Relationship(deleteRule: .cascade, inverse: \Item.space)
    var items: [Item]? = []

    init(name: String, sortIndex: Int, planX: Double = 0, planY: Double = 0, planW: Double = 0, planH: Double = 0) {
        self.name = name
        self.sortIndex = sortIndex
        self.planX = planX
        self.planY = planY
        self.planW = planW
        self.planH = planH
    }

    var isOnPlan: Bool { planW > 0 && planH > 0 }

    var activeItems: [Item] {
        (items ?? []).filter { $0.archivedAt == nil }.sorted { $0.name < $1.name }
    }

    var activeUpkeeps: [Upkeep] {
        activeItems.flatMap { $0.allUpkeeps }
    }

    func worstState(now: Date = Date()) -> DueState {
        activeUpkeeps.map { $0.state(now: now) }.max() ?? .ok
    }
}

/// A thing, a component of a thing, or a part of a component.
@Model
final class Item {
    var name: String = ""
    var category: String = ""
    var make: String = ""
    var modelNumber: String = ""
    var serial: String = ""
    var purchaseDate: Date?
    var purchasePrice: Double = 0
    var warrantyEnd: Date?
    var expectedLifeYears: Double = 0
    var notes: String = ""
    var archivedAt: Date?
    var createdAt: Date = Date()
    var space: Space?
    var parent: Item?
    @Relationship(deleteRule: .cascade, inverse: \Item.parent)
    var children: [Item]? = []
    @Relationship(deleteRule: .cascade, inverse: \Upkeep.item)
    var upkeeps: [Upkeep]? = []
    @Relationship(deleteRule: .cascade, inverse: \WorkLog.item)
    var logs: [WorkLog]? = []

    init(name: String, category: String = "") {
        self.name = name
        self.category = category
        self.createdAt = Date()
    }

    var level: String {
        if parent == nil { return "Thing" }
        if parent?.parent == nil { return "Component" }
        return "Part"
    }

    var homeSpace: Space? { space ?? parent?.homeSpace }

    /// False when this item or anything above it is in "Owned before".
    var isActive: Bool { archivedAt == nil && (parent?.isActive ?? true) }

    var activeChildren: [Item] {
        (children ?? []).filter { $0.archivedAt == nil }.sorted { $0.name < $1.name }
    }

    var sortedUpkeeps: [Upkeep] {
        (upkeeps ?? []).sorted { $0.nextDue < $1.nextDue }
    }

    /// This item's upkeeps plus those of its components and parts.
    var allUpkeeps: [Upkeep] {
        (upkeeps ?? []) + activeChildren.flatMap { $0.allUpkeeps }
    }

    var sortedLogs: [WorkLog] {
        (logs ?? []).sorted { $0.date > $1.date }
    }

    /// Purchase price plus all logged spend, including components and parts.
    var totalCost: Double {
        Cost.total(purchase: purchasePrice, spends: (logs ?? []).map { $0.cost })
            + activeChildren.reduce(0) { $0 + $1.totalCost }
    }

    func worstState(now: Date = Date()) -> DueState {
        allUpkeeps.map { $0.state(now: now) }.max() ?? .ok
    }

    var nextUpkeep: Upkeep? {
        allUpkeeps.min { $0.nextDue < $1.nextDue }
    }
}

@Model
final class Upkeep {
    var uid: String = ""
    var title: String = ""
    var detail: String = ""
    var intervalMonths: Int = 12
    var lastDone: Date = Date()
    var postponedUntil: Date?
    var item: Item?

    init(title: String, intervalMonths: Int, detail: String = "", lastDone: Date = Date()) {
        self.uid = UUID().uuidString
        self.title = title
        self.intervalMonths = intervalMonths
        self.detail = detail
        self.lastDone = lastDone
    }

    var nextDue: Date {
        postponedUntil ?? Schedule.nextDue(lastDone: lastDone, months: intervalMonths)
    }

    var isActive: Bool { item?.isActive ?? false }

    func state(now: Date = Date()) -> DueState {
        Schedule.state(nextDue: nextDue, now: now)
    }
}

@Model
final class WorkLog {
    var title: String = ""
    var date: Date = Date()
    var cost: Double = 0
    var note: String = ""
    var item: Item?

    init(title: String, date: Date = Date(), cost: Double = 0, note: String = "") {
        self.title = title
        self.date = date
        self.cost = cost
        self.note = note
    }
}
