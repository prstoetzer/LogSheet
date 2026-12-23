import LogCore
import SwiftUI

/// Every field of one contact.
struct EditSheet: View {
    @Environment(Logbook.self) private var logbook
    @Environment(\.dismiss) private var dismiss
    private let contact: QSO
    @State private var draft: Draft
    @State private var message: String?

    init(contact: QSO) {
        self.contact = contact
        _draft = State(initialValue: Draft(contact))
    }

    var body: some View {
        VStack(spacing: 0) {
            // Each column is a focus section, so that Tab goes down it rather than across.
            HStack(alignment: .top, spacing: 28) {
                Form {
                    TextField("Call", text: $draft.call)
                    TextField("Date (UTC)", text: $draft.day)
                    TextField("Time (UTC)", text: $draft.time)
                    TextField("Grid", text: $draft.grid)
                    TextField("Sent", text: $draft.sent)
                    TextField("Received", text: $draft.received)
                    TextField("Name", text: $draft.name)
                    TextField("QTH", text: $draft.qth)
                    TextField("Comment", text: $draft.comment)
                }
                .focusSection()
                Form {
                    BandPicker(title: draft.satellite.isEmpty ? "Band" : "Uplink band", band: $draft.band)
                    TextField("MHz", text: $draft.frequency)
                    ModePicker(mode: $draft.mode)
                    TextField("Satellite", text: $draft.satellite)
                    DownlinkPicker(band: $draft.rxBand)
                        .disabled(draft.satellite.isEmpty)
                    TextField("Downlink MHz", text: $draft.rxFrequency)
                        .disabled(draft.satellite.isEmpty)
                    StationFields(draft: $draft)
                }
                .focusSection()
            }
            .formStyle(.columns)
            .padding(20)
            Divider()
            SheetButtons(message: message, save: save)
        }
        .frame(width: 640)
    }

    private func save() {
        do {
            try logbook.replace(draft.contact(id: contact.id))
            dismiss()
        } catch {
            message = error.localizedDescription
        }
    }
}

/// Your callsign, grid and power, copied into each contact from now on.
struct StationSheet: View {
    @Environment(Logbook.self) private var logbook
    @Environment(\.dismiss) private var dismiss
    @State private var draft = Draft()
    @State private var message: String?

    var body: some View {
        VStack(spacing: 0) {
            Form {
                Section {
                    StationFields(draft: $draft)
                } header: {
                    Text("Your Station")
                } footer: {
                    Text("Saved with each contact you log from now on. Contacts already in the log don’t change.")
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .formStyle(.grouped)
            Divider()
            SheetButtons(message: message, save: save)
        }
        .frame(width: 420, height: 290)
        .onAppear { draft.use(logbook.station) }
    }

    private func save() {
        do {
            try logbook.setStation(draft.station())
            dismiss()
        } catch {
            message = error.localizedDescription
        }
    }
}

private struct StationFields: View {
    @Binding var draft: Draft

    var body: some View {
        TextField("Your call", text: $draft.stationCall)
        TextField("Your grid", text: $draft.stationGrid)
        TextField("Power (W)", text: $draft.power)
    }
}

private struct SheetButtons: View {
    @Environment(\.dismiss) private var dismiss
    let message: String?
    let save: () -> Void

    var body: some View {
        HStack {
            if let message {
                Text(message)
                    .font(.callout)
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            Button("Cancel", role: .cancel) { dismiss() }
                .keyboardShortcut(.cancelAction)
            Button("Save") { save() }
                .keyboardShortcut(.defaultAction)
        }
        .padding(16)
    }
}
