import SwiftData
import SwiftUI

struct HomeView: View {
    @Query(sort: \Place.createdAt) private var places: [Place]
    @Query private var upkeeps: [Upkeep]
    @AppStorage("needsHouseWalk") private var needsHouseWalk = false
    @State private var path = NavigationPath()
    @State private var showAdd = false
    @State private var showScan = false
    @State private var showWalk = false
    @State private var walkOnlyRecent = false
    @State private var showModel = false
    @State private var hasModel = ScanMapping.hasModel

    private var home: Place? {
        places.first { $0.kindRaw == PlaceKind.home.rawValue } ?? places.first
    }

    /// One task at a time: the soonest upkeep on anything still owned.
    private var queue: [Upkeep] {
        upkeeps.filter { $0.isActive }.sorted { $0.nextDue < $1.nextDue }
    }

    private var dueCount: Int { queue.filter { $0.state() >= .due }.count }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if let home {
                        Text("\(home.sortedSpaces.count) spaces · \(home.thingCount) things")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(Theme.secondary)
                            .padding(.horizontal, 20)
                        DollhouseView(spaces: home.sortedSpaces) { path.append($0) }
                        if !hasModel {
                            scanPrompt
                        }
                        spaceStrip(home)
                        NavigationLink(value: Route.allUpkeep) {
                            HStack {
                                Text("All upkeep").font(.headline)
                                Spacer()
                                Text(dueCount == 0 ? "\(queue.count) scheduled" : "\(dueCount) due now")
                                    .foregroundStyle(dueCount == 0 ? Theme.secondary : Theme.dueText)
                                Image(systemName: "chevron.right").foregroundStyle(Theme.secondary)
                            }
                            .padding(16)
                            .frame(minHeight: 44)
                            .background(Theme.labelGround, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .padding(.horizontal, 16)
                    }
                }
                .padding(.bottom, 24)
            }
            .background(Theme.ground.ignoresSafeArea())
            .safeAreaInset(edge: .bottom) {
                TaskCard(upkeep: queue.first, next: queue.dropFirst().first)
                    .padding(.horizontal, 10)
                    .padding(.bottom, 6)
            }
            .navigationTitle("Home")
            .toolbar {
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
                if needsHouseWalk { showWalk = true }
            }
        }
    }

    private func afterScan() {
        hasModel = ScanMapping.hasModel
        // After a scan, walk the new things so each gets a real last-done date.
        if upkeeps.contains(where: { $0.isActive && ($0.item?.createdAt ?? .distantPast) > Date().addingTimeInterval(-900) }) {
            walkOnlyRecent = true
            showWalk = true
        }
    }

    private var scanPrompt: some View {
        Button { showScan = true } label: {
            HStack(spacing: 12) {
                Image(systemName: "camera.viewfinder").font(.title2)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Scan your home").font(.headline)
                    Text("Walk each room once. Your real floor plan replaces this drawing, and appliances are found for you.")
                        .font(.footnote)
                        .foregroundStyle(Theme.secondary)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
            }
            .padding(14)
            .background(Theme.labelGround, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 16)
    }

    private func spaceStrip(_ home: Place) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(home.sortedSpaces) { space in
                    NavigationLink(value: space) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(space.name)
                                .font(.headline)
                                .foregroundStyle(Theme.text)
                            let state = space.worstState()
                            StatusLabel(state: state, text: state == .ok ? "\(space.activeItems.count) things" : state.word)
                        }
                        .padding(12)
                        .frame(minWidth: 110, minHeight: 64, alignment: .leading)
                        .background(Theme.labelGround, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
        }
    }
}

enum Route: Hashable {
    case allUpkeep
}

/// Today's one task. Done appears only when something is actually due or close.
struct TaskCard: View {
    @Environment(\.modelContext) private var context
    let upkeep: Upkeep?
    let next: Upkeep?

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
                }
                ViewThatFits {
                    HStack(spacing: 10) { doneButton(upkeep); laterMenu(upkeep) }
                    VStack(spacing: 8) { doneButton(upkeep); laterMenu(upkeep) }
                }
                .padding(.top, 4)
                if let next {
                    Text("Then: \(next.title) · \(Schedule.dueText(nextDue: next.nextDue))")
                        .font(.footnote)
                        .foregroundStyle(Theme.secondary)
                        .frame(maxWidth: .infinity)
                }
            } else if let upkeep {
                StatusPill(state: .ok, text: "All caught up")
                Text("Nothing needs doing right now")
                    .font(.title3.bold())
                Text("Next: \(upkeep.title) · \(Schedule.dueText(nextDue: upkeep.nextDue))")
                    .font(.subheadline)
                    .foregroundStyle(Theme.secondary)
            } else {
                Text("Nothing scheduled yet")
                    .font(.title2.bold())
                Text("Scan your home or add things, and NVNTRY will tell you what each one needs.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.secondary)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 30, style: .continuous))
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
