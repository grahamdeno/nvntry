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

/// The first house walk: one quick question per upkeep, so day one has real work in it.
/// "I don't know" puts it on today's list to check.
struct HouseWalkView: View {
    /// After a scan, only things added in the last few minutes are asked about.
    var onlyRecent = false
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @AppStorage("needsHouseWalk") private var needsHouseWalk = false
    @Query private var upkeeps: [Upkeep]
    @Query(sort: \Place.createdAt) private var places: [Place]
    @AppStorage(CurrentHome.key) private var currentHomeID = ""
    @State private var order: [PersistentIdentifier] = []
    @State private var index = 0
    @State private var scanningItem: Item?

    private var current: Upkeep? {
        guard index < order.count else { return nil }
        return upkeeps.first { $0.persistentModelID == order[index] }
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 18) {
                if let upkeep = current {
                    ProgressView(value: Double(index), total: Double(max(order.count, 1)))
                        .accessibilityLabel("\(index + 1) of \(order.count)")
                    Text("\(index + 1) of \(order.count)")
                        .font(.footnote.weight(.semibold)).foregroundStyle(Theme.secondary)
                    if let item = upkeep.item {
                        Text([item.homeSpace?.name, item.name].compactMap { $0 }.joined(separator: " · "))
                            .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.secondary)
                    }
                    Text(upkeep.title).font(.title.bold())
                    Text("Usually every \(upkeep.intervalMonths) month\(upkeep.intervalMonths == 1 ? "" : "s"). When was it last done?")
                        .font(.body).foregroundStyle(Theme.secondary)
                    VStack(spacing: 10) {
                        ForEach(LastDoneAnswer.allCases, id: \.self) { answer in
                            Button {
                                Actions.answer(upkeep, answer, in: context)
                                advance()
                            } label: {
                                Text(answer.label).font(.headline).frame(maxWidth: .infinity, minHeight: 50)
                            }
                            .buttonStyle(.bordered)
                            .buttonBorderShape(.roundedRectangle(radius: 14))
                        }
                    }
                    if let item = upkeep.item, item.modelNumber.isEmpty, LabelScanner.isAvailable {
                        Button {
                            scanningItem = item
                        } label: {
                            Label("Scan its label for model and serial", systemImage: "text.viewfinder")
                                .frame(maxWidth: .infinity, minHeight: 44)
                        }
                    }
                    Spacer()
                } else {
                    Spacer()
                    Image(systemName: "checkmark.circle.fill").font(.system(size: 56)).foregroundStyle(Theme.accent)
                    Text("Walk done").font(.largeTitle.bold())
                    Text("Your home screen now shows what needs doing first. Anything you didn't know is on the list to check.")
                        .foregroundStyle(Theme.secondary)
                    Button {
                        needsHouseWalk = false
                        dismiss()
                    } label: {
                        Text("See my list").font(.headline).frame(maxWidth: .infinity, minHeight: 50)
                    }
                    .buttonStyle(.borderedProminent)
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
                    Button("Finish later") {
                        needsHouseWalk = false
                        dismiss()
                    }
                }
                if current != nil {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Skip") { advance() }
                    }
                }
            }
            .sheet(item: $scanningItem) { LabelScanSheet(item: $0) }
            .onAppear {
                if order.isEmpty {
                    let cutoff = Date().addingTimeInterval(-900)
                    let home = CurrentHome.pick(places, id: currentHomeID)
                    order = upkeeps
                        .filter { $0.isActive && $0.item?.home == home && (!onlyRecent || ($0.item?.createdAt ?? .distantPast) > cutoff) }
                        .sorted {
                            ($0.item?.homeSpace?.sortIndex ?? 0, $0.item?.name ?? "", $0.title) <
                                ($1.item?.homeSpace?.sortIndex ?? 0, $1.item?.name ?? "", $1.title)
                        }
                        .map { $0.persistentModelID }
                }
            }
        }
    }

    private func advance() {
        index += 1
        if index >= order.count { needsHouseWalk = false }
    }
}
