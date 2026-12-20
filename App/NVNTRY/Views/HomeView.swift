import SwiftData
import SwiftUI

/// The home screen fits on one screen: the house drawing takes whatever height is left over.
/// Only at the largest accessibility text sizes does it scroll, so text never clips.
struct HomeView: View {
    @Query(sort: \Place.createdAt) private var places: [Place]
    @Query private var upkeeps: [Upkeep]
    @AppStorage("needsHouseWalk") private var needsHouseWalk = false
    @AppStorage("houseWalkOffered") private var houseWalkOffered = false
    @AppStorage(CurrentHome.key) private var currentHomeID = ""
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.dueSoonLeadDays) private var soonDays
    @State private var path = NavigationPath()
    @State private var showAdd = false
    @State private var showSettings = false
    @State private var showScan = false
    @State private var showWalk = false
    @State private var walkOnlyRecent = false
    @State private var showModel = false
    @State private var hasModel = ScanMapping.hasModel

    private var home: Place? { CurrentHome.pick(places, id: currentHomeID) }

    /// One task at a time: the soonest upkeep on anything still owned at this home, vehicles included.
    private var queue: [Upkeep] {
        let _ = soonDays
        return upkeeps.filter { $0.isActive && $0.item?.home == home }.sorted { $0.nextDue < $1.nextDue }
    }

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                if typeSize.isAccessibilitySize {
                    ScrollView { content(fill: false) }
                } else {
                    content(fill: true)
                }
            }
            .background(Theme.ground.ignoresSafeArea())
            .navigationTitle(home?.name ?? "Home")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) { HomeSwitcher() }
                if hasModel {
                    ToolbarItem(placement: .topBarLeading) {
                        Button { showModel = true } label: { Label("3D model", systemImage: "cube") }
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button { showAdd = true } label: { Label("Add a thing or space", systemImage: "plus") }
                        Button { showScan = true } label: { Label("Scan your home", systemImage: "camera.viewfinder") }
                        Button { showWalk = true } label: { Label("House walk", systemImage: "figure.walk") }
                    } label: {
                        Label("Add", systemImage: "plus")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    SettingsToolbarButton(showSettings: $showSettings)
                }
            }
            .sheet(isPresented: $showSettings) { SettingsView() }
            .sheet(isPresented: $showAdd) { AddSheet() }
            .sheet(isPresented: $showModel) {
                NavigationStack {
                    HomeModelPreview(url: ScanMapping.modelURL)
                        .ignoresSafeArea()
                        .navigationTitle("Your home in 3D")
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { showModel = false } } }
                }
            }
            .fullScreenCover(isPresented: $showScan, onDismiss: afterScan) { RoomScanView() }
            .fullScreenCover(isPresented: $showWalk, onDismiss: { walkOnlyRecent = false }) {
                HouseWalkView(onlyRecent: walkOnlyRecent)
            }
            .navigationDestination(for: Space.self) { SpaceView(space: $0) }
            .navigationDestination(for: Item.self) { ThingDetailView(item: $0) }
            .navigationDestination(for: Route.self) { route in
                switch route {
                case .allUpkeep: AllUpkeepView()
                }
            }
            .onAppear {
                hasModel = ScanMapping.hasModel
            }
        }
    }

    @ViewBuilder
    private func content(fill: Bool) -> some View {
        VStack(spacing: 10) {
            if let home {
                DollhouseView(spaces: home.sortedSpaces, highlight: highlightedRoom) { path.append($0) }
                    .frame(minHeight: 150, maxHeight: fill ? .infinity : 280)
                    .padding(.bottom, hasModel ? 0 : 52)
                    .overlay(alignment: .bottomTrailing) {
                        if !hasModel { scanButton.padding(.trailing, 8).padding(.bottom, 4) }
                    }
                spaceStrip(home)
            } else {
                Spacer()
            }
            if walkOffer {
                WalkOfferCard {
                    houseWalkOffered = true
                    showWalk = true
                } onLater: {
                    houseWalkOffered = true
                    needsHouseWalk = false
                }
                .padding(.horizontal, 10)
            }
            TaskCard(upkeep: queue.first, next: queue.dropFirst().first, total: queue.count, home: home)
                .padding(.horizontal, 10)
        }
        .padding(.top, 4)
        .padding(.bottom, 8)
    }

    /// The walk is offered with a card, never opened by surprise.
    private var walkOffer: Bool { (needsHouseWalk || !houseWalkOffered) && !queue.isEmpty }

    /// The room holding today's task, lifted on the drawing when the task is due or close.
    private var highlightedRoom: Space? {
        guard let first = queue.first, first.state() >= .soon else { return nil }
        return first.item?.homeSpace
    }

    private func afterScan() {
        hasModel = ScanMapping.hasModel
        // After a scan, walk the new things so each gets a real last-done date.
        if upkeeps.contains(where: { $0.isActive && ($0.item?.createdAt ?? .distantPast) > Date().addingTimeInterval(-900) }) {
            walkOnlyRecent = true
            showWalk = true
        }
    }

    private var scanButton: some View {
        Button { showScan = true } label: {
            Label("Scan your home", systemImage: "camera.viewfinder")
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, 14)
                .frame(minHeight: 44)
        }
        .buttonStyle(.plain)
        .foregroundStyle(Theme.accent)
        .glassEffect(.regular.interactive(), in: .capsule)
        .accessibilityHint("Walk each room once and your real floor plan replaces this drawing")
    }

    private func spaceStrip(_ home: Place) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(home.sortedSpaces) { space in
                    let state = space.worstState()
                    NavigationLink(value: space) {
                        HStack(spacing: 6) {
                            Image(systemName: state.symbol)
                                .imageScale(.small)
                                .foregroundStyle(state.iconColor)
                            Text(space.name)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Theme.text)
                        }
                        .padding(.horizontal, 14)
                        .frame(minHeight: 44)
                        .background(state == .ok ? Theme.labelGround : state.pillColor, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(space.name), \(state.word)")
                    .contextMenu {
                        Button { path.append(space) } label: { Label("Open \(space.name)", systemImage: "arrow.right.circle") }
                        Button { showScan = true } label: { Label("Rescan", systemImage: "camera.viewfinder") }
                    }
                }
            }
            .padding(.horizontal, 16)
        }
        .scrollClipDisabled()
    }
}

