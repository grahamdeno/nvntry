import SwiftData
import SwiftUI

/// Which home the app is showing. Every tab reads it, so switching homes switches everything.
enum CurrentHome {
    static let key = "currentHomeID"

    static func homes(_ places: [Place]) -> [Place] {
        places.filter { $0.kindRaw == PlaceKind.home.rawValue }.sorted { $0.createdAt < $1.createdAt }
    }

    static func pick(_ places: [Place], id: String) -> Place? {
        let list = homes(places)
        return list.first { $0.uid == id } ?? list.first
    }
}

/// The home name at the top of the screen, which opens a menu to switch homes or add one.
struct HomeSwitcher: View {
    @Query(sort: \Place.createdAt) private var places: [Place]
    @AppStorage(CurrentHome.key) private var currentHomeID = ""
    @State private var showAddHome = false

    var body: some View {
        let current = CurrentHome.pick(places, id: currentHomeID)
        Menu {
            ForEach(CurrentHome.homes(places)) { home in
                Button {
                    currentHomeID = home.uid
                } label: {
                    if home.uid == current?.uid {
                        Label(home.name, systemImage: "checkmark")
                    } else {
                        Text(home.name)
                    }
                }
            }
            Divider()
            Button { showAddHome = true } label: { Label("Add a home", systemImage: "plus") }
        } label: {
            HStack(spacing: 4) {
                Text(current?.name ?? "Home").font(.headline).foregroundStyle(Theme.text)
                Image(systemName: "chevron.down").font(.caption.weight(.bold)).foregroundStyle(Theme.accent)
            }
            .frame(minHeight: 44)
        }
        .accessibilityLabel("Home: \(current?.name ?? "Home"). Switch or add a home")
        .sheet(isPresented: $showAddHome) { AddHomeSheet() }
    }
}

/// Secondary tabs keep a native large title. The home switcher appears only when there is more than one home.
struct HomeSwitcherToolbar: ToolbarContent {
    @Query(sort: \Place.createdAt) private var places: [Place]

    @ToolbarContentBuilder
    var body: some ToolbarContent {
        if CurrentHome.homes(places).count > 1 {
            ToolbarItem(placement: .topBarLeading) { HomeSwitcher() }
        }
    }
}

struct AddHomeSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @AppStorage(CurrentHome.key) private var currentHomeID = ""
    @AppStorage("needsHouseWalk") private var needsHouseWalk = false
    @AppStorage("launchWalkAfterSetup") private var launchWalkAfterSetup = false
    @State private var name = ""
    @State private var isHouse = true
    @State private var withTypical = true

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name, like Beach house", text: $name)
                    Picker("Type", selection: $isHouse) {
                        Text("House").tag(true)
                        Text("Apartment or condo").tag(false)
                    }
                    .pickerStyle(.segmented)
                    Toggle("Start with typical things", isOn: $withTypical)
                } footer: {
                    Text("Each home has its own rooms, things, vehicles and records. Switch homes from the name at the top of the Home screen.")
                }
                .listRowBackground(Theme.labelGround)
            }
            .themedList()
            .navigationTitle("Add a home")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        let picked = withTypical ? Defaults.catalog.filter { $0.onByDefault } : []
                        let home = Actions.makeHome(name: name.trimmingCharacters(in: .whitespaces),
                                                    isHouse: isHouse, picked: picked, in: context)
                        currentHomeID = home.uid
                        if withTypical {
                            needsHouseWalk = true
                            launchWalkAfterSetup = true
                        }
                        dismiss()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }
}

/// Vehicles kept at the home you're viewing, each with its mileage and next service.
struct VehiclesView: View {
    @Query(sort: \Place.createdAt) private var places: [Place]
    @AppStorage(CurrentHome.key) private var currentHomeID = ""
    @Environment(\.dueSoonLeadDays) private var soonDays
    @Environment(\.distanceUnitRaw) private var distanceUnitRaw
    @State private var showAdd = false
    @State private var showSettings = false
    @State private var search = ""

    private var home: Place? { CurrentHome.pick(places, id: currentHomeID) }

