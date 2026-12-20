import RoomPlan
import SwiftData
import SwiftUI

struct RootView: View {
    @Environment(\.modelContext) private var context
    @Query private var places: [Place]
    @ObservedObject private var status = AppStatus.shared
    @State private var waitedForCloud = FileManager.default.ubiquityIdentityToken == nil || AuditScenario.isActive
    @State private var costLog: WorkLog?

    var body: some View {
        Group {
            if places.isEmpty && !waitedForCloud {
                cloudWait
            } else if places.isEmpty {
                SetupView()
            } else {
                TabView {
                    Tab("Home", systemImage: "house") { HomeView() }
                    Tab("Things", systemImage: "shippingbox") { ThingsView() }
                    Tab("Vehicles", systemImage: "car") { VehiclesView() }
                    Tab("Records", systemImage: "doc.text") { RecordsView() }
                }
                .tint(Theme.platinum)
            }
        }
        .overlay(alignment: .bottom) { undoBanner }
        .sensoryFeedback(.success, trigger: status.successPulse)
        .sensoryFeedback(.selection, trigger: status.selectionPulse)
        .sheet(item: $costLog) { AddCostSheet(log: $0) }
        .alert("Couldn't save", isPresented: Binding(
            get: { status.errorMessage != nil },
            set: { if !$0 { status.errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) { status.errorMessage = nil }
        } message: {
            Text(status.errorMessage ?? "")
        }
        .task {
            Actions.upgradeOldData(in: context)
            Notifications.reschedule(context: context)
        }
    }

    /// Signed in to iCloud: give a home set up on another iPhone a moment to arrive, so we don't make a second one.
    private var cloudWait: some View {
        VStack(spacing: 16) {
            Image(systemName: "house").font(.system(size: 48, weight: .light)).foregroundStyle(Theme.accent)
            Text("NVNTRY").font(.title.weight(.semibold)).tracking(4)
            ProgressView().tint(Theme.platinum)
            Text("Looking in iCloud for your home…").font(.subheadline).foregroundStyle(Theme.secondary)
            Button("Set up a new home") { waitedForCloud = true }
                .frame(minHeight: 44)
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .themedScreen()
        .task {
            try? await Task.sleep(for: .seconds(6))
            waitedForCloud = true
        }
    }

    @ViewBuilder
    private var undoBanner: some View {
        if let offer = status.undo {
            HStack(spacing: 12) {
                Text(offer.message).font(.subheadline.weight(.medium)).lineLimit(2)
                Spacer(minLength: 8)
                if let log = status.lastLog {
                    Button("Add cost") {
                        costLog = log
                        status.undo = nil
                    }
                    .font(.headline)
                    .foregroundStyle(Theme.accent)
                    .frame(minWidth: 44, minHeight: 44)
                }
                Button("Undo") {
                    offer.perform()
                    status.undo = nil
                }
                .font(.headline)
                .foregroundStyle(Theme.platinum)
                .frame(minWidth: 44, minHeight: 44)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 6)
            .glassEffect(.regular, in: .capsule)
            .padding(.horizontal, 12)
            .padding(.bottom, 92)
            .transition(.move(edge: .bottom).combined(with: .opacity))
            .accessibilityElement(children: .contain)
        }
    }
}

/// First run, in under three minutes: name the home, tick the big things, then the house walk
/// asks when each was last done. A room scan can come right after, or any time from the + menu.
struct SetupView: View {
    @Environment(\.modelContext) private var context
    @AppStorage("needsHouseWalk") private var needsHouseWalk = false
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
                    Text("Tick what you have. Next, a quick house walk asks when each was last done, so your list starts with what actually needs doing.")
                        .font(.subheadline)
                        .foregroundStyle(Theme.secondary)
                    if RoomCaptureSession.isSupported {
                        Label("Your iPhone can scan rooms. After this, tap Scan your home on the home screen.", systemImage: "camera.viewfinder")
                            .font(.footnote)
                            .foregroundStyle(Theme.secondary)
                    }
                }
                .listRowBackground(Theme.labelGround)
                Section("Your home") {
                    TextField("Name", text: $name)
                    Picker("Type", selection: $isHouse) {
                        Text("House").tag(true)
                        Text("Apartment or condo").tag(false)
                    }
                    .pickerStyle(.segmented)
                }
                .listRowBackground(Theme.labelGround)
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
                .listRowBackground(Theme.labelGround)
                Section {
                    Button {
                        needsHouseWalk = true
                        Actions.makeHome(name: name, isHouse: isHouse,
                                         picked: choices.filter { picked.contains($0.name) }, in: context)
                    } label: {
                        Text("Start the house walk").font(.headline).frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.accent)
                    .foregroundStyle(Theme.onAccent)
                }
                .listRowBackground(Theme.labelGround)
            }
            .themedList()
            .navigationTitle("Let's draw your home")
        }
    }
}

