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
    var uid: String = ""
    var name: String = ""
    var kindRaw: String = "home"
    var createdAt: Date = Date()
    @Relationship(deleteRule: .cascade, inverse: \Space.place)
    var spaces: [Space]? = []
    /// Vehicles kept at this home. They belong to the home, not to a room in it.
    @Relationship(deleteRule: .cascade, inverse: \Item.vehicleHome)
    var vehicles: [Item]? = []

    init(name: String, kind: PlaceKind = .home) {
        self.uid = UUID().uuidString
        self.name = name
        self.kindRaw = kind.rawValue
        self.createdAt = Date()
    }

    var activeVehicles: [Item] {
        (vehicles ?? []).filter { $0.isActive }.sorted { $0.name < $1.name }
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
    /// "thing" or "vehicle". A vehicle hangs off a home through vehicleHome, never off a space.
    var kindRaw: String = "thing"
    var vehicleHome: Place?
    var odometer: Double = 0
    var odometerUpdated: Date?
    var odometerFirst: Double = 0
    var odometerFirstDate: Date?
    @Relationship(deleteRule: .cascade, inverse: \Item.parent)
    var children: [Item]? = []
    @Relationship(deleteRule: .cascade, inverse: \Upkeep.item)
    var upkeeps: [Upkeep]? = []
    @Relationship(deleteRule: .cascade, inverse: \WorkLog.item)
    var logs: [WorkLog]? = []
    /// Photos, receipts and manuals. Optional and additive so existing stores keep opening.
    @Relationship(deleteRule: .cascade, inverse: \Attachment.item)
    var attachments: [Attachment]? = []

    init(name: String, category: String = "") {
        self.name = name
        self.category = category
        self.createdAt = Date()
    }

    var isVehicle: Bool { kindRaw == "vehicle" }

    /// The vehicle this item is, or is part of (tires on a truck).
    var vehicleRoot: Item? { isVehicle ? self : parent?.vehicleRoot }

    /// The home this item belongs to, through its space, its vehicle, or its parent.
    var home: Place? { homeSpace?.place ?? vehicleHome ?? parent?.home }

    var milesPerDay: Double? {
        Schedule.milesPerDay(first: odometerFirst, firstDate: odometerFirstDate, latest: odometer, latestDate: odometerUpdated)
    }

    var level: String {
        if isVehicle { return "Vehicle" }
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

    var sortedAttachments: [Attachment] {
        (attachments ?? []).sorted { $0.createdAt < $1.createdAt }
    }

    var photoAttachment: Attachment? {
        sortedAttachments.first { $0.kindRaw == AttachmentKind.photo.rawValue }
    }
}

enum AttachmentKind: String, CaseIterable {
    case photo
    case receipt
    case manual
}

/// A photo, receipt or manual kept with a thing. Data lives in external storage for CloudKit.
@Model
final class Attachment {
    var uid: String = ""
    var kindRaw: String = "photo"
    var filename: String = ""
    var createdAt: Date = Date()
    @Attribute(.externalStorage) var data: Data?
    var item: Item?

    init(kind: AttachmentKind, filename: String, data: Data?) {
        self.uid = UUID().uuidString
        self.kindRaw = kind.rawValue
        self.filename = filename
        self.createdAt = Date()
        self.data = data
    }

    var kind: AttachmentKind { AttachmentKind(rawValue: kindRaw) ?? .photo }

    var isPDF: Bool { filename.lowercased().hasSuffix(".pdf") }
}

@Model
final class Upkeep {
    var uid: String = ""
    var title: String = ""
    var detail: String = ""
    var intervalMonths: Int = 12
    var lastDone: Date = Date()
    var postponedUntil: Date?
    /// For vehicles: also due every this many miles (0 means by time only).
    var intervalMiles: Double = 0
    var lastDoneMiles: Double = 0
    var item: Item?

    init(title: String, intervalMonths: Int, detail: String = "", lastDone: Date = Date()) {
        self.uid = UUID().uuidString
        self.title = title
        self.intervalMonths = intervalMonths
        self.detail = detail
        self.lastDone = lastDone
    }

    /// Whichever comes first: the time interval, or the miles projected from how much the vehicle is driven.
    var nextDue: Date {
        if let postponedUntil { return postponedUntil }
        let byTime = Schedule.nextDue(lastDone: lastDone, months: intervalMonths)
        guard intervalMiles > 0, let vehicle = item?.vehicleRoot,
              let byMiles = Schedule.mileDue(lastDoneMiles: lastDoneMiles, intervalMiles: intervalMiles,
                                             odometer: vehicle.odometer, odometerDate: vehicle.odometerUpdated,
                                             milesPerDay: vehicle.milesPerDay)
        else { return byTime }
        return min(byTime, byMiles)
    }

    var intervalText: String {
        let months = "every \(intervalMonths) mo"
        guard intervalMiles > 0 else { return months }
        return months + " or \(DistanceUnit.current.format(miles: intervalMiles))"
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
