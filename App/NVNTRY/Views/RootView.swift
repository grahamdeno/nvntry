import SwiftData
import SwiftUI

struct RootView: View {
    @Query private var places: [Place]

    var body: some View {
        if places.isEmpty {
            SetupView()
        } else {
            TabView {
                Tab("Home", systemImage: "house") { HomeView() }
                Tab("Things", systemImage: "list.bullet") { ThingsView() }
                Tab("Records", systemImage: "doc.text") { RecordsView() }
            }
            .tint(Theme.accent)
        }
    }
}

/// First run: a due list in under three minutes. Pick the home type, tick the big things, done.
struct SetupView: View {
    @Environment(\.modelContext) private var context
    @State private var isHouse = true
    @State private var name = "Home"
    @State private var picked: Set<String> = Set(Defaults.catalog.filter { $0.onByDefault }.map { $0.name })

    private var choices: [Defaults.Category] {
        Defaults.catalog.filter { isHouse || !$0.houseOnly }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text("Tick what you have. NVNTRY sets typical upkeep for each, starting today. You can change any of it later.")
                        .font(.subheadline)
                        .foregroundStyle(Theme.secondary)
                }
                Section("Your home") {
                    TextField("Name", text: $name)
                    Picker("Type", selection: $isHouse) {
                        Text("House").tag(true)
                        Text("Apartment or condo").tag(false)
                    }
                    .pickerStyle(.segmented)
                }
                Section("What you have") {
                    ForEach(choices) { category in
                        Toggle(isOn: Binding(
                            get: { picked.contains(category.name) },
                            set: { on in
                                if on { picked.insert(category.name) } else { picked.remove(category.name) }
                            }
                        )) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(category.name)
                                Text(category.upkeeps.map { $0.title }.joined(separator: ", "))
                                    .font(.footnote)
                                    .foregroundStyle(Theme.secondary)
                            }
                        }
                    }
                }
                Section {
                    Button {
                        Actions.makeHome(name: name, isHouse: isHouse,
                                         picked: choices.filter { picked.contains($0.name) }, in: context)
                        Notifications.requestPermission()
                    } label: {
                        Text("Make my due list").font(.headline).frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.borderedProminent)
                } footer: {
                    Text("Already set up on another iPhone? Give iCloud a minute to bring your home over before you start here.")
                }
            }
            .navigationTitle("Welcome to NVNTRY")
        }
    }
}

struct RecordsView: View {
    @Environment(\.modelContext) private var context
    @Query private var logs: [WorkLog]
    @Query private var items: [Item]
    @State private var exportURL: URL?

    private var spentThisYear: Double {
        let year = Calendar.current.component(.year, from: Date())
        return logs.filter { Calendar.current.component(.year, from: $0.date) == year }.reduce(0) { $0 + $1.cost }
    }

    var body: some View {
        NavigationStack {
            List {
                Section("Spent") {
                    LabeledContent("Upkeep this year", value: Money.text(spentThisYear))
                    LabeledContent("Upkeep all time", value: Money.text(logs.reduce(0) { $0 + $1.cost }))
                    LabeledContent("Purchases recorded", value: Money.text(items.reduce(0) { $0 + $1.purchasePrice }))
                }
                Section {
                    if let exportURL {
                        ShareLink(item: exportURL) { Label("Share the CSV file", systemImage: "square.and.arrow.up") }
                    } else {
                        Button("Export everything as CSV") { exportURL = try? CSVExport.write(context: context) }
                    }
                } header: {
                    Text("Your data")
                } footer: {
                    Text("No account. No server. Your records stay on your iPhone and in your own iCloud.")
                }
            }
            .navigationTitle("Records")
        }
    }
}