enum Route: Hashable {
    case allUpkeep
}

/// Offers the house walk once, as a card on Home, instead of opening it by surprise.
struct WalkOfferCard: View {
    let onStart: () -> Void
    let onLater: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "figure.walk").font(.title2).foregroundStyle(Theme.accent)
            VStack(alignment: .leading, spacing: 6) {
                Text("Walk your home").font(.headline)
                Text("A few quick questions, one per thing, put what actually needs doing on your list.")
                    .font(.subheadline).foregroundStyle(Theme.secondary)
                HStack(spacing: 10) {
                    Button(action: onStart) {
                        Text("Start").font(.headline).frame(minWidth: 90, minHeight: 44)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.accent)
                    .foregroundStyle(Theme.onAccent)
                    .buttonBorderShape(.capsule)
                    Button("Not now", action: onLater).frame(minHeight: 44)
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassEffect(.regular, in: .rect(cornerRadius: 24))
    }
}

/// Today's one task, on glass over the house. Done is a moment: a check draws, a haptic plays, the
/// room settles, and the next task slides in. When nothing is due, it shows one true thing about the home.
struct TaskCard: View {
    @Environment(\.modelContext) private var context
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    let upkeep: Upkeep?
    let next: Upkeep?
    var total: Int = 0
    var home: Place? = nil
    @State private var finishing = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Group {
                if let upkeep, upkeep.state() >= .soon {
                    dueContent(upkeep)
                } else if let upkeep {
                    StatusPill(state: .ok, text: "All caught up")
                    Text("Your home is in good shape")
                        .font(.title3.bold())
                    Text(Almanac.line(for: home, next: upkeep))
                        .font(.subheadline)
                        .foregroundStyle(Theme.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    Text("Nothing scheduled yet")
                        .font(.title3.bold())
                    Text("Scan your home or add things, and NVNTRY will tell you what each one needs.")
                        .font(.subheadline)
                        .foregroundStyle(Theme.secondary)
                }
            }
            .id(upkeep?.persistentModelID)
            .transition(reduceMotion ? .opacity : .asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                                               removal: .move(edge: .leading).combined(with: .opacity)))
            if total > 0 {
                Divider().overlay(Theme.secondary.opacity(0.3))
                NavigationLink(value: Route.allUpkeep) {
                    HStack {
                        if let next, let upkeep, upkeep.state() >= .soon {
                            Text("Then: \(next.title)")
                                .font(.footnote)
                                .foregroundStyle(Theme.secondary)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 8)
                        Text("All upkeep · \(total)")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Theme.accent)
                            .monospacedDigit()
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(Theme.accent)
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 16)
        .padding(.bottom, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassEffect(.regular, in: .rect(cornerRadius: 28))
        .overlay {
            if finishing {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 64, weight: .semibold))
                    .foregroundStyle(Theme.accent)
                    .symbolEffect(.bounce, value: finishing)
                    .transition(.scale.combined(with: .opacity))
                    .accessibilityHidden(true)
            }
        }
        .animation(reduceMotion ? nil : .spring(duration: 0.45, bounce: 0.25), value: upkeep?.persistentModelID)
        .animation(reduceMotion ? nil : .spring(duration: 0.3), value: finishing)
    }

    @ViewBuilder
    private func dueContent(_ upkeep: Upkeep) -> some View {
        let state = upkeep.state()
        VStack(alignment: .leading, spacing: 8) {
            StatusPill(state: state, text: pillText(upkeep))
            if let item = upkeep.item {
                NavigationLink(value: item) {
                    taskHeader(upkeep)
                }
                .buttonStyle(.plain)
            } else {
                taskHeader(upkeep)
            }
            actionRow(upkeep)
        }
        .opacity(finishing ? 0.08 : 1)
    }

    private func taskHeader(_ upkeep: Upkeep) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Text(upkeep.title)
                    .font(.title2.bold())
                    .foregroundStyle(Theme.text)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 8)
                if upkeep.item != nil {
                    Image(systemName: "chevron.right")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Theme.secondary)
                }
            }
            if let name = upkeep.item?.name {
                Text(upkeep.detail.isEmpty ? name : "\(name) · \(upkeep.detail)")
                    .font(.subheadline)
                    .foregroundStyle(Theme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityHint("Opens this thing")
    }

    @ViewBuilder
    private func actionRow(_ upkeep: Upkeep) -> some View {
        if typeSize.isAccessibilitySize {
            VStack(spacing: 8) {
                doneButton(upkeep)
                laterMenu(upkeep)
            }
            .padding(.top, 2)
        } else {
            HStack(spacing: 10) {
                doneButton(upkeep)
                laterMenu(upkeep)
            }
            .padding(.top, 2)
        }
    }

    private func doneButton(_ upkeep: Upkeep) -> some View {
        Button {
            finishing = true
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(reduceMotion ? 150 : 550))
                Actions.markDone(upkeep, in: context)
                finishing = false
            }
        } label: {
            Text("Done").font(.headline).frame(maxWidth: .infinity, minHeight: 44)
        }
        .buttonStyle(.borderedProminent)
        .tint(Theme.accent)
        .foregroundStyle(Theme.onAccent)
        .buttonBorderShape(.capsule)
        .disabled(finishing)
    }

    private func laterMenu(_ upkeep: Upkeep) -> some View {
        Menu {
            Button("In 1 week") { Actions.postpone(upkeep, days: 7, in: context) }
            Button("In 1 month") { Actions.postpone(upkeep, days: 30, in: context) }
            Button("In 3 months") { Actions.postpone(upkeep, days: 91, in: context) }
            Button("In 6 months") { Actions.postpone(upkeep, days: 182, in: context) }
        } label: {
            Text("Later").font(.headline).frame(maxWidth: .infinity, minHeight: 44)
        }
        .buttonStyle(.bordered)
        .tint(Theme.secondary)
        .buttonBorderShape(.capsule)
    }

    private func pillText(_ upkeep: Upkeep) -> String {
        let due = Schedule.dueText(nextDue: upkeep.nextDue)
        if let space = upkeep.item?.homeSpace?.name ?? upkeep.item?.vehicleRoot?.name { return "\(due) · \(space)" }
        return due
    }
}

