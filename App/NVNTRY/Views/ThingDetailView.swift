import PDFKit
import PhotosUI
import SwiftData
import SwiftUI
import UIKit
import UniformTypeIdentifiers
import VisionKit

struct ThingDetailView: View {
    @Environment(\.modelContext) private var context
    @Bindable var item: Item
    @State private var editingUpkeep: Upkeep?
    @State private var showEdit = false
    @State private var showLog = false
    @State private var showAddUpkeep = false
    @State private var showAddComponent = false
    @State private var componentName = ""
    @State private var copiedField: String?
    @State private var photoItem: PhotosPickerItem?
    @State private var importingPDF = false
    @State private var importKind: AttachmentKind = .receipt
    @State private var scanningDocument = false
    @State private var preview: Attachment?

    var body: some View {
        List {
            hero
            metricStrip
            lifespanSection
            upkeepSection
            specsSection
            photosSection
            if item.isVehicle { OdometerSection(vehicle: item) }
            if item.parent?.parent == nil { componentsSection }
            historySection
            archiveSection
        }
        .themedList()
        .navigationTitle(item.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Edit") { showEdit = true }
                    .fontWeight(.semibold)
            }
        }
        .onDisappear { Actions.save(context) }
        .sheet(isPresented: $showEdit) { ThingEditSheet(item: item) }
        .sheet(isPresented: $showLog) { LogWorkSheet(item: item) }
        .sheet(isPresented: $showAddUpkeep) { AddUpkeepSheet(item: item) }
        .sheet(item: $editingUpkeep) { EditUpkeepSheet(upkeep: $0) }
        .sheet(item: $preview) { AttachmentPreview(attachment: $0) }
        .fileImporter(isPresented: $importingPDF, allowedContentTypes: [.pdf], allowsMultipleSelection: false) { result in
            if case .success(let urls) = result, let url = urls.first {
                importFile(url, kind: importKind)
            }
        }
        .fullScreenCover(isPresented: $scanningDocument) {
            DocumentCamera { data, name in
                Actions.addAttachment(to: item, kind: importKind, filename: name, data: data, in: context)
            }
        }
        .onChange(of: photoItem) { _, new in
            Task { await importPhoto(new) }
        }
        .alert(item.parent == nil ? "Add a component" : "Add a part", isPresented: $showAddComponent) {
            TextField("Name", text: $componentName)
            Button("Add") {
                let name = componentName.trimmingCharacters(in: .whitespaces)
                if !name.isEmpty { Actions.addThing(name: name, category: "", to: nil, parent: item, in: context) }
                componentName = ""
            }
            Button("Cancel", role: .cancel) { componentName = "" }
        }
    }

    private var hero: some View {
        Section {
            HStack(alignment: .top, spacing: 14) {
                thumbnail
                VStack(alignment: .leading, spacing: 8) {
                    Text(item.name).font(.title2.bold()).foregroundStyle(Theme.text)
                    HStack(spacing: 8) {
                        if let space = item.homeSpace?.name ?? item.vehicleRoot?.name {
                            Text(space)
                                .font(.footnote.weight(.semibold))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(Theme.ground, in: Capsule())
                        }
                        if !item.make.isEmpty {
                            Text(item.make).font(.footnote).foregroundStyle(Theme.secondary)
                        }
                    }
                    HStack(spacing: 8) {
                        if !item.modelNumber.isEmpty {
                            copyPill(title: "Model", value: item.modelNumber)
                        }
                        if !item.serial.isEmpty {
                            copyPill(title: "Serial", value: item.serial)
                        }
                    }
                }
            }
            .padding(.vertical, 4)
        }
        .listRowBackground(Theme.labelGround)
    }

    @ViewBuilder
    private var thumbnail: some View {
        Group {
            if let data = item.photoAttachment?.data, let image = UIImage(data: data) {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                Image(systemName: item.isVehicle ? "car.fill" : "shippingbox.fill")
                    .font(.title2)
                    .foregroundStyle(Theme.accent)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Theme.ground)
            }
        }
        .frame(width: 64, height: 64)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .accessibilityHidden(true)
    }

    private func copyPill(title: String, value: String) -> some View {
        Button {
            UIPasteboard.general.string = value
            copiedField = title
            AppStatus.shared.selectionPulse += 1
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(1.4))
                if copiedField == title { copiedField = nil }
            }
        } label: {
            HStack(spacing: 4) {
                Text(copiedField == title ? "Copied" : "\(title) \(value)")
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
                Image(systemName: copiedField == title ? "checkmark" : "doc.on.doc")
                    .font(.caption2)
            }
            .padding(.horizontal, 10)
            .frame(minHeight: 32)
            .background(Theme.ground, in: Capsule())
        }
        .buttonStyle(.plain)
        .foregroundStyle(Theme.accent)
        .accessibilityLabel("Copy \(title.lowercased()) \(value)")
    }

    private var metricStrip: some View {
        Section {
            HStack(spacing: 8) {
                metric(title: "Next upkeep",
                       value: item.nextUpkeep.map { Schedule.dueText(nextDue: $0.nextDue) } ?? "None",
                       detail: item.nextUpkeep?.title ?? "Add upkeep")
                metric(title: "Total cost",
                       value: Money.text(item.totalCost),
                       detail: Cost.perYear(total: item.totalCost, ageYears: Cost.ageYears(since: item.purchaseDate)).map { "\(Money.text($0)) / yr" } ?? " ")
                metric(title: "Warranty",
                       value: warrantyValue,
                       detail: warrantyDetail)
            }
            .listRowInsets(EdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12))
        }
        .listRowBackground(Color.clear)
    }

    private func metric(title: String, value: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption.weight(.semibold)).foregroundStyle(Theme.secondary)
            Text(value).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.text).monospacedDigit().lineLimit(2)
            Text(detail).font(.caption2).foregroundStyle(Theme.secondary).lineLimit(2)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.labelGround, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private var warrantyValue: String {
        guard let end = item.warrantyEnd else { return "Not set" }
        return end >= Date() ? "Active" : "Ended"
    }

    private var warrantyDetail: String {
        guard let end = item.warrantyEnd else { return " " }
        return end.formatted(.dateTime.month(.abbreviated).day().year())
    }

    @ViewBuilder
    private var lifespanSection: some View {
        let age = Cost.ageYears(since: item.purchaseDate)
        if let fraction = Cost.lifeFraction(ageYears: age, expectedYears: item.expectedLifeYears), let age {
            Section("Lifespan") {
                LifespanBar(fraction: fraction, warrantyFraction: warrantyFraction)
                HStack {
                    Text("\(age.formatted(.number.precision(.fractionLength(0...1)))) of \(item.expectedLifeYears.formatted()) years")
                    Spacer()
                    if let end = item.warrantyEnd {
                        Text("Warranty ends \(end.formatted(.dateTime.month(.abbreviated).day().year()))")
                    }
                }
                .font(.footnote)
                .foregroundStyle(Theme.secondary)
                .monospacedDigit()
            }
            .listRowBackground(Theme.labelGround)
        }
    }

    private var upkeepSection: some View {
        Section("Upkeep") {
            ForEach(item.sortedUpkeeps) { upkeep in
                UpkeepRow(upkeep: upkeep, showsItem: false) { editingUpkeep = upkeep }
            }
            Button("Add upkeep") { showAddUpkeep = true }
                .foregroundStyle(Theme.accent)
            if !item.sortedUpkeeps.isEmpty {
                Text(Defaults.source).font(.caption).foregroundStyle(Theme.secondary)
            }
        }
        .listRowBackground(Theme.labelGround)
    }

    private var specsSection: some View {
        Section("Specs") {
            specRow("Make", item.make)
            specRow("Model", item.modelNumber)
            specRow("Serial", item.serial)
            LabeledContent("Purchased", value: item.purchaseDate.map { $0.formatted(date: .abbreviated, time: .omitted) } ?? "Not set")
                .monospacedDigit()
            LabeledContent("Price", value: item.purchasePrice == 0 ? "Not set" : Money.text(item.purchasePrice))
                .monospacedDigit()
            LabeledContent("Warranty", value: item.warrantyEnd.map { $0.formatted(date: .abbreviated, time: .omitted) } ?? "Not set")
                .monospacedDigit()
            if item.expectedLifeYears > 0 {
                LabeledContent("Expected life", value: "\(Int(item.expectedLifeYears)) years")
                    .monospacedDigit()
            }
            if !item.notes.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Notes").font(.footnote.weight(.semibold)).foregroundStyle(Theme.secondary)
                    Text(item.notes)
                }
            }
        }
        .listRowBackground(Theme.labelGround)
    }

    private func specRow(_ title: String, _ value: String) -> some View {
        LabeledContent(title, value: value.isEmpty ? "Not set" : value)
    }

    private var photosSection: some View {
        Section("Photos & manuals") {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
                    ForEach(item.sortedAttachments) { attachment in
                        Button { preview = attachment } label: {
                            attachmentTile(attachment)
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button("Delete", role: .destructive) {
                                Actions.deleteAttachment(attachment, in: context)
                            }
                        }
                    }
                    PhotosPicker(selection: $photoItem, matching: .images) {
                        addTile("Photo")
                    }
                    Menu {
                        Button("Scan a receipt") {
                            importKind = .receipt
                            if VNDocumentCameraViewController.isSupported { scanningDocument = true }
                            else { importingPDF = true }
                        }
                        Button("Import a receipt PDF") { importKind = .receipt; importingPDF = true }
                        Button("Scan a manual") {
                            importKind = .manual
                            if VNDocumentCameraViewController.isSupported { scanningDocument = true }
                            else { importingPDF = true }
                        }
                        Button("Import a manual PDF") { importKind = .manual; importingPDF = true }
                    } label: {
                        addTile("Add")
                    }
                }
                .padding(.vertical, 4)
            }
        }
        .listRowBackground(Theme.labelGround)
    }

    private func attachmentTile(_ attachment: Attachment) -> some View {
        VStack(spacing: 6) {
            Group {
                if attachment.isPDF {
                    Image(systemName: "doc.richtext").font(.title2).foregroundStyle(Theme.accent)
                } else if let data = attachment.data, let image = UIImage(data: data) {
                    Image(uiImage: image).resizable().scaledToFill()
                } else {
                    Image(systemName: "photo").foregroundStyle(Theme.secondary)
                }
            }
            .frame(width: 72, height: 72)
            .background(Theme.ground)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            Text(attachment.kind.rawValue.capitalized)
                .font(.caption2)
                .foregroundStyle(Theme.secondary)
        }
        .accessibilityLabel("\(attachment.kind.rawValue), \(attachment.filename)")
    }

    private func addTile(_ title: String) -> some View {
        VStack(spacing: 6) {
            Image(systemName: "plus")
                .font(.title3.weight(.semibold))
                .frame(width: 72, height: 72)
                .background(Theme.ground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            Text(title).font(.caption2)
        }
        .foregroundStyle(Theme.accent)
        .frame(minWidth: 72, minHeight: 44)
    }

    private var componentsSection: some View {
        Section(item.parent == nil ? "Components" : "Parts") {
            ForEach(item.activeChildren) { ItemRow(item: $0) }
            Button(item.parent == nil ? "Add a component" : "Add a part") { showAddComponent = true }
                .foregroundStyle(Theme.accent)
        }
        .listRowBackground(Theme.labelGround)
    }

    private var historySection: some View {
        Section("History") {
            if item.sortedLogs.isEmpty {
                Text("No work logged yet.").foregroundStyle(Theme.secondary)
            }
            ForEach(item.sortedLogs) { log in
                VStack(alignment: .leading, spacing: 2) {
                    HStack {
                        Text(log.title).font(.body.weight(.medium))
                        Spacer()
                        if log.cost > 0 {
                            Text(Money.text(log.cost))
                                .foregroundStyle(Theme.secondary)
                                .monospacedDigit()
                        }
                    }
                    Text(log.date.formatted(date: .abbreviated, time: .omitted))
                        .font(.footnote).foregroundStyle(Theme.secondary)
                        .monospacedDigit()
                    if !log.note.isEmpty { Text(log.note).font(.footnote) }
                }
            }
            .onDelete { offsets in
                let list = item.sortedLogs
                for index in offsets { Actions.deleteLog(list[index], in: context) }
            }
            Button("Log work") { showLog = true }
                .foregroundStyle(Theme.accent)
        }
        .listRowBackground(Theme.labelGround)
    }

    private var archiveSection: some View {
        Section {
            if item.archivedAt == nil {
                Button("Move to Owned before") { Actions.setArchived(item, true, in: context) }
            } else {
                Button("Bring back") { Actions.setArchived(item, false, in: context) }
            }
        } footer: {
            Text("Owned before keeps the history. Nothing is deleted.")
        }
        .listRowBackground(Theme.labelGround)
    }

    private var warrantyFraction: Double? {
        guard let start = item.purchaseDate, let end = item.warrantyEnd, item.expectedLifeYears > 0 else { return nil }
        return min(max(end.timeIntervalSince(start) / Cost.secondsPerYear / item.expectedLifeYears, 0), 1)
    }

    private func importPhoto(_ pickerItem: PhotosPickerItem?) async {
        guard let pickerItem, let data = try? await pickerItem.loadTransferable(type: Data.self) else { return }
        let jpeg = UIImage(data: data)?.jpegData(compressionQuality: 0.72) ?? data
        await MainActor.run {
            Actions.addAttachment(to: item, kind: .photo, filename: "Photo.jpg", data: jpeg, in: context)
            photoItem = nil
        }
    }

    private func importFile(_ url: URL, kind: AttachmentKind) {
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url) else { return }
        Actions.addAttachment(to: item, kind: kind, filename: url.lastPathComponent, data: data, in: context)
    }
}

