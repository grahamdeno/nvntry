import SwiftData
import SwiftUI

@main
struct NVNTRYApp: App {
    let container: ModelContainer

    init() {
        let schema = Schema([Place.self, Space.self, Item.self, Upkeep.self, WorkLog.self])
        #if DEBUG
        // Design-audit screenshots: a seeded store in memory, no iCloud.
        if let scenario = AuditScenario.current {
            let memory = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
            do {
                container = try ModelContainer(for: schema, configurations: memory)
            } catch {
                fatalError("NVNTRY could not open its audit store: \(error)")
            }
            AuditSeed.prepare(scenario, in: container.mainContext)
            return
        }
        #endif
        // Unit tests run unsigned, without iCloud entitlements: use a store in memory only.
        if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil {
            let memory = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
            do {
                container = try ModelContainer(for: schema, configurations: memory)
            } catch {
                fatalError("NVNTRY could not open its test store: \(error)")
            }
            return
        }
        let cloud = ModelConfiguration(schema: schema, cloudKitDatabase: .private("iCloud.com.grahamdeno.nvntry"))
        if let made = try? ModelContainer(for: schema, configurations: cloud) {
            container = made
        } else {
            // If iCloud can't be set up, keep the app usable on this iPhone alone.
            let local = ModelConfiguration(schema: schema, cloudKitDatabase: .none)
            do {
                container = try ModelContainer(for: schema, configurations: local)
            } catch {
                fatalError("NVNTRY could not open its data store: \(error)")
            }
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .tint(Theme.platinum)
                .auditEnvironment()
        }
        .modelContainer(container)
    }
}
