import SwiftData
import SwiftUI

struct AddSheet: View {
    enum Kind: String, CaseIterable { case thing = "Thing", space = "Space" }

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Place.createdAt) private var places: [Place]
    @AppStorage(CurrentHome.key) private var currentHomeID = ""
    var preselectedSpace: Space?

    @State private var kind: Kind = .thing
    @State private var name = ""
    @State private var category = ""
    @State private var spaceID: PersistentIdentifier?
    @State private var purchaseDate: Date?
    @State private var priceText = ""

    private var home: Place? { preselectedSpace?.place ?? CurrentHome.pick(places, id: currentHomeID) }
    private var spaces: [Space] { home?.sortedSpaces ?? [] }

    var body: some View {
        NavigationStack {
            Form {
                Picker("Add", selection: $kind) {
                    ForEach(Kind.allCases, id: \.self) { Text($0.rawValue) }
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)

                if kind == .thing {
                    Section {
                        TextField("Name", text: $name)
                        Picker("Type", selection: $category) {
                            Text("Other").tag("")
                            ForEach(Defaults.catalog) { Text($0.name).tag($0.name) }
                        }
                        .onChange(of: category) { _, new in
                            if name.isEmpty || Defaults.category(named: name) != nil { name = new }
                        }
                        Picker("Space", selection: $spaceID) {
                            ForEach(spaces) { Text($0.name).tag(Optional($0.persistentModelID)) }
                        }
                    } footer: {
                        if !category.isEmpty {
                            Text("Adds typical upkeep and lifespan for this kind of thing. You can change them.")
                        }
                    }
                    .listRowBackground(Theme.labelGround)
                    Section {
                        OptionalDateRow(title: "Purchase date", date: $purchaseDate)
                        LabeledContent("Price") {
                            TextField("Optional", text: $priceText)
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                                .monospacedDigit()
                        }
                    }
                    .listRowBackground(Theme.labelGround)
                } else {
                    Section {
                        TextField("Space name, like Attic", text: $name)
                    } footer: {
                        Text("New spaces appear on the house drawing. Scan your home to place them exactly.")
                    }
                    .listRowBackground(Theme.labelGround)
                }
            }
            .themedList()
            .navigationTitle(kind == .thing ? "Add a thing" : "Add a space")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") { add() }.disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear {
                spaceID = preselectedSpace?.persistentModelID ?? spaces.first?.persistentModelID
            }
        }
    }

    private func add() {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        switch kind {
        case .thing:
            let space = spaces.first { $0.persistentModelID == spaceID }
            let price = Double(priceText.replacingOccurrences(of: "[^0-9.]", with: "", options: .regularExpression)) ?? 0
            Actions.addThing(name: trimmed, category: category, to: space, purchaseDate: purchaseDate, price: price, in: context)
        case .space:
            if let home { Actions.addSpace(named: trimmed, to: home, in: context) }
        }
        dismiss()
    }
}

struct AddUpkeepSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    let item: Item

    @State private var title = ""
    @State private var months = 6
    @State private var knowLastDone = false
    @State private var lastDone = Date()

    var body: some View {
        NavigationStack {
            Form {
                Section {
                TextField("What needs doing", text: $title)
                Stepper("Every \(months) months", value: $months, in: 1...120)
                Toggle("I know when it was last done", isOn: $knowLastDone)
                if knowLastDone {
                    DatePicker("Last done", selection: $lastDone, in: ...Date(), displayedComponents: .date)
                } else {
                    Text("The clock starts today.").foregroundStyle(Theme.secondary)
                }
                }
                .listRowBackground(Theme.labelGround)
            }
            .themedList()
            .navigationTitle("Add upkeep")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        Actions.addUpkeep(to: item, title: title.trimmingCharacters(in: .whitespaces), months: months,
                                          lastDone: knowLastDone ? lastDone : Date(), in: context)
                        dismiss()
                    }
                    .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }
}

struct LogWorkSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    let item: Item

    @State private var upkeepID: String = ""
    @State private var title = ""
    @State private var date = Date()
    @State private var costText = ""
    @State private var note = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                Picker("For", selection: $upkeepID) {
                    Text("Other work").tag("")
                    ForEach(item.sortedUpkeeps) { Text($0.title).tag($0.uid) }
                }
                if upkeepID.isEmpty {
                    TextField("What you did", text: $title)
                }
                DatePicker("Date", selection: $date, in: ...Date(), displayedComponents: .date)
                LabeledContent("Cost") {
                    TextField("Optional", text: $costText)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .monospacedDigit()
                }
                TextField("Note, like the part number", text: $note, axis: .vertical)
                }
                .listRowBackground(Theme.labelGround)
            }
            .themedList()
            .navigationTitle("Log work")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(upkeepID.isEmpty && title.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }

    private func save() {
        let cost = Double(costText.replacingOccurrences(of: "[^0-9.]", with: "", options: .regularExpression)) ?? 0
        if let upkeep = item.sortedUpkeeps.first(where: { $0.uid == upkeepID }) {
            Actions.markDone(upkeep, cost: cost, note: note, date: date, in: context)
        } else {
            Actions.logWork(on: item, title: title.trimmingCharacters(in: .whitespaces), date: date, cost: cost, note: note, in: context)
        }
        dismiss()
    }
}

/// Right after Done: add what it cost and a note, without hunting for the history.
struct AddCostSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Bindable var log: WorkLog

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LabeledContent("Cost") {
                        TextField("Cost", value: $log.cost, format: .currency(code: Money.code))
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                    }
                    TextField("Note, like the part number", text: $log.note, axis: .vertical)
                } header: {
                    Text(log.title)
                }
                .listRowBackground(Theme.labelGround)
            }
            .themedList()
            .navigationTitle("Add cost")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        Actions.save(context)
                        dismiss()
                    }
                }
            }
        }
        .presentationDetents([.medium])
    }
}
