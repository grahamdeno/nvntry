import SwiftData
import SwiftUI

/// Every scheduled upkeep, grouped by how urgent it is. Tap to edit; Done is right there.
struct AllUpkeepView: View {
    @Query private var upkeeps: [Upkeep]
    @Query(sort: \Place.createdAt) private var places: [Place]
    @AppStorage(CurrentHome.key) private var currentHomeID = ""
    @State private var editing: Upkeep?

    private var home: Place? { CurrentHome.pick(places, id: currentHomeID) }
    private var active: [Upkeep] {
        upkeeps.filter { $0.isActive && $0.item?.home == home }.sorted { $0.nextDue < $1.nextDue }
    }

    var body: some View {
        List {
            group("Overdue", active.filter { $0.state() == .overdue })
            group("Due now and soon", active.filter { $0.state() == .due || $0.state() == .soon })
            group("Later", active.filter { $0.state() == .ok })
            if active.isEmpty {
                Text("Nothing scheduled yet.").foregroundStyle(Theme.secondary)
            }
        }
        .themedList()
        .navigationTitle("All upkeep")
        .sheet(item: $editing) { EditUpkeepSheet(upkeep: $0) }
    }

    @ViewBuilder
    private func group(_ title: String, _ list: [Upkeep]) -> some View {
        if !list.isEmpty {
            Section(title) {
                ForEach(list) { upkeep in
                    UpkeepRow(upkeep: upkeep) { editing = upkeep }
                }
            }
            .listRowBackground(Theme.labelGround)
        }
    }
}

struct UpkeepRow: View {
    @Environment(\.modelContext) private var context
    let upkeep: Upkeep
    var showsItem = true
    let onEdit: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Button(action: onEdit) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(upkeep.title).font(.body.weight(.medium)).foregroundStyle(Theme.text)
                    if showsItem, let item = upkeep.item {
                        Text([item.name, item.homeSpace?.name].compactMap { $0 }.joined(separator: " · "))
                            .font(.footnote).foregroundStyle(Theme.secondary)
                    }
                    StatusLabel(state: upkeep.state(), text: "\(Schedule.dueText(nextDue: upkeep.nextDue)) · \(upkeep.intervalText)")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Edit how often and when it was last done")
            Button("Done") { Actions.markDone(upkeep, in: context) }
                .buttonStyle(.bordered)
                .controlSize(.large)
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            Button { Actions.markDone(upkeep, in: context) } label: { Label("Done", systemImage: "checkmark") }
                .tint(Theme.accent)
        }
        .swipeActions(edge: .leading, allowsFullSwipe: true) {
            Button { Actions.postpone(upkeep, days: 30, in: context) } label: { Label("Later", systemImage: "clock") }
                .tint(Theme.platinum)
        }
        .contextMenu {
            Button { Actions.markDone(upkeep, in: context) } label: { Label("Done", systemImage: "checkmark") }
            Button { Actions.postpone(upkeep, days: 7, in: context) } label: { Label("Later: 1 week", systemImage: "clock") }
            Button { Actions.postpone(upkeep, days: 30, in: context) } label: { Label("Later: 1 month", systemImage: "clock") }
            Button(action: onEdit) { Label("Edit", systemImage: "pencil") }
        }
    }
}

struct EditUpkeepSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Bindable var upkeep: Upkeep
    @State private var confirmDelete = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("What needs doing", text: $upkeep.title)
                    Stepper("Every \(upkeep.intervalMonths) months", value: $upkeep.intervalMonths, in: 1...120)
                    if upkeep.item?.vehicleRoot != nil {
                        LabeledContent("Or every") {
                            TextField("Miles", value: $upkeep.intervalMiles, format: .number)
                                .keyboardType(.numberPad)
                                .multilineTextAlignment(.trailing)
                        }
                        LabeledContent("Miles when last done") {
                            TextField("Miles", value: $upkeep.lastDoneMiles, format: .number)
                                .keyboardType(.numberPad)
                                .multilineTextAlignment(.trailing)
                        }
                    }
                    DatePicker("Last done", selection: $upkeep.lastDone, in: ...Date(), displayedComponents: .date)
                    TextField("Notes, like the filter size", text: $upkeep.detail, axis: .vertical)
                } footer: {
                    Text("Next due: \(upkeep.nextDue.formatted(date: .long, time: .omitted))")
                }
                .listRowBackground(Theme.labelGround)
                if upkeep.postponedUntil != nil {
                    Section {
                        Button("Clear the Later date") { upkeep.postponedUntil = nil }
                    }
                    .listRowBackground(Theme.labelGround)
                }
                Section {
                    Button("Delete this upkeep", role: .destructive) { confirmDelete = true }
                }
                .listRowBackground(Theme.labelGround)
            }
            .themedList()
            .navigationTitle("Edit upkeep")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        Actions.save(context)
                        dismiss()
                    }
                }
            }
            .confirmationDialog("Delete \(upkeep.title)?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Delete", role: .destructive) {
                    let doomed = upkeep
                    dismiss()
                    Task { @MainActor in
                        try? await Task.sleep(for: .milliseconds(400))
                        context.delete(doomed)
                        Actions.save(context)
                    }
                }
            } message: {
                Text("Work you logged for it stays in the history.")
            }
        }
    }
}

