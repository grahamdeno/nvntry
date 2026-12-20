import SwiftData
import SwiftUI
import UIKit
import UserNotifications

/// Native Settings sheet: appearance, reminders, homes, units, export, and about.
struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    @Query(sort: \Place.createdAt) private var places: [Place]
    @AppStorage(AppearancePreference.key) private var appearanceRaw = AppearancePreference.system.rawValue
    @AppStorage(DistanceUnit.key) private var distanceRaw = DistanceUnit.miles.rawValue
    @AppStorage(ReminderPreferences.enabledKey) private var remindersEnabled = ReminderPreferences.defaultEnabled
    @AppStorage(ReminderPreferences.soonDaysKey) private var soonDays = ReminderPreferences.defaultSoonDays
    @AppStorage(ReminderPreferences.hourKey) private var reminderHour = ReminderPreferences.defaultHour
    @AppStorage(ReminderPreferences.minuteKey) private var reminderMinute = ReminderPreferences.defaultMinute
    @AppStorage(CurrentHome.key) private var currentHomeID = ""

    @State private var reminderStatus: UNAuthorizationStatus = .notDetermined
    @State private var showAddHome = false
    @State private var renaming: Place?
    @State private var renameText = ""
    @State private var pendingDelete: Place?
    @State private var exportURLs: [URL] = []
    @State private var showExport = false
    @State private var exportFailed = false

    private var homes: [Place] { CurrentHome.homes(places) }
    private var appearance: Binding<AppearancePreference> {
        Binding(
            get: { AppearancePreference.resolved(appearanceRaw) },
            set: { appearanceRaw = $0.rawValue }
        )
    }
    private var distance: Binding<DistanceUnit> {
        Binding(
            get: { DistanceUnit.resolved(distanceRaw) },
            set: { distanceRaw = $0.rawValue }
        )
    }
    private var reminderTime: Binding<Date> {
        Binding(
            get: { ReminderPreferences.timeOfDay(hour: reminderHour, minute: reminderMinute) },
            set: { date in
                let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
                reminderHour = ReminderPreferences.clampedHour(parts.hour ?? ReminderPreferences.defaultHour)
                reminderMinute = ReminderPreferences.clampedMinute(parts.minute ?? ReminderPreferences.defaultMinute)
            }
        )
    }

    var body: some View {
        NavigationStack {
            Form {
                appearanceSection
                remindersSection
                homesSection
                unitsSection
                dataSection
                aboutSection
            }
            .themedList()
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .sheet(isPresented: $showAddHome) { AddHomeSheet() }
            .sheet(isPresented: $showExport) {
                ShareSheet(urls: exportURLs)
            }
            .alert("Rename home", isPresented: Binding(
                get: { renaming != nil },
                set: { if !$0 { renaming = nil } }
            )) {
                TextField("Name", text: $renameText)
                Button("Save") {
                    if let home = renaming {
                        Actions.renameHome(home, to: renameText, in: context)
                    }
                    renaming = nil
                }
                Button("Cancel", role: .cancel) { renaming = nil }
            }
            .confirmationDialog(
                pendingDelete.map { "Delete \($0.name)?" } ?? "Delete this home?",
                isPresented: Binding(
                    get: { pendingDelete != nil },
                    set: { if !$0 { pendingDelete = nil } }
                ),
                titleVisibility: .visible
            ) {
                Button("Delete home", role: .destructive) {
                    if let home = pendingDelete {
                        Actions.deleteHome(home, in: context)
                    }
                    pendingDelete = nil
                }
                Button("Cancel", role: .cancel) { pendingDelete = nil }
            } message: {
                Text("This removes the home, its spaces, things, vehicles, and work history. Export a CSV first if you want a copy.")
            }
            .alert("Couldn't export", isPresented: $exportFailed) {
                Button("OK", role: .cancel) { exportFailed = false }
            } message: {
                Text("NVNTRY couldn't write the CSV files. Try again.")
            }
            .task { await refreshReminderStatus() }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { Task { await refreshReminderStatus() } }
            }
            .onChange(of: remindersEnabled) { _, _ in reschedule() }
            .onChange(of: soonDays) { _, _ in reschedule() }
            .onChange(of: reminderHour) { _, _ in reschedule() }
            .onChange(of: reminderMinute) { _, _ in reschedule() }
        }
        .tint(Theme.accent)
        .preferredColorScheme(AppearancePreference.resolved(appearanceRaw).colorScheme)
    }

    private var appearanceSection: some View {
        Section {
            Picker("Appearance", selection: appearance) {
                ForEach(AppearancePreference.allCases) { option in
                    Text(option.label).tag(option)
                }
            }
            .pickerStyle(.segmented)
            .accessibilityLabel("Appearance")
        } header: {
            Text("Appearance")
        } footer: {
            Text("System follows the iPhone. Light and Dark stay on in every tab and sheet.")
        }
        .listRowBackground(Theme.labelGround)
    }

    private var remindersSection: some View {
        Section {
            LabeledContent("Notifications") {
                Text(reminderStatusLabel)
                    .foregroundStyle(Theme.secondary)
            }
            if reminderStatus == .notDetermined {
                Button("Turn on reminders") {
                    Notifications.requestPermission()
                    Task {
                        try? await Task.sleep(for: .milliseconds(400))
                        await refreshReminderStatus()
                        reschedule()
                    }
                }
                .frame(minHeight: 44)
            }
            if reminderStatus == .denied, let url = URL(string: UIApplication.openSettingsURLString) {
                Link("Turn them on in Settings", destination: url)
                    .frame(minHeight: 44)
            }
            Toggle("Due-date reminders", isOn: $remindersEnabled)
            Picker("Due soon", selection: $soonDays) {
                ForEach(ReminderPreferences.soonDayChoices, id: \.self) { days in
                    Text("\(days) days").tag(days).monospacedDigit()
                }
            }
            DatePicker("Reminder time", selection: reminderTime, displayedComponents: .hourAndMinute)
                .monospacedDigit()
        } header: {
            Text("Reminders")
        } footer: {
            Text("NVNTRY reminds you on this iPhone only. Due soon is how many days ahead a task is marked Soon. Reminders go out at the time you pick.")
        }
        .listRowBackground(Theme.labelGround)
    }

    private var homesSection: some View {
        Section {
            ForEach(homes) { home in
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(home.name).font(.body.weight(.medium))
                        Text(home.uid == CurrentHome.pick(places, id: currentHomeID)?.uid ? "Showing now" : " ")
                            .font(.footnote)
                            .foregroundStyle(Theme.secondary)
                    }
                    Spacer()
                    Button("Rename") {
                        renameText = home.name
                        renaming = home
                    }
                    .frame(minHeight: 44)
                    if homes.count > 1 {
                        Button("Delete", role: .destructive) { pendingDelete = home }
                            .frame(minHeight: 44)
                    }
                }
                .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                    if homes.count > 1 {
                        Button("Delete", role: .destructive) { pendingDelete = home }
                    }
                }
                .contextMenu {
                    Button("Rename") {
                        renameText = home.name
                        renaming = home
                    }
                    if homes.count > 1 {
                        Button("Delete", role: .destructive) { pendingDelete = home }
                    }
                }
            }
            Button("Add a home") { showAddHome = true }
                .frame(minHeight: 44)
        } header: {
            Text("Homes & units")
        } footer: {
            Text(homes.count > 1
                 ? "Rename a home, add another, or delete one you no longer need. At least one home stays."
                 : "Rename this home or add another. A home can be deleted only when more than one exists.")
        }
        .listRowBackground(Theme.labelGround)
    }

    private var unitsSection: some View {
        Section {
            Picker("Distance", selection: distance) {
                ForEach(DistanceUnit.allCases) { unit in
                    Text(unit.label).tag(unit)
                }
            }
            .pickerStyle(.segmented)
        } header: {
            Text("Distance")
        } footer: {
            Text("Vehicle odometer readings and service intervals use this unit. Saved numbers stay in miles, so existing records keep working.")
        }
        .listRowBackground(Theme.labelGround)
    }

    private var dataSection: some View {
        Section {
            Button("Export CSV") {
                do {
                    exportURLs = try CSVExport.write(context: context)
                    showExport = true
                } catch {
                    exportFailed = true
                }
            }
            .frame(minHeight: 44)
        } header: {
            Text("Data & backup")
        } footer: {
            Text("No account and no server. Your records are kept on this iPhone. Sync between your devices through iCloud is still being set up and may not work in test builds yet, so don't delete the app.")
        }
        .listRowBackground(Theme.labelGround)
    }

    private var aboutSection: some View {
        Section {
            LabeledContent("Version", value: AppVersion.marketing).monospacedDigit()
            LabeledContent("Build", value: AppVersion.build).monospacedDigit()
            Text("No account, no server — your records stay on your device and in your private iCloud.")
                .font(.subheadline)
                .foregroundStyle(Theme.secondary)
        } header: {
            Text("About")
        }
        .listRowBackground(Theme.labelGround)
    }

    private var reminderStatusLabel: String {
        switch reminderStatus {
        case .authorized, .provisional, .ephemeral: return "On"
        case .denied: return "Off in iOS Settings"
        case .notDetermined: return "Not asked yet"
        @unknown default: return "Unknown"
        }
    }

    private func refreshReminderStatus() async {
        reminderStatus = await Notifications.authorizationStatus()
    }

    private func reschedule() {
        Notifications.reschedule(context: context)
    }
}

/// Gear button for a tab toolbar. The word Settings is the VoiceOver name.
struct SettingsToolbarButton: View {
    @Binding var showSettings: Bool

    var body: some View {
        Button { showSettings = true } label: {
            Label("Settings", systemImage: "gearshape")
        }
        .accessibilityLabel("Settings")
    }
}

/// Presents the system share sheet so CSV export is one tap from Settings.
struct ShareSheet: UIViewControllerRepresentable {
    let urls: [URL]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: urls, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