struct RecordsView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @Query(sort: \WorkLog.date, order: .reverse) private var allLogs: [WorkLog]
    @Query private var allItems: [Item]
    @Query(sort: \Place.createdAt) private var places: [Place]
    @AppStorage(CurrentHome.key) private var currentHomeID = ""

    private var home: Place? { CurrentHome.pick(places, id: currentHomeID) }
    private var logs: [WorkLog] { allLogs.filter { $0.item?.home == home } }
    private var items: [Item] { allItems.filter { $0.home == home } }
    @State private var exportURLs: [URL] = []
    @State private var remindersAllowed = true

    private var spentThisYear: Double {
        let year = Calendar.current.component(.year, from: Date())
        return logs.filter { Calendar.current.component(.year, from: $0.date) == year }.reduce(0) { $0 + $1.cost }
    }

    var body: some View {
        NavigationStack {
            List {
                if !remindersAllowed {
                    Section {
                        Text("Reminders are off, so NVNTRY can't tell you when something is due.")
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            Link("Turn them on in Settings", destination: url).frame(minHeight: 44)
                        }
                    }
                    .listRowBackground(Theme.labelGround)
                }
                Section("Spent") {
                    LabeledContent("Upkeep this year", value: Money.text(spentThisYear))
                    LabeledContent("Upkeep all time", value: Money.text(logs.reduce(0) { $0 + $1.cost }))
                    LabeledContent("Purchases recorded", value: Money.text(items.reduce(0) { $0 + $1.purchasePrice }))
                }
                .listRowBackground(Theme.labelGround)
                Section("Work history") {
                    if logs.isEmpty {
                        ContentUnavailableView("No work logged yet", systemImage: "clock.arrow.circlepath",
                                               description: Text("Work you mark done shows up here."))
                    }
                    ForEach(logs.prefix(100)) { log in
                        VStack(alignment: .leading, spacing: 2) {
                            HStack {
                                Text(log.title).font(.body.weight(.medium))
                                Spacer()
                                if log.cost > 0 { Text(Money.text(log.cost)).foregroundStyle(Theme.secondary) }
                            }
                            Text([log.item?.name, log.date.formatted(date: .abbreviated, time: .omitted)]
                                .compactMap { $0 }.joined(separator: " · "))
                                .font(.footnote).foregroundStyle(Theme.secondary)
                        }
                    }
                    .onDelete { offsets in
                        let list = Array(logs.prefix(100))
                        for index in offsets { Actions.deleteLog(list[index], in: context) }
                    }
                }
                .listRowBackground(Theme.labelGround)
                Section {
                    Button("Prepare CSV export") { exportURLs = (try? CSVExport.write(context: context)) ?? [] }
                        .frame(minHeight: 44)
                    if !exportURLs.isEmpty {
                        ShareLink(items: exportURLs) { Label("Share the two CSV files", systemImage: "square.and.arrow.up") }
                            .frame(minHeight: 44)
                    }
                } header: {
                    Text("Your data")
                } footer: {
                    Text("No account and no server. Your records are kept on this iPhone. Sync between your devices through iCloud is still being set up and may not work in test builds yet, so don't delete the app.")
                }
                .listRowBackground(Theme.labelGround)
            }
            .themedList()
            .navigationTitle("Records")
            .toolbar { ToolbarItem(placement: .principal) { HomeSwitcher() } }
            .task { remindersAllowed = await Notifications.isAllowed() }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { Task { remindersAllowed = await Notifications.isAllowed() } }
            }
        }
    }
}
