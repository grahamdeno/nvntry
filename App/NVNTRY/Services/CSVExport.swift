import Foundation
import SwiftData

/// Everything as a CSV file the user owns. Backs the "stays yours" promise.
enum CSVExport {
    static let header = ["Space", "Level", "Name", "Category", "Make", "Model", "Serial",
                         "Purchased", "Price", "Warranty ends", "Expected life (years)",
                         "Total spent", "Next upkeep", "Next due", "Owned before"]

    static func escape(_ field: String) -> String {
        if field.contains(",") || field.contains("\"") || field.contains("\n") {
            return "\"" + field.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        return field
    }

    static func make(rows: [[String]]) -> String {
        ([header] + rows).map { $0.map(escape).joined(separator: ",") }.joined(separator: "\n") + "\n"
    }

    @MainActor
    static func write(context: ModelContext) throws -> URL {
        let items = (try? context.fetch(FetchDescriptor<Item>())) ?? []
        let day = Date.FormatStyle.dateTime.year().month(.twoDigits).day(.twoDigits)
        let rows: [[String]] = items.sorted { $0.name < $1.name }.map { item in
            let next = item.nextUpkeep
            return [
                item.homeSpace?.name ?? "",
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
                item.archivedAt == nil ? "" : "Yes",
            ]
        }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("NVNTRY export.csv")
        try make(rows: rows).write(to: url, atomically: true, encoding: .utf8)
        return url
    }
}