/// The house walk: one quick question per thing, so day one has real work in it. The answer applies
/// to all of that thing's upkeep, or each can be set separately. "I don't know" puts it on today's list.
struct HouseWalkView: View {
    /// After a scan, only things added in the last few minutes are asked about.
    var onlyRecent = false
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @AppStorage("needsHouseWalk") private var needsHouseWalk = false
    @AppStorage("houseWalkOffered") private var houseWalkOffered = false
    @Query private var items: [Item]
    @Query(sort: \Place.createdAt) private var places: [Place]
    @AppStorage(CurrentHome.key) private var currentHomeID = ""
    @State private var order: [PersistentIdentifier] = []
    @State private var index = 0
    @State private var separately = false
    @State private var scanningItem: Item?

    private var current: Item? {
        guard index < order.count else { return nil }
        return items.first { $0.persistentModelID == order[index] }
    }

    private var home: Place? { CurrentHome.pick(places, id: currentHomeID) }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 14) {
                if let item = current {
                    ProgressView(value: Double(index), total: Double(max(order.count, 1)))
                        .tint(Theme.accent)
                        .accessibilityLabel("\(index + 1) of \(order.count)")
                    if let home {
                        DollhouseView(spaces: home.sortedSpaces, highlight: item.homeSpace, showsLabels: false)
                            .frame(height: 120)
                            .accessibilityHidden(true)
                    }
                    Text([item.homeSpace?.name ?? item.vehicleRoot?.name, "\(index + 1) of \(order.count)"]
                        .compactMap { $0 }.joined(separator: " · "))
                        .font(.footnote.weight(.semibold)).foregroundStyle(Theme.secondary)
                    Text(item.name).font(.title.bold())
                    let upkeeps = item.sortedUpkeeps
                    if separately {
                        ForEach(upkeeps) { upkeep in
                            HStack {
                                Text(upkeep.title).font(.body)
                                Spacer()
                                Menu {
                                    ForEach(LastDoneAnswer.allCases, id: \.self) { answer in
                                        Button(answer.label) { Actions.answer(upkeep, answer, in: context) }
                                    }
                                } label: {
                                    Text("Last done…").frame(minHeight: 44)
                                }
                            }
                        }
                        Button {
                            next()
                        } label: {
                            Text("Next").font(.headline).frame(maxWidth: .infinity, minHeight: 50)
                        }
                        .buttonStyle(.borderedProminent)
                       .tint(Theme.accent)
                        .foregroundStyle(Theme.onAccent)
                    } else {
                        Text(upkeeps.count == 1
                             ? "When was \(upkeeps[0].title.lowercased()) last done?"
                             : "When was it last looked after? (\(upkeeps.map { $0.title.lowercased() }.joined(separator: ", ")))")
                            .font(.body).foregroundStyle(Theme.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        VStack(spacing: 10) {
                            ForEach(LastDoneAnswer.allCases, id: \.self) { answer in
                                Button {
                                    for upkeep in upkeeps { Actions.answer(upkeep, answer, in: context) }
                                    next()
                                } label: {
                                    Text(answer.label).font(.headline).frame(maxWidth: .infinity, minHeight: 48)
                                }
                                .buttonStyle(.bordered)
                                .tint(Theme.platinum)
                                .buttonBorderShape(.roundedRectangle(radius: 14))
                            }
                        }
                        if upkeeps.count > 1 {
                            Button("Answer each task separately") { separately = true }
                                .frame(minHeight: 44)
                                .foregroundStyle(Theme.platinum)
                        }
                    }
                    if item.modelNumber.isEmpty, !item.isVehicle, LabelScanner.isAvailable {
                        Button {
                            scanningItem = item
                        } label: {
                            Label("Scan its label for model and serial", systemImage: "text.viewfinder")
                                .frame(maxWidth: .infinity, minHeight: 44)
                        }
                        .foregroundStyle(Theme.platinum)
                    }
                    Spacer(minLength: 0)
                } else {
                    Spacer()
                    Image(systemName: "checkmark.circle.fill").font(.system(size: 56)).foregroundStyle(Theme.accent)
                    Text("That's the whole house").font(.largeTitle.bold())
                    Text("Home now shows what needs doing first. Anything you didn't know is on the list to check.")
                        .foregroundStyle(Theme.secondary)
                    Button {
                        finish()
                    } label: {
                        Text("Show my home").font(.headline).frame(maxWidth: .infinity, minHeight: 50)
                    }
                    .buttonStyle(.borderedProminent)
                   .tint(Theme.accent)
                    .foregroundStyle(Theme.onAccent)
                    Spacer()
                }
            }
            .padding(24)
            .themedScreen()
            .navigationTitle("House walk")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Finish later") { finish() }
                }
                if current != nil {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Skip") { next() }
                    }
                }
            }
            .sheet(item: $scanningItem) { LabelScanSheet(item: $0) }
            .onAppear {
                if order.isEmpty {
                    let cutoff = Date().addingTimeInterval(-900)
                    order = items
                        .filter { item in
                            item.isActive && item.home == home && !(item.upkeeps ?? []).isEmpty
                                && (!onlyRecent || item.createdAt > cutoff)
                        }
                        .sorted {
                            ($0.homeSpace?.sortIndex ?? 999, $0.name) < ($1.homeSpace?.sortIndex ?? 999, $1.name)
                        }
                        .map { $0.persistentModelID }
                }
            }
        }
    }

    private func next() {
        separately = false
        index += 1
        if index >= order.count {
            needsHouseWalk = false
            houseWalkOffered = true
        }
    }

    private func finish() {
        // Ask for reminders after the walk, when there is a list worth being reminded about.
        Notifications.requestPermission()
        needsHouseWalk = false
        houseWalkOffered = true
        dismiss()
    }
}
