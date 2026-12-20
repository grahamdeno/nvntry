import SwiftData
import SwiftUI

struct ThingsView: View {
    @Query(sort: \Place.createdAt) private var places: [Place]
    @Query private var items: [Item]
    @AppStorage(CurrentHome.key) private var currentHomeID = ""
    @Environment(\.dueSoonLeadDays) private var soonDays

    private var home: Place? { CurrentHome.pick(places, id: currentHomeID) }
    @State private var search = ""
    @State private var showAdd = false
    @State private var showSettings = false

    private var archived: [Item] {
        items.filter { $0.archivedAt != nil && $0.vehicleRoot == nil && $0.home == home }.sorted { $0.name < $1.name }
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(home?.sortedSpaces ?? []) { space in
                    let things = filtered(space.activeItems)
                    if !things.isEmpty {
                        Section(space.name) {
                            ForEach(things) { ItemRow(item: $0) }
                        }
                        .listRowBackground(Theme.labelGround)
                    }
                }
                let gone = filtered(archived)
                if !gone.isEmpty {
                    Section("Owned before") {
                        ForEach(gone) { ItemRow(item: $0) }
                    }
                    .listRowBackground(Theme.labelGround)
                }
                if !matchingVehicles.isEmpty {
                    Section("Vehicles") {
                        ForEach(matchingVehicles) { ItemRow(item: $0) }
                    }
                    .listRowBackground(Theme.labelGround)
                }
            }
            .overlay {
                if (home?.sortedSpaces.flatMap { $0.activeItems } ?? []).isEmpty && archived.isEmpty {
                    ContentUnavailableView("No things yet", systemImage: "shippingbox",
                                           description: Text("Scan your home or tap + to add what you own."))
                        .accessibilityHint(soonDays == ReminderPreferences.defaultSoonDays ? "" : "Due soon is \(soonDays) days")
                }
            }
            .searchable(text: $search, prompt: "Search things")
            .themedList()
            .navigationTitle("Things")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                HomeSwitcherToolbar()
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showAdd = true } label: { Label("Add", systemImage: "plus") }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    SettingsToolbarButton(showSettings: $showSettings)
                }
            }
            .sheet(isPresented: $showSettings) { SettingsView() }
            .sheet(isPresented: $showAdd) { AddSheet() }
            .navigationDestination(for: Item.self) { ThingDetailView(item: $0) }
            .navigationDestination(for: Space.self) { SpaceView(space: $0) }
        }
    }

    private func filtered(_ list: [Item]) -> [Item] {
        let query = search.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return list }
        return list.filter { item in
            item.name.localizedCaseInsensitiveContains(query) ||
                item.make.localizedCaseInsensitiveContains(query) ||
                item.modelNumber.localizedCaseInsensitiveContains(query) ||
                item.serial.localizedCaseInsensitiveContains(query) ||
                item.notes.localizedCaseInsensitiveContains(query) ||
                item.allUpkeeps.contains {
                    $0.title.localizedCaseInsensitiveContains(query) || $0.detail.localizedCaseInsensitiveContains(query)
                }
        }
    }

    private var matchingVehicles: [Item] {
        let query = search.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return [] }
        return (home?.activeVehicles ?? []).filter { vehicle in
            vehicle.name.localizedCaseInsensitiveContains(query) ||
                vehicle.make.localizedCaseInsensitiveContains(query) ||
                vehicle.modelNumber.localizedCaseInsensitiveContains(query) ||
                vehicle.serial.localizedCaseInsensitiveContains(query) ||
                vehicle.notes.localizedCaseInsensitiveContains(query) ||
                vehicle.allUpkeeps.contains {
                    $0.title.localizedCaseInsensitiveContains(query) || $0.detail.localizedCaseInsensitiveContains(query)
                }
        }
    }
}

struct ItemRow: View {
    let item: Item

    var body: some View {
        NavigationLink(value: item) {
            VStack(alignment: .leading, spacing: 4) {
                Text(item.name).font(.body.weight(.medium))
                if !item.isActive {
                    Text("Owned before").font(.footnote).foregroundStyle(Theme.secondary)
                } else if let next = item.nextUpkeep {
                    StatusLabel(state: next.state(), text: "\(next.title) · \(Schedule.dueText(nextDue: next.nextDue))")
                } else {
                    Text("No upkeep yet").font(.footnote).foregroundStyle(Theme.secondary)
                }
            }
            .padding(.vertical, 2)
        }
    }
}

struct SpaceView: View {
    @Environment(\.modelContext) private var context
    @Bindable var space: Space
    @State private var showAdd = false
    @State private var editing: Upkeep?

    var body: some View {
        List {
            let tasks = space.activeUpkeeps.sorted { $0.nextDue < $1.nextDue }
            if let first = tasks.first, first.state() >= .soon {
                Section("Due in this room") {
                    ForEach(tasks.filter { $0.state() >= .soon }) { upkeep in
                        UpkeepRow(upkeep: upkeep) { editing = upkeep }
                    }
                }
                .listRowBackground(Theme.labelGround)
            }
            Section("Things") {
                if space.activeItems.isEmpty {
                    Text("Nothing here yet.").foregroundStyle(Theme.secondary)
                }
                ForEach(space.activeItems) { ItemRow(item: $0) }
                Button("Add a thing here") { showAdd = true }
            }
            .listRowBackground(Theme.labelGround)
            Section("Space") {
                TextField("Name", text: $space.name)
            }
            .listRowBackground(Theme.labelGround)
        }
        .themedList()
        .navigationTitle(space.name)
        .sheet(isPresented: $showAdd) { AddSheet(preselectedSpace: space) }
        .sheet(item: $editing) { EditUpkeepSheet(upkeep: $0) }
    }
}
