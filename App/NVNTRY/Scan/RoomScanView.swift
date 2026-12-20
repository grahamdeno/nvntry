import ARKit
import QuickLook
import RoomPlan
import SwiftData
import SwiftUI

// MARK: - Drafts the person reviews before anything is saved

struct ScannedThing: Identifiable {
    let id = UUID()
    var name: String
    var category: String
    var include: Bool
}

struct ScannedRoom: Identifiable {
    let id = UUID()
    var name: String
    var rect: PlanRect?
    var things: [ScannedThing]
}

// MARK: - Capture

/// Runs one AR session across several rooms, so every room lands in the same coordinate space.
/// Not MainActor-isolated as a class: RoomCaptureViewDelegate inherits NSCoding, which must stay nonisolated.
final class RoomScanController: NSObject, ObservableObject, RoomCaptureViewDelegate {
    @Published var captured: [CapturedRoom] = []
    @Published var isCapturing = false
    @Published var isProcessing = false
    @Published var errorText: String?

    let arSession = ARSession()
    private(set) lazy var captureView: RoomCaptureView = {
        let view = RoomCaptureView(frame: .zero, arSession: arSession)
        view.delegate = self
        return view
    }()

    override init() {
        super.init()
    }

    // RoomCaptureViewDelegate inherits NSCoding; nothing here is ever archived.
    required init?(coder: NSCoder) { super.init() }
    nonisolated func encode(with coder: NSCoder) {}

    @MainActor
    func startRoom() {
        errorText = nil
        isCapturing = true
        captureView.captureSession.run(configuration: RoomCaptureSession.Configuration())
    }

    @MainActor
    func finishRoom() {
        isCapturing = false
        isProcessing = true
        captureView.captureSession.stop(pauseARSession: false)
    }

    @MainActor
    func endSession() {
        if isCapturing { captureView.captureSession.stop() }
        isCapturing = false
        arSession.pause()
    }

    nonisolated func captureView(shouldPresent roomDataForProcessing: CapturedRoomData, error: Error?) -> Bool {
        true
    }

    nonisolated func captureView(didPresent processedResult: CapturedRoom, error: Error?) {
        Task { @MainActor in
            self.isProcessing = false
            if let error {
                self.errorText = error.localizedDescription
                return
            }
            self.captured.append(processedResult)
            ScanStore.save(self.captured)
        }
    }
}

struct RoomCaptureRepresentable: UIViewRepresentable {
    let controller: RoomScanController
    func makeUIView(context: Context) -> RoomCaptureView { controller.captureView }
    func updateUIView(_ uiView: RoomCaptureView, context: Context) {}
}

// MARK: - Finished rooms are kept on disk until saved, so a long walk survives a crash or a cancel

enum ScanStore {
    static var url: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("ScanInProgress.json")
    }

    static func save(_ rooms: [CapturedRoom]) {
        guard let data = try? JSONEncoder().encode(rooms) else { return }
        try? data.write(to: url, options: .atomic)
    }

    static func load() -> [CapturedRoom] {
        guard let data = try? Data(contentsOf: url) else { return [] }
        return (try? JSONDecoder().decode([CapturedRoom].self, from: data)) ?? []
    }

    static func clear() { try? FileManager.default.removeItem(at: url) }
}

// MARK: - Turning captured rooms into drafts

enum ScanMapping {
    static let modelFileName = "HomeModel.usdz"