/// One true, useful fact about the home for the "all caught up" card. Changes by the day.
enum Almanac {
    @MainActor
    static func line(for home: Place?, next: Upkeep, now: Date = Date()) -> String {
        var facts: [String] = ["Next: \(next.title) · \(Schedule.dueText(nextDue: next.nextDue, now: now))"]
        guard let home else { return facts[0] }
        let things = home.sortedSpaces.flatMap { $0.activeItems } + home.activeVehicles
        // The thing closest to the end of its expected life.
        let aging = things.compactMap { item -> (Item, Double, Double)? in
            guard let age = Cost.ageYears(since: item.purchaseDate, now: now), item.expectedLifeYears > 0 else { return nil }
            return (item, age, item.expectedLifeYears)
        }.max { $0.1 / $0.2 < $1.1 / $1.2 }
        if let aging {
            facts.append("\(aging.0.name): \(Int(aging.1.rounded())) of \(Int(aging.2)) years")
        }
        // A warranty ending in the next 90 days.
        if let ending = things.compactMap({ item -> (Item, Date)? in
            guard let end = item.warrantyEnd, end > now, end.timeIntervalSince(now) < 90 * 86_400 else { return nil }
            return (item, end)
        }).min(by: { $0.1 < $1.1 }) {
            facts.append("\(ending.0.name) warranty ends \(ending.1.formatted(.dateTime.month(.wide).day()))")
        }
        let year = Calendar.current.component(.year, from: now)
        let spent = things.flatMap { $0.sortedLogs }
            .filter { Calendar.current.component(.year, from: $0.date) == year }
            .reduce(0) { $0 + $1.cost }
        if spent > 0 { facts.append("Upkeep this year: \(Money.text(spent))") }
        facts.append("\(things.count) things looked after in \(home.sortedSpaces.count) spaces")
        let day = Calendar.current.ordinality(of: .day, in: .year, for: now) ?? 0
        return facts[day % facts.count]
    }
}
