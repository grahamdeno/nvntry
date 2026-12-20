import Foundation
import SwiftData

/// Everything as CSV files the user owns: things, and the full work history. Backs "stays yours".
enum CSVExport {
    static let header = ["Home", "Space", "Level", "Name", "Category", "Make", "Model", "Serial",
                         "Purchased", "Price", "Warranty ends", "Expected life (years)",
                         "Total spent", "Next upkeep", "Next due", "Owned before"]
    static let historyHeader = ["Home", "Date", "Work", "Thing", "Space", "Cost", "Note"]

    static func escape(_ field: String) -> String {
        if field.contains(",") || field.contains("\"") || field.contains("\n") {
            return "\"" + field.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        return field
    }

    static func make(rows: [[String]], header: [String] = CSVExport.header) -> String {
        ([header] + rows).map { $0.map(escape).joined(separator: ",") }.joined(separator: "\n") + "\n"
    }

    @MainActor
    static func write(context: ModelContext) throws -> [URL] {
        let items = (try? context.fetch(FetchDescriptor<Item>())) ?? []
        let logs = (try? context.fetch(FetchDescriptor<WorkLog>())) ?? []
        let day = Date.FormatStyle.dateTime.year().month(.twoDigits).day(.twoDigits)
        let rows: [[String]] = items.sorted { $0.name < $1.name }.map { item in
            let next = item.nextUpkeep
            return [
                item.home?.name ?? "",
                item.homeSpace?.name ?? item.vehicleRoot?.name ?? "",
                item.level,
                item.name,
                item.category,
                item.make,
                item.modelNumber,
                item.serial,
                item.purchaseDate.map { $0.formatted(day) } ?? "",
                item.purchasePrice == 0 ? "" : String(format: "%.2f", item.purchasePrice),
                item.warrantyEnd.map { $0.formatted(day) } ?? "",
                item.expectedLifeYears == 0 ? "" : String(format: "%.0f", item.expectedLifeYears),
                String(format: "%.2f", item.totalCost),
                next?.title ?? "",
                next.map { $0.nextDue.formatted(day) } ?? "",
                item.isActive ? "" : "Yes",
            ]
        }
        let history: [[String]] = logs.sorted { $0.date > $1.date }.map { log in
            [log.item?.home?.name ?? "", log.date.formatted(day), log.title, log.item?.name ?? "",
             log.item?.homeSpace?.name ?? log.item?.vehicleRoot?.name ?? "",
             String(format: "%.2f", log.cost), log.note]
        }
        let folder = FileManager.default.temporaryDirectory
        let thingsURL = folder.appendingPathComponent("NVNTRY things.csv")
        let historyURL = folder.appendingPathComponent("NVNTRY work history.csv")
        try make(rows: rows).write(to: thingsURL, atomically: true, encoding: .utf8)
        try make(rows: history, header: historyHeader).write(to: historyURL, atomically: true, encoding: .utf8)
        return [thingsURL, historyURL]
    }
}