    static var modelURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent(modelFileName)
    }

    static var hasModel: Bool { FileManager.default.fileExists(atPath: modelURL.path) }

    static func suggestedName(for room: CapturedRoom, index: Int) -> String {
        guard let label = room.sections.first?.label else { return "Room \(index + 1)" }
        switch label {
        case .kitchen: return "Kitchen"
        case .bathroom: return "Bath"
        case .bedroom: return "Bedroom"
        case .livingRoom: return "Living"
        case .diningRoom: return "Dining"
        default: return "Room \(index + 1)"
        }
    }

    static func things(for category: CapturedRoom.Object.Category) -> [ScannedThing] {
        if category == .washerDryer {
            return [ScannedThing(name: "Washer", category: "Washer", include: true),
                    ScannedThing(name: "Dryer", category: "Dryer", include: true)]
        }
        return thing(for: category).map { [$0] } ?? []
    }

    static func thing(for category: CapturedRoom.Object.Category) -> ScannedThing? {
        switch category {
        case .refrigerator: return ScannedThing(name: "Refrigerator", category: "Refrigerator", include: true)
        case .dishwasher: return ScannedThing(name: "Dishwasher", category: "Dishwasher", include: true)
        case .stove, .oven: return ScannedThing(name: "Range and oven", category: "Range and oven", include: true)
        case .fireplace: return ScannedThing(name: "Fireplace", category: "Fireplace", include: true)
        case .toilet: return ScannedThing(name: "Toilet", category: "Toilet", include: true)
        case .bathtub: return ScannedThing(name: "Tub or shower", category: "Tub or shower", include: true)
        case .sink: return ScannedThing(name: "Sink", category: "Sink", include: false)
        case .television: return ScannedThing(name: "Television", category: "", include: false)
        case .sofa: return ScannedThing(name: "Sofa", category: "", include: false)
        case .bed: return ScannedThing(name: "Bed", category: "", include: false)
        default: return nil
        }
    }

    static func walls(of room: CapturedRoom) -> [WallSegment] {
        room.walls.map { wall in
            let t = wall.transform
            return WallSegment(centerX: Double(t.columns.3.x), centerZ: Double(t.columns.3.z),
                               dirX: Double(t.columns.0.x), dirZ: Double(t.columns.0.z),
                               width: Double(wall.dimensions.x))
        }
    }

    static func drafts(from rooms: [CapturedRoom]) -> [ScannedRoom] {
        let rects = ScanGeometry.footprints(rooms: rooms.map(walls))
        var nameCounts: [String: Int] = [:]
        return rooms.enumerated().map { index, room in
            var found: [ScannedThing] = []
            for object in room.objects {
                for thing in ScanMapping.things(for: object.category) where !found.contains(where: { $0.name == thing.name }) {
                    found.append(thing)
                }
            }
            // Two bedrooms become "Bedroom" and "Bedroom 2", so neither overwrites the other.
            let base = suggestedName(for: room, index: index)
            let count = (nameCounts[base] ?? 0) + 1
            nameCounts[base] = count
            let name = count == 1 ? base : "\(base) \(count)"
            return ScannedRoom(name: name, rect: rects[index], things: found)
        }
    }

    /// Saves a 3D model of the whole scan on this iPhone, for the 3D view.
    static func exportModel(_ rooms: [CapturedRoom]) async {
        guard !rooms.isEmpty else { return }
        do {
            let structure = try await StructureBuilder(options: [.beautifyObjects]).capturedStructure(from: rooms)
            try? FileManager.default.removeItem(at: modelURL)
            try structure.export(to: modelURL)
        } catch {
            // The floor plan still saves; only the 3D view is missing.
        }
    }
}

// MARK: - The scan flow