struct LifespanBar: View {
    let fraction: Double
    let warrantyFraction: Double?

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.secondary.opacity(0.16))
                Capsule().fill(fraction >= 1 ? Theme.overdueText : Theme.accent)
                    .frame(width: geo.size.width * min(fraction, 1))
                if let warrantyFraction {
                    RoundedRectangle(cornerRadius: 1)
                        .fill(Theme.dueText)
                        .frame(width: 3, height: 20)
                        .offset(x: geo.size.width * warrantyFraction - 1.5)
                }
            }
        }
        .frame(height: 12)
        .padding(.vertical, 6)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(warrantyLabel)
    }

    private var warrantyLabel: String {
        var text = "Lifespan used: \(Int(min(fraction, 1.5) * 100)) percent"
        if warrantyFraction != nil { text += ". Warranty marker shown on the bar." }
        return text
    }
}

struct OptionalDateRow: View {
    let title: String
    @Binding var date: Date?

    var body: some View {
        Toggle(title, isOn: Binding(
            get: { date != nil },
            set: { on in date = on ? (date ?? Date()) : nil }
        ))
        if let current = date {
            DatePicker("Date", selection: Binding(get: { current }, set: { date = $0 }), displayedComponents: .date)
        }
    }
}

struct ThingEditSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Bindable var item: Item
    @State private var scanningLabel = false
    @State private var priceText = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name", text: $item.name)
                    if item.parent == nil, !item.isVehicle, let home = item.home {
                        Picker("Space", selection: Binding(
                            get: { item.space?.persistentModelID },
                            set: { id in item.space = home.sortedSpaces.first { $0.persistentModelID == id } }
                        )) {
                            ForEach(home.sortedSpaces) { Text($0.name).tag(Optional($0.persistentModelID)) }
                        }
                    }
                    if LabelScanner.isAvailable {
                        Button {
                            scanningLabel = true
                        } label: {
                            Label("Scan the label", systemImage: "text.viewfinder").frame(minHeight: 44)
                        }
                    }
                    TextField("Make", text: $item.make)
                    TextField("Model", text: $item.modelNumber)
                    TextField("Serial", text: $item.serial)
                    OptionalDateRow(title: "Purchase date", date: $item.purchaseDate)
                    LabeledContent("Price") {
                        TextField("Price", text: $priceText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .monospacedDigit()
                    }
                    OptionalDateRow(title: "Warranty end date", date: $item.warrantyEnd)
                    Stepper("Expected life: \(Int(item.expectedLifeYears)) years", value: $item.expectedLifeYears, in: 0...60, step: 1)
                    TextField("Notes", text: $item.notes, axis: .vertical)
                }
                .listRowBackground(Theme.labelGround)
            }
            .themedList()
            .navigationTitle("Edit")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        item.purchasePrice = parsePrice(priceText)
                        Actions.save(context)
                        dismiss()
                    }
                }
            }
            .sheet(isPresented: $scanningLabel) { LabelScanSheet(item: item) }
            .onAppear {
                priceText = item.purchasePrice == 0 ? "" : String(format: "%.2f", item.purchasePrice)
            }
        }
    }

    private func parsePrice(_ text: String) -> Double {
        let cleaned = text.replacingOccurrences(of: "[^0-9.]", with: "", options: .regularExpression)
        return Double(cleaned) ?? 0
    }
}

