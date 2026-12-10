import SwiftData
import SwiftUI

struct ThingsView: View {
    @Query(sort: \Place.createdAt) private var places: [Place]
    @Query private var items: [Item]
    @State private var search = ""
    @State private var showAdd = false

    private var archived: [Item] {
        items.filter { $0.archivedAt != nil && $0.parent == nil }.sorted { $0.name < $1.name }
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(places.flatMap { $0.sortedSpaces }) { space in
                    let things = filtered(space.activeItems)
                    if !things.isEmpty {
                        Section(space.name) {
                            ForEach(things) { ItemRow(item: $0) }
                        }
                    }
                }
                let gone = filtered(archived)
                if !gone.isEmpty {
                    Section("Owned before") {
                        ForEach(gone) { ItemRow(item: $0) }
                    }
                }
            }
            .searchable(text: $search, prompt: "Search things")
            .navigationTitle("Things")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showAdd = true } label: { Label("Add", systemImage: "plus") }
                }
            }
            .sheet(isPresented: $showAdd) { AddSheet() }
            .navigationDestination(for: Item.self) { ThingDetailView(item: $0) }
            .navigationDestination(for: Space.self) { SpaceView(space: $0) }
        }
    }

    private func filtered(_ list: [Item]) -> [Item] {
        let query = search.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return list }
        return list.filter {
            $0.name.localizedCaseInsensitiveContains(query) ||
                $0.make.localizedCaseInsensitiveContains(query) ||
                $0.modelNumber.localizedCaseInsensitiveContains(query)
        }
    }
}

struct ItemRow: View {
    let item: Item

    var body: some View {
        NavigationLink(value: item) {
            VStack(alignment: .leading, spacing: 4) {
                Text(item.name).font(.body.weight(.medium))
                if item.archivedAt != nil {
                    Text("Owned before").font(.footnote).foregroundStyle(Theme.secondary)
                } else if let next = item.nextUpkeep {
                    StatusLabel(state: next.state(), text: "\(next.title) · \(Schedule.dueText(nextDue: next.nextDue))")
                } else {
                    Text("No upkeep set").font(.footnote).foregroundStyle(Theme.secondary)
                }
            }
            .padding(.vertical, 2)
        }
    }
}

struct SpaceView: View {
    @Environment(\.modelContext) private var context
    @Bindable var space: Space
    @State private var showAdd = false

    var body: some View {
        List {
            let tasks = space.activeUpkeeps.sorted { $0.nextDue < $1.nextDue }
            if let first = tasks.first, first.state() >= .soon {
                Section("Here now") {
                    ForEach(tasks.filter { $0.state() >= .soon }) { upkeep in
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(upkeep.title).font(.body.weight(.medium))
                                StatusLabel(state: upkeep.state(), text: Schedule.dueText(nextDue: upkeep.nextDue))
                            }
                            Spacer()
                            Button("Done") { Actions.markDone(upkeep, in: context) }
                                .buttonStyle(.bordered)
                        }
                    }
                }
            }
            Section("Things") {
                if space.activeItems.isEmpty {
                    Text("Nothing here yet.").foregroundStyle(Theme.secondary)
                }
                ForEach(space.activeItems) { ItemRow(item: $0) }
                Button("Add a thing here") { showAdd = true }
            }
            Section("Space") {
                TextField("Name", text: $space.name)
            }
        }
        .navigationTitle(space.name)
        .sheet(isPresented: $showAdd) { AddSheet(preselectedSpace: space) }
    }
}