struct RoomScanView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query(sort: \Place.createdAt) private var places: [Place]
    @AppStorage(CurrentHome.key) private var currentHomeID = ""
    @StateObject private var controller = RoomScanController()
    @State private var drafts: [ScannedRoom]?
    @State private var saved: [CapturedRoom] = ScanStore.load()
    @State private var confirmCancel = false
    @State private var confirmStartOver = false
    @State private var scannedBefore = UserDefaults.standard.bool(forKey: "hasSavedScan")

    var body: some View {
        Group {
            if !RoomCaptureSession.isSupported {
                unsupported
            } else if let drafts {
                ScanReviewView(drafts: drafts, hasScannedBefore: scannedBefore) { reviewed, anotherFloor in
                    if let home = CurrentHome.pick(places, id: currentHomeID) {
                        Actions.applyScan(reviewed, anotherFloor: anotherFloor, to: home, in: context)
                    }
                    ScanStore.clear()
                    dismiss()
                } onDiscard: {
                    ScanStore.clear()
                    dismiss()
                }
            } else if !saved.isEmpty && controller.captured.isEmpty && !controller.isCapturing {
                resume
            } else {
                capture
            }
        }
    }

    private var unsupported: some View {
        NavigationStack {
            VStack(spacing: 16) {
                Image(systemName: "camera.metering.unknown").font(.largeTitle).foregroundStyle(Theme.secondary)
                Text("Room scanning needs an iPhone with LiDAR")
                    .font(.title3.bold()).multilineTextAlignment(.center)
                Text("That's the Pro models from iPhone 12 Pro on. You can still add spaces by hand with the + button.")
                    .multilineTextAlignment(.center).foregroundStyle(Theme.secondary)
                Button("Close") { dismiss() }.buttonStyle(.borderedProminent)
            .tint(Theme.accent)
            }
            .padding(32)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .themedScreen()
        }
    }

    private var resume: some View {
        NavigationStack {
            VStack(spacing: 16) {
                Text("You have \(saved.count) scanned room\(saved.count == 1 ? "" : "s") not saved yet")
                    .font(.title3.bold()).multilineTextAlignment(.center)
                Button {
                    drafts = ScanMapping.drafts(from: saved)
                    let rooms = saved
                    Task { await ScanMapping.exportModel(rooms) }
                } label: {
                    Text("Review and save them").font(.headline).frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.borderedProminent)
                .tint(Theme.accent)
                .foregroundStyle(Theme.onAccent)
                Button("Start a new scan") { confirmStartOver = true }
                    .frame(minHeight: 44)
                    .confirmationDialog("Delete the saved rooms?", isPresented: $confirmStartOver, titleVisibility: .visible) {
                        Button("Delete and start over", role: .destructive) {
                            ScanStore.clear()
                            saved = []
                        }
                    } message: {
                        Text("The \(saved.count) room\(saved.count == 1 ? "" : "s") you scanned will be gone.")
                    }
                Button("Close") { dismiss() }.frame(minHeight: 44)
            }
            .padding(32)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .themedScreen()
        }
    }

    private var capture: some View {
        ZStack(alignment: .bottom) {
            RoomCaptureRepresentable(controller: controller).ignoresSafeArea()
            VStack(spacing: 12) {
                if let error = controller.errorText {
                    Text(error).font(.footnote).padding(10)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
                }
                Text(statusText)
                    .font(.subheadline.weight(.semibold))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 14).padding(.vertical, 10)
                    .background(.regularMaterial, in: Capsule())
                HStack(spacing: 10) {
                    if controller.isCapturing {
                        Button { controller.finishRoom() } label: {
                            Text("Done with this room").font(.headline).frame(maxWidth: .infinity, minHeight: 44)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(Theme.accent)
                        .foregroundStyle(Theme.onAccent).buttonBorderShape(.capsule)
                    } else if !controller.isProcessing {
                        Button { controller.startRoom() } label: {
                            Text(controller.captured.isEmpty ? "Start scanning" : "Scan the next room")
                                .font(.headline).frame(maxWidth: .infinity, minHeight: 44)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(Theme.accent)
                        .foregroundStyle(Theme.onAccent).buttonBorderShape(.capsule)
                        if !controller.captured.isEmpty {
                            Button { finish() } label: {
                                Text("Finish").font(.headline).frame(maxWidth: .infinity, minHeight: 44)
                            }
                            .buttonStyle(.bordered).buttonBorderShape(.capsule)
                        }
                    }
                }
                Button {
                    if controller.captured.isEmpty { controller.endSession(); dismiss() } else { confirmCancel = true }
                } label: {
                    Text("Cancel").font(.headline).frame(minWidth: 120, minHeight: 44)
                }
                .buttonStyle(.bordered)
                .confirmationDialog("Stop scanning?", isPresented: $confirmCancel, titleVisibility: .visible) {
                    Button("Keep the rooms for later") { controller.endSession(); dismiss() }
                    Button("Delete this scan", role: .destructive) {
                        controller.endSession()
                        ScanStore.clear()
                        dismiss()
                    }
                } message: {
                    Text("Rooms you finished are kept on this iPhone until you save or delete them.")
                }
            }
            .padding(16)
        }
        .onDisappear { controller.endSession() }
    }

    private var statusText: String {
        if controller.isProcessing { return "Building the room…" }
        if controller.isCapturing { return "Walk the room slowly. Point at each wall, then the floor and appliances." }
        if controller.captured.isEmpty { return "Stand in a room, then tap Start scanning. Stay in one walk for the whole home so rooms line up." }
        return "\(controller.captured.count) room\(controller.captured.count == 1 ? "" : "s") scanned. Walk to the next room, or finish."
    }

    private func finish() {
        let rooms = controller.captured
        controller.endSession()
        drafts = ScanMapping.drafts(from: rooms)
        Task { await ScanMapping.exportModel(rooms) }
    }
}