struct AttachmentPreview: View {
    @Environment(\.dismiss) private var dismiss
    let attachment: Attachment

    var body: some View {
        NavigationStack {
            Group {
                if attachment.isPDF, let data = attachment.data, let document = PDFDocument(data: data) {
                    PDFKitView(document: document)
                } else if let data = attachment.data, let image = UIImage(data: data) {
                    Image(uiImage: image).resizable().scaledToFit().padding()
                } else {
                    ContentUnavailableView("Can't open this file", systemImage: "doc")
                }
            }
            .background(Theme.ground.ignoresSafeArea())
            .navigationTitle(attachment.filename)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }
}

struct PDFKitView: UIViewRepresentable {
    let document: PDFDocument
    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.document = document
        return view
    }
    func updateUIView(_ uiView: PDFView, context: Context) { uiView.document = document }
}

struct DocumentCamera: UIViewControllerRepresentable {
    var onScan: (Data, String) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
        let controller = VNDocumentCameraViewController()
        controller.delegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ uiViewController: VNDocumentCameraViewController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    final class Coordinator: NSObject, VNDocumentCameraViewControllerDelegate {
        let parent: DocumentCamera
        init(parent: DocumentCamera) { self.parent = parent }

        func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) {
            parent.dismiss()
        }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFailWithError error: Error) {
            parent.dismiss()
        }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFinishWith scan: VNDocumentCameraScan) {
            let pdf = PDFDocument()
            for index in 0..<scan.pageCount {
                if let page = PDFPage(image: scan.imageOfPage(at: index)) {
                    pdf.insert(page, at: pdf.pageCount)
                }
            }
            if let data = pdf.dataRepresentation() {
                parent.onScan(data, "Scan.pdf")
            }
            parent.dismiss()
        }
    }
}
