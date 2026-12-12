import SwiftData
import SwiftUI

struct ThingDetailView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Place.createdAt) private var places: [Place]
    @Bindable var item: Item
    @State private var editing: Upkeep?
    @State private var scanningLabel = false
    @State private var showLog = false
    @State private var showAddUpkeep = false
    @State private var showAddComponent = false
    @State private var componentName = ""

    var body: some View {
        Form {
            Section {
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.level).font(.footnote.weight(.semibold)).foregroundStyle(Theme.secondary)
                    TextField("Name", text: $item.name).font(.title2.bold())
                    if let space = item.homeSpace?.name {
                        Text(space).font(.subheadline).foregroundStyle(Theme.secondary)
                    }
                }
            }
            .listRowBackground(Theme.labelGround)

            if item.isVehicle {
                OdometerSection(vehicle: item)
            }

            Section("Upkeep") {
                ForEach(item.sortedUpkeeps) { upkeep in
                    UpkeepRow(upkeep: upkeep, showsItem: false) { editing = upkeep }
                }
                Button("Add upkeep") { showAddUpkeep = true }
                if !item.sortedUpkeeps.isEmpty {
                    Text(Defaults.source).font(.caption).foregroundStyle(Theme.secondary)
                }
            }
            .listRowBackground(Theme.labelGround)

            let age = Cost.ageYears(since: item.purchaseDate)
            if let fraction = Cost.lifeFraction(ageYears: age, expectedYears: item.expectedLifeYears), let age {
                Section("Lifespan") {
                    LifespanBar(fraction: fraction, warrantyFraction: warrantyFraction)
                    Text("\(age.formatted(.number.precision(.fractionLength(0...1)))) of \(item.expectedLifeYears.formatted()) years expected")
                        .font(.footnote)
                        .foregroundStyle(Theme.secondary)
                }
                .listRowBackground(Theme.labelGround)
            }

            Section("Cost") {
                LabeledContent("Spent in total", value: Money.text(item.totalCost))
                if let perYear = Cost.perYear(total: item.totalCost, ageYears: age) {
                    LabeledContent("Per year", value: Money.text(perYear))
                }
            }
            .listRowBackground(Theme.labelGround)

            Section("Details") {
                if item.parent == nil, !item.isVehicle, let home = item.home {
                    Picker("Space", selection: Binding(
                        get: { item.space?.persistentModelID },
                        set: { id in item.space = home.sortedSpaces.first { $0.persistentModelID == id } }
                    )) {
                        ForEach(home.sortedSpaces) { Text($0.name).tag(Optional($0.persistentModelID)) }
                    }
                }
                if LabelScanner.isAvailable {
                    Button {
                        scanningLabel = true
                    } label: {
                        Label("Scan the label", systemImage: "text.viewfinder").frame(minHeight: 44)
                    }
                }
                TextField("Make", text: $item.make)
                TextField("Model number", text: $item.modelNumber)
                TextField("Serial number", text: $item.serial)
                OptionalDateRow(title: "Purchase date", date: $item.purchaseDate)
                LabeledContent("Price") {
                    TextField("Price", value: $item.purchasePrice, format: .currency(code: Money.code))
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                }
                OptionalDateRow(title: "Warranty end date", date: $item.warrantyEnd)
                Stepper("Expected life: \(Int(item.expectedLifeYears)) years", value: $item.expectedLifeYears, in: 0...60, step: 1)
                TextField("Notes", text: $item.notes, axis: .vertical)
            }
            .listRowBackground(Theme.labelGround)

            if item.parent?.parent == nil {
                Section(item.parent == nil ? "Components" : "Parts") {
                    ForEach(item.activeChildren) { ItemRow(item: $0) }
                    Button(item.parent == nil ? "Add a component" : "Add a part") { showAddComponent = true }
                }
                .listRowBackground(Theme.labelGround)
            }

            Section("History") {
                if item.sortedLogs.isEmpty {
                    Text("No work logged yet.").foregroundStyle(Theme.secondary)
                }
                ForEach(item.sortedLogs) { log in
                    VStack(alignment: .leading, spacing: 2) {
                        HStack {
                            Text(log.title).font(.body.weight(.medium))
                            Spacer()
                            if log.cost > 0 { Text(Money.text(log.cost)).foregroundStyle(Theme.secondary) }
                        }
                        Text(log.date.formatted(date: .abbreviated, time: .omitted))
                            .font(.footnote).foregroundStyle(Theme.secondary)
                        if !log.note.isEmpty { Text(log.note).font(.footnote) }
                    }
                }
                .onDelete { offsets in
                    let list = item.sortedLogs
                    for index in offsets { Actions.deleteLog(list[index], in: context) }
                }
                Button("Log work") { showLog = true }
            }
            .listRowBackground(Theme.labelGround)

            Section {
                if item.archivedAt == nil {
                    Button("Move to Owned before") { Actions.setArchived(item, true, in: context) }
                } else {
                    Button("Bring back") { Actions.setArchived(item, false, in: context) }
                }
            } footer: {
                Text("Owned before keeps the history. Nothing is deleted.")
            }
            .listRowBackground(Theme.labelGround)
        }
        .themedList()
        .navigationTitle(item.name)
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear { Actions.save(context) }
        .sheet(isPresented: $showLog) { LogWorkSheet(item: item) }
        .sheet(isPresented: $showAddUpkeep) { AddUpkeepSheet(item: item) }
        .sheet(item: $editing) { EditUpkeepSheet(upkeep: $0) }
        .sheet(isPresented: $scanningLabel) { LabelScanSheet(item: item) }
        .alert(item.parent == nil ? "Add a component" : "Add a part", isPresented: $showAddComponent) {
            TextField("Name", text: $componentName)
            Button("Add") {
                let name = componentName.trimmingCharacters(in: .whitespaces)
                if !name.isEmpty { Actions.addThing(name: name, category: "", to: nil, parent: item, in: context) }
                componentName = ""
            }
            Button("Cancel", role: .cancel) { componentName = "" }
        }
    }

    private var warrantyFraction: Double? {
        guard let start = item.purchaseDate, let end = item.warrantyEnd, item.expectedLifeYears > 0 else { return nil }
        return min(max(end.timeIntervalSince(start) / Cost.secondsPerYear / item.expectedLifeYears, 0), 1)
    }
}

struct LifespanBar: View {
    let fraction: Double
    let warrantyFraction: Double?

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.floor)
                Capsule().fill(fraction >= 1 ? Theme.overdueText : Theme.accent)
                    .frame(width: geo.size.width * min(fraction, 1))
                if let warrantyFraction {
                    Rectangle().fill(Theme.dueText)
                        .frame(width: 3, height: 20)
                        .offset(x: geo.size.width * warrantyFraction - 1.5)
                }
            }
        }
        .frame(height: 12)
        .padding(.vertical, 6)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Lifespan used: \(Int(min(fraction, 1.5) * 100)) percent")
    }
}

struct OptionalDateRow: View {
    let title: String
    @Binding var date: Date?

    var body: some View {
        Toggle(title, isOn: Binding(
            get: { date != nil },
            set: { on in date = on ? (date ?? Date()) : nil }
        ))
        if let current = date {
            DatePicker("Date", selection: Binding(get: { current }, set: { date = $0 }), displayedComponents: .date)
        }
    }
}
