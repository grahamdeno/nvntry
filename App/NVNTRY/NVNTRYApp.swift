import SwiftData
import SwiftUI

@main
struct NVNTRYApp: App {
    let container: ModelContainer

    init() {
        let schema = Schema([Place.self, Space.self, Item.self, Upkeep.self, WorkLog.self])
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
        }
        .modelContainer(container)
    }
}
