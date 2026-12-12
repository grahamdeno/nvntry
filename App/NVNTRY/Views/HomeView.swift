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
    @State private var path = NavigationPath()
    @State private var showAdd = false
    @State private var showScan = false
    @State private var showWalk = false
    @State private var walkOnlyRecent = false
    @State private var showModel = false
    @State private var hasModel = ScanMapping.hasModel

    private var home: Place? { CurrentHome.pick(places, id: currentHomeID) }

    /// One task at a time: the soonest upkeep on anything still owned at this home, vehicles included.
    private var queue: [Upkeep] {
        upkeeps.filter { $0.isActive && $0.item?.home == home }.sorted { $0.nextDue < $1.nextDue }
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
            }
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
                // A home set up before the walk existed gets offered it once, so it has real work in it.
                if needsHouseWalk || (!houseWalkOffered && !queue.isEmpty) {
                    houseWalkOffered = true
                    showWalk = true
                }
            }
        }
    }

    @ViewBuilder
    private func content(fill: Bool) -> some View {
        VStack(spacing: 10) {
            if let home {
                DollhouseView(spaces: home.sortedSpaces) { path.append($0) }
                    .frame(minHeight: 150, maxHeight: fill ? .infinity : 280)
                    .overlay(alignment: .bottomTrailing) {
                        if !hasModel { scanButton.padding(8) }
                    }
                spaceStrip(home)
            } else {
                Spacer()
            }
            TaskCard(upkeep: queue.first, next: queue.dropFirst().first, total: queue.count)
                .padding(.horizontal, 10)
        }
        .padding(.top, 4)
        .padding(.bottom, 8)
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
                .background(Theme.labelGround, in: Capsule())
                .overlay(Capsule().strokeBorder(Theme.accent.opacity(0.6), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .foregroundStyle(Theme.accent)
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
                                .foregroundStyle(state == .ok ? Theme.secondary : state.textColor)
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

/// Today's one task, on raised slate with a thin gold edge so it reads as the most important thing.
/// Done appears only when something is actually due or close. "All upkeep" lives here too.
struct TaskCard: View {
    @Environment(\.modelContext) private var context
    let upkeep: Upkeep?
    let next: Upkeep?
    var total: Int = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let upkeep, upkeep.state() >= .soon {
                let state = upkeep.state()
                StatusPill(state: state, text: pillText(upkeep))
                Text(upkeep.title)
                    .font(.title2.bold())
                    .foregroundStyle(Theme.text)
                if let name = upkeep.item?.name {
                    Text(upkeep.detail.isEmpty ? name : "\(name) · \(upkeep.detail)")
                        .font(.subheadline)
                        .foregroundStyle(Theme.secondary)
                        .lineLimit(2)
                }
                ViewThatFits {
                    HStack(spacing: 10) { doneButton(upkeep); laterMenu(upkeep) }
                    VStack(spacing: 8) { doneButton(upkeep); laterMenu(upkeep) }
                }
                .padding(.top, 2)
            } else if let upkeep {
                StatusPill(state: .ok, text: "All caught up")
                Text("Nothing needs doing right now")
                    .font(.title3.bold())
                Text("Next: \(upkeep.title) · \(Schedule.dueText(nextDue: upkeep.nextDue))")
                    .font(.subheadline)
                    .foregroundStyle(Theme.secondary)
            } else {
                Text("Nothing scheduled yet")
                    .font(.title3.bold())
                Text("Scan your home or add things, and NVNTRY will tell you what each one needs.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.secondary)
            }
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
                        Text("All upkeep (\(total))")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Theme.accent)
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
        .background(Theme.labelGround, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .strokeBorder(Theme.accent.opacity(0.45), lineWidth: 1)
        )
    }

    private func doneButton(_ upkeep: Upkeep) -> some View {
        Button { Actions.markDone(upkeep, in: context) } label: {
            Text("Done").font(.headline).frame(maxWidth: .infinity, minHeight: 44)
        }
        .buttonStyle(.borderedProminent)
        .foregroundStyle(Theme.onAccent)
        .buttonBorderShape(.capsule)
    }

    private func laterMenu(_ upkeep: Upkeep) -> some View {
        Menu {
            Button("In 1 week") { Actions.postpone(upkeep, days: 7, in: context) }
            Button("In 1 month") { Actions.postpone(upkeep, days: 30, in: context) }
            Button("In 3 months") { Actions.postpone(upkeep, days: 91, in: context) }
        } label: {
            Text("Later").font(.headline).frame(maxWidth: .infinity, minHeight: 44)
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.capsule)
    }

    private func pillText(_ upkeep: Upkeep) -> String {
        let due = Schedule.dueText(nextDue: upkeep.nextDue)
        if let space = upkeep.item?.homeSpace?.name { return "\(due) · \(space)" }
        return due
    }
}