    private func matches(_ vehicle: Item) -> Bool {
        let query = search.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return true }
        return vehicle.name.localizedCaseInsensitiveContains(query)
            || vehicle.make.localizedCaseInsensitiveContains(query)
            || vehicle.modelNumber.localizedCaseInsensitiveContains(query)
            || vehicle.serial.localizedCaseInsensitiveContains(query)
            || vehicle.notes.localizedCaseInsensitiveContains(query)
            || vehicle.allUpkeeps.contains { $0.title.localizedCaseInsensitiveContains(query) || $0.detail.localizedCaseInsensitiveContains(query) }
    }

    var body: some View {
        NavigationStack {
            List {
                let _ = soonDays
                let _ = distanceUnitRaw
                let vehicles = (home?.activeVehicles ?? []).filter(matches)
                if vehicles.isEmpty && search.trimmingCharacters(in: .whitespaces).isEmpty {
                    Section {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("No vehicles yet").font(.headline)
                            Text("Add a car, truck, motorcycle or boat kept at \(home?.name ?? "this home"). NVNTRY tracks service by months or \(DistanceUnit.current == .kilometers ? "kilometers" : "miles"), whichever comes first.")
                                .font(.subheadline)
                                .foregroundStyle(Theme.secondary)
                            Button {
                                showAdd = true
                            } label: {
                                Text("Add a vehicle").font(.headline).frame(maxWidth: .infinity, minHeight: 44)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(Theme.accent)
                            .foregroundStyle(Theme.onAccent)
                        }
                        .padding(.vertical, 6)
                    }
                    .listRowBackground(Theme.labelGround)
                } else {
                    Section {
                        ForEach(vehicles) { VehicleRow(vehicle: $0) }
                    }
                    .listRowBackground(Theme.labelGround)
                }
                let gone = (home?.vehicles ?? []).filter { !$0.isActive }.filter(matches)
                if !gone.isEmpty {
                    Section("Owned before") {
                        ForEach(gone) { VehicleRow(vehicle: $0) }
                    }
                    .listRowBackground(Theme.labelGround)
                }
            }
            .themedList()
            .navigationTitle("Vehicles")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                HomeSwitcherToolbar()
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showAdd = true } label: { Label("Add a vehicle", systemImage: "plus") }
                        .disabled(home == nil)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    SettingsToolbarButton(showSettings: $showSettings)
                }
            }
            .searchable(text: $search, prompt: "Search vehicles")
            .sheet(isPresented: $showSettings) { SettingsView() }
            .sheet(isPresented: $showAdd) {
                if let home { AddVehicleSheet(home: home) }
            }
            .navigationDestination(for: Item.self) { ThingDetailView(item: $0) }
        }
    }
}

struct VehicleRow: View {
    let vehicle: Item

    var body: some View {
        NavigationLink(value: vehicle) {
            VStack(alignment: .leading, spacing: 4) {
                Text(vehicle.name).font(.body.weight(.semibold))
                let details = [vehicle.make, vehicle.modelNumber].filter { !$0.isEmpty }.joined(separator: " ")
                let miles = vehicle.odometer > 0 ? DistanceUnit.current.format(miles: vehicle.odometer) : ""
                let line = [details, miles].filter { !$0.isEmpty }.joined(separator: " · ")
                if !line.isEmpty {
                    Text(line).font(.footnote).foregroundStyle(Theme.secondary).monospacedDigit()
                }
                if !vehicle.isActive {
                    Text("Owned before").font(.footnote).foregroundStyle(Theme.secondary)
                } else if let next = vehicle.nextUpkeep {
                    StatusLabel(state: next.state(), text: "\(next.title) · \(Schedule.dueText(nextDue: next.nextDue))")
                }
            }
            .padding(.vertical, 2)
        }
    }
}

struct AddVehicleSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    let home: Place

    @AppStorage(DistanceUnit.key) private var distanceRaw = DistanceUnit.miles.rawValue
    @State private var name = ""
    @State private var make = ""
    @State private var model = ""
    @State private var odometer: Double = 0
    @State private var withUpkeep = true

    private var unit: DistanceUnit { DistanceUnit.resolved(distanceRaw) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name, like Truck", text: $name)
                    TextField("Make", text: $make)
                    TextField("Model", text: $model)
                    LabeledContent("Odometer") {
                        TextField(unit.entryPrompt, value: $odometer, format: .number)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                            .monospacedDigit()
                    }
                    Toggle("Add typical upkeep", isOn: $withUpkeep)
                } footer: {
                    Text("Oil, tires, filters, wipers and registration, by months or \(unit == .kilometers ? "kilometers" : "miles"), whichever comes first. Update the odometer now and then and NVNTRY learns how much you drive.")
                }
                .listRowBackground(Theme.labelGround)
            }
            .themedList()
            .navigationTitle("Add a vehicle")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        Actions.addVehicle(name: name.trimmingCharacters(in: .whitespaces), make: make, model: model,
                                           odometer: unit.miles(fromDisplay: odometer), withUpkeep: withUpkeep, to: home, in: context)
                        dismiss()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }
}

/// Mileage on a vehicle's detail screen.
struct OdometerSection: View {
    @Environment(\.modelContext) private var context
    let vehicle: Item
    @AppStorage(DistanceUnit.key) private var distanceRaw = DistanceUnit.miles.rawValue
    @State private var reading: Double?

    private var unit: DistanceUnit { DistanceUnit.resolved(distanceRaw) }

    var body: some View {
        Section(unit == .kilometers ? "Kilometers" : "Mileage") {
            LabeledContent("Odometer", value: vehicle.odometer > 0 ? unit.format(miles: vehicle.odometer) : "Not set")
                .monospacedDigit()
            if let updated = vehicle.odometerUpdated {
                LabeledContent("Last updated", value: updated.formatted(date: .abbreviated, time: .omitted))
                    .monospacedDigit()
            }
            if let rate = vehicle.milesPerDay {
                LabeledContent("Driving", value: unit.formatPerYear(milesPerDay: rate))
                    .monospacedDigit()
            }
            HStack {
                TextField("New reading", value: $reading, format: .number)
                    .keyboardType(.numberPad)
                    .monospacedDigit()
                Button("Update") {
                    if let reading { Actions.updateOdometer(vehicle, to: unit.miles(fromDisplay: reading), in: context) }
                    reading = nil
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
                .disabled((reading ?? 0) <= 0)
            }
        }
        .listRowBackground(Theme.labelGround)
    }
}
