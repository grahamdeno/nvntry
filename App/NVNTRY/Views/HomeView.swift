import SwiftData
import SwiftUI

struct HomeView: View {
    @Query(sort: \Place.createdAt) private var places: [Place]
    @Query private var upkeeps: [Upkeep]
    @State private var showAdd = false

    private var home: Place? {
        places.first { $0.kindRaw == PlaceKind.home.rawValue } ?? places.first
    }

    /// One task at a time: the soonest upkeep on anything not in "Owned before".
    private var queue: [Upkeep] {
        upkeeps
            .filter { $0.item != nil && $0.item?.archivedAt == nil }
            .sorted { $0.nextDue < $1.nextDue }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if let home {
                        Text("\(home.sortedSpaces.count) spaces · \(home.thingCount) things")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(Theme.secondary)
                            .padding(.horizontal, 20)
                        DollhouseView(spaces: home.sortedSpaces)
                        Text("Pinch to zoom · Tap a space below")
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(Theme.secondary)
                            .frame(maxWidth: .infinity)
                        spaceStrip(home)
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
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showAdd = true } label: { Label("Add", systemImage: "plus") }
                }
            }
            .sheet(isPresented: $showAdd) { AddSheet() }
            .navigationDestination(for: Space.self) { SpaceView(space: $0) }
            .navigationDestination(for: Item.self) { ThingDetailView(item: $0) }
        }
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

/// Today's one task, with Done and Later. Every action is a labeled button.
struct TaskCard: View {
    @Environment(\.modelContext) private var context
    let upkeep: Upkeep?
    let next: Upkeep?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let upkeep {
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
                HStack(spacing: 10) {
                    Button { Actions.markDone(upkeep, in: context) } label: {
                        Text("Done").font(.headline).frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.capsule)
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
                .padding(.top, 4)
                if let next {
                    Text("Then: \(next.title), \(Schedule.dueText(nextDue: next.nextDue).lowercased())")
                        .font(.footnote)
                        .foregroundStyle(Theme.secondary)
                        .frame(maxWidth: .infinity)
                }
            } else {
                Text("Nothing due")
                    .font(.title2.bold())
                Text("Add things and NVNTRY will tell you what each one needs.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.secondary)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 30, style: .continuous))
    }

    private func pillText(_ upkeep: Upkeep) -> String {
        let due = Schedule.dueText(nextDue: upkeep.nextDue)
        if let space = upkeep.item?.homeSpace?.name { return "\(due) · \(space)" }
        return due
    }
}
