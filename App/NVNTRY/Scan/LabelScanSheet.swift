import SwiftData
import SwiftUI
import VisionKit

/// Reads a data plate with the camera, on the phone. The person taps the text that is the make,
/// model or serial; nothing is saved until they tap Save. Label text is data, never instructions.
enum LabelScanner {
    static var isAvailable: Bool {
        DataScannerViewController.isSupported && DataScannerViewController.isAvailable
    }

    /// A best guess at which field a piece of label text belongs to.
    static func guessField(for text: String) -> LabelField? {
        let upper = text.uppercased()
        if upper.contains("SERIAL") || upper.hasPrefix("S/N") || upper.hasPrefix("SN") { return .serial }
        if upper.contains("MODEL") || upper.hasPrefix("M/N") || upper.hasPrefix("MOD") { return .model }
        return nil
    }

    /// Drops a leading "Model No." or "Serial:" so only the value is kept.
    static func cleanValue(_ text: String) -> String {
        let pattern = #"^\s*(model|serial|mod|ser|s/n|m/n|sn|no\.?|number|#|:|\.|\s)+\s*"#
        let cleaned = text.replacingOccurrences(of: pattern, with: "", options: [.regularExpression, .caseInsensitive])
        return cleaned.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

enum LabelField: String, CaseIterable, Identifiable {
    case make = "Make"
    case model = "Model"
    case serial = "Serial"
    var id: String { rawValue }
}

struct LabelScanSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Bindable var item: Item

    @State private var target: LabelField = .model
    @State private var make = ""
    @State private var model = ""
    @State private var serial = ""

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                LabelScannerRepresentable { text in take(text) }
                    .frame(maxHeight: .infinity)
                    .overlay(alignment: .top) {
                        Text("Point at the label, then tap the text for the field below.")
                            .font(.footnote.weight(.semibold))
                            .padding(10)
                            .background(.regularMaterial, in: Capsule())
                            .padding(.top, 10)
                    }
                Form {
                    Picker("Tapped text goes to", selection: $target) {
                        ForEach(LabelField.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    TextField("Make", text: $make)
                    TextField("Model number", text: $model)
                    TextField("Serial number", text: $serial)
                }
                .frame(height: 280)
            }
            .navigationTitle("Scan the label")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        if !make.isEmpty { item.make = make }
                        if !model.isEmpty { item.modelNumber = model }
                        if !serial.isEmpty { item.serial = serial }
                        Actions.save(context)
                        dismiss()
                    }
                }
            }
            .onAppear {
                make = item.make
                model = item.modelNumber
                serial = item.serial
            }
        }
    }

    private func take(_ text: String) {
        let field = LabelScanner.guessField(for: text) ?? target
        let value = LabelScanner.cleanValue(text)
        guard !value.isEmpty else { return }
        switch field {
        case .make: make = value
        case .model: model = value
        case .serial: serial = value
        }
        // Move on to the next empty field, so three taps fill all three.
        if let next = LabelField.allCases.first(where: { fieldValue($0).isEmpty }) { target = next }
    }

    private func fieldValue(_ field: LabelField) -> String {
        switch field {
        case .make: return make
        case .model: return model
        case .serial: return serial
        }
    }
}

struct LabelScannerRepresentable: UIViewControllerRepresentable {
    let onTap: (String) -> Void

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let scanner = DataScannerViewController(
            recognizedDataTypes: [.text()],
            qualityLevel: .accurate,
            recognizesMultipleItems: true,
            isHighFrameRateTrackingEnabled: false,
            isHighlightingEnabled: true
        )
        scanner.delegate = context.coordinator
        try? scanner.startScanning()
        return scanner
    }

    func updateUIViewController(_ controller: DataScannerViewController, context: Context) {}

    static func dismantleUIViewController(_ controller: DataScannerViewController, coordinator: Coordinator) {
        controller.stopScanning()
    }

    func makeCoordinator() -> Coordinator { Coordinator(onTap: onTap) }

    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        let onTap: (String) -> Void
        init(onTap: @escaping (String) -> Void) { self.onTap = onTap }

        func dataScanner(_ dataScanner: DataScannerViewController, didTapOn item: RecognizedItem) {
            if case .text(let text) = item { onTap(text.transcript) }
        }
    }
}