struct ScanReviewView: View {
    @State var drafts: [ScannedRoom]
    let hasScannedBefore: Bool
    let onSave: ([ScannedRoom], Bool) -> Void
    let onDiscard: () -> Void
    @State private var anotherFloor = false
    @State private var confirmDiscard = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text("Name each room and pick what to add. Typical upkeep comes with each appliance. Nothing is saved until you tap Save.")
                        .font(.subheadline).foregroundStyle(Theme.secondary)
                    if hasScannedBefore {
                        Toggle("This is another floor", isOn: $anotherFloor)
                        Text(anotherFloor
                             ? "These rooms go beside the rooms already on the drawing."
                             : "These rooms replace the drawing. Things in rooms you didn't scan are kept.")
                            .font(.footnote).foregroundStyle(Theme.secondary)
                    }
                }
                .listRowBackground(Theme.labelGround)
                ForEach($drafts) { $room in
                    Section {
                        TextField("Room name", text: $room.name).font(.headline)
                        if room.rect == nil {
                            Text("No walls found, so this room won't show on the drawing.")
                                .font(.footnote).foregroundStyle(Theme.secondary)
                        }
                        if room.things.isEmpty {
                            Text("No appliances found here.").font(.footnote).foregroundStyle(Theme.secondary)
                        }
                        ForEach($room.things) { $thing in
                            Toggle(thing.name, isOn: $thing.include)
                        }
                    }
                    .listRowBackground(Theme.labelGround)
                }
            }
            .confirmationDialog("Delete this scan?", isPresented: $confirmDiscard, titleVisibility: .visible) {
                Button("Delete", role: .destructive) { onDiscard() }
            }
            .themedList()
            .navigationTitle("Your scan")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Discard") { confirmDiscard = true } }
                ToolbarItem(placement: .confirmationAction) { Button("Save") { onSave(drafts, anotherFloor) } }
            }
        }
    }
}

// MARK: - 3D view of the saved scan

struct HomeModelPreview: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> QLPreviewController {
        let controller = QLPreviewController()
        controller.dataSource = context.coordinator
        return controller
    }

    func updateUIViewController(_ controller: QLPreviewController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(url: url) }

    final class Coordinator: NSObject, QLPreviewControllerDataSource {
        let url: URL
        init(url: URL) { self.url = url }
        func numberOfPreviewItems(in controller: QLPreviewController) -> Int { 1 }
        func previewController(_ controller: QLPreviewController, previewItemAt index: Int) -> QLPreviewItem {
            url as NSURL
        }
    }
}
