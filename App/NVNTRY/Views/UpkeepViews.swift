import SwiftData
import SwiftUI

/// Every scheduled upkeep, grouped by how urgent it is. Tap to edit; Done is right there.
struct AllUpkeepView: View {
    @Query private var upkeeps: [Upkeep]
    @Query(sort: \Place.createdAt) private var places: [Place]
    @AppStorage(CurrentHome.key) private var currentHomeID = ""
    @Environment(\.dueSoonLeadDays) private var soonDays
    @State private var editing: Upkeep?

    private var home: Place? { CurrentHome.pick(places, id: currentHomeID) }
    private var active: [Upkeep] {
        let _ = soonDays
        return upkeeps.filter { $0.isActive && $0.item?.home == home }.sorted { $0.nextDue < $1.nextDue }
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
            Section {
                ForEach(list) { upkeep in
                    UpkeepRow(upkeep: upkeep) { editing = upkeep }
                }
            } header: {
                HStack {
                    Text(title)
                    Spacer()
                    Text("\(list.count)")
                        .monospacedDigit()
                        .foregroundStyle(Theme.secondary)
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
            Button {
                Actions.markDone(upkeep, in: context)
            } label: {
                Image(systemName: "checkmark")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(checkForeground)
                    .frame(width: 28, height: 28)
                    .background(checkFill, in: Circle())
                    .overlay(Circle().strokeBorder(checkStroke, lineWidth: 1.5))
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Done")
            .accessibilityHint("Marks \(upkeep.title) done")
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: true) {
            Button { Actions.markDone(upkeep, in: context) } label: { Label("Done", systemImage: "checkmark") }
                .tint(Theme.accent)
        }
        .swipeActions(edge: .leading, allowsFullSwipe: true) {
            Button { Actions.postpone(upkeep, days: 30, in: context) } label: { Label("Later", systemImage: "clock") }
                .tint(Theme.secondary)
        }
        .contextMenu {
            Button { Actions.markDone(upkeep, in: context) } label: { Label("Done", systemImage: "checkmark") }
            Button { Actions.postpone(upkeep, days: 7, in: context) } label: { Label("Later: 1 week", systemImage: "clock") }
            Button { Actions.postpone(upkeep, days: 30, in: context) } label: { Label("Later: 1 month", systemImage: "clock") }
            Button(action: onEdit) { Label("Edit", systemImage: "pencil") }
        }
    }

    private var urgent: Bool { upkeep.state() >= .soon }

    private var checkFill: Color { urgent ? Theme.accent.opacity(0.12) : Color.clear }
    private var checkStroke: Color { urgent ? Theme.accent : Theme.secondary.opacity(0.45) }
    private var checkForeground: Color { urgent ? Theme.accent : Theme.secondary }
}

struct EditUpkeepSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Bindable var upkeep: Upkeep
    @AppStorage(DistanceUnit.key) private var distanceRaw = DistanceUnit.miles.rawValue
    @State private var confirmDelete = false
    @State private var intervalDisplay: Double = 0
    @State private var lastDoneDisplay: Double = 0

    private var unit: DistanceUnit { DistanceUnit.resolved(distanceRaw) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("What needs doing", text: $upkeep.title)
                    Stepper("Every \(upkeep.intervalMonths) months", value: $upkeep.intervalMonths, in: 1...120)
                    if upkeep.item?.vehicleRoot != nil {
                        LabeledContent("Or every") {
                            TextField(unit.entryPrompt, value: $intervalDisplay, format: .number)
                                .keyboardType(.numberPad)
                                .multilineTextAlignment(.trailing)
                                .monospacedDigit()
                        }
                        LabeledContent("\(unit.entryPrompt) when last done") {
                            TextField(unit.entryPrompt, value: $lastDoneDisplay, format: .number)
                                .keyboardType(.numberPad)
                                .multilineTextAlignment(.trailing)
                                .monospacedDigit()
                        }
                    }
                    DatePicker("Last done", selection: $upkeep.lastDone, in: ...Date(), displayedComponents: .date)
                    TextField("Notes, like the filter size", text: $upkeep.detail, axis: .vertical)
                } footer: {
                    Text("Next due: \(upkeep.nextDue.formatted(date: .long, time: .omitted))")
                        .monospacedDigit()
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
                        if upkeep.item?.vehicleRoot != nil {
                            upkeep.intervalMiles = unit.miles(fromDisplay: intervalDisplay)
                            upkeep.lastDoneMiles = unit.miles(fromDisplay: lastDoneDisplay)
                        }
                        Actions.save(context)
                        dismiss()
                    }
                }
            }
            .onAppear {
                intervalDisplay = unit.displayValue(fromMiles: upkeep.intervalMiles)
                lastDoneDisplay = unit.displayValue(fromMiles: upkeep.lastDoneMiles)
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
    @State private var separateAnswers: [String: LastDoneAnswer] = [:]

    private var current: Item? {
        guard index < order.count else { return nil }
        return items.first { $0.persistentModelID == order[index] }
    }

    private var home: Place? { CurrentHome.pick(places, id: currentHomeID) }

    var body: some View {
        NavigationStack {
            ScrollView {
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
                            .textCase(.uppercase)
                        Text(item.name).font(.title.bold())
                        let upkeeps = item.sortedUpkeeps
                        if separately {
                            ForEach(upkeeps) { upkeep in
                                HStack {
                                    Text(upkeep.title).font(.body)
                                    Spacer()
                                    Menu {
                                        ForEach(LastDoneAnswer.allCases, id: \.self) { answer in
                                            Button(answer.label) {
                                                Actions.answer(upkeep, answer, in: context)
                                                separateAnswers[upkeep.uid] = answer
                                            }
                                        }
                                    } label: {
                                        HStack(spacing: 4) {
                                            if let chosen = separateAnswers[upkeep.uid] {
                                                Image(systemName: "checkmark")
                                                Text(chosen.label)
                                            } else {
                                                Text("Choose…")
                                            }
                                            Image(systemName: "chevron.down")
                                                .font(.caption.weight(.semibold))
                                        }
                                        .font(.subheadline.weight(.semibold))
                                        .padding(.horizontal, 12)
                                        .frame(minHeight: 44)
                                        .background(Theme.labelGround, in: Capsule())
                                    }
                                    .foregroundStyle(Theme.accent)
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
                            Text(question(for: upkeeps))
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
                                    .tint(Theme.accent)
                                    .buttonBorderShape(.roundedRectangle(radius: 14))
                                }
                            }
                            if upkeeps.count > 1 {
                                Button("Answer each task separately") { separately = true }
                                    .frame(minHeight: 44)
                                    .foregroundStyle(Theme.accent)
                            }
                            Text("Your answer sets the first due date. You can change it later.")
                                .font(.footnote)
                                .foregroundStyle(Theme.secondary)
                        }
                        if item.modelNumber.isEmpty, !item.isVehicle, LabelScanner.isAvailable {
                            Button {
                                scanningItem = item
                            } label: {
                                Label("Scan its label for model and serial", systemImage: "text.viewfinder")
                                    .frame(maxWidth: .infinity, minHeight: 44)
                            }
                            .foregroundStyle(Theme.accent)
                        }
                    } else {
                        Spacer(minLength: 40)
                        Image(systemName: "checkmark.circle.fill").font(.system(size: 56)).foregroundStyle(Theme.accent)
                            .frame(maxWidth: .infinity)
                        Text("That's the whole house").font(.largeTitle.bold())
                            .frame(maxWidth: .infinity)
                        Text("Home now shows what needs doing first. Anything you didn't know is on the list to check.")
                            .foregroundStyle(Theme.secondary)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity)
                        Button {
                            finish()
                        } label: {
                            Text("Show my home").font(.headline).frame(maxWidth: .infinity, minHeight: 50)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(Theme.accent)
                        .foregroundStyle(Theme.onAccent)
                    }
                }
                .padding(24)
            }
            .themedScreen()
            .navigationTitle("House walk")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if current != nil {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Finish later") { finish() }
                    }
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

    private func question(for upkeeps: [Upkeep]) -> String {
        if upkeeps.count == 1 {
            return Schedule.lastDoneQuestion(for: upkeeps[0].title)
        }
        return "When was it last looked after? (\(upkeeps.map { $0.title.lowercased() }.joined(separator: ", ")))"
    }

    private func next() {
        separately = false
        separateAnswers = [:]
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
