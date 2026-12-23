import LogCore
import SwiftUI

/// The window: the entry form, the log below it, and your station at the bottom.
struct ContentView: View {
    @Environment(Logbook.self) private var logbook
    @Environment(EntryForm.self) private var form
    @State private var editing: QSO?
    @State private var showsStation = false

    var body: some View {
        @Bindable var logbook = logbook
        NavigationStack {
            VStack(spacing: 0) {
                EntryView(showStation: { showsStation = true })
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                Divider()
                LogTable(edit: { editing = $0 })
                Divider()
                statusBar
            }
            .searchable(text: $logbook.search, placement: .toolbar, prompt: "Call, grid, satellite, date")
            .toolbar {
                ToolbarItem {
                    Button {
                        Export.run(logbook.contacts, call: logbook.station.call)
                    } label: {
                        Label("Export to ADIF", systemImage: "square.and.arrow.up")
                    }
                    .help("Export the whole log to ADIF (⌘E)")
                    .disabled(logbook.contacts.isEmpty)
                }
            }
        }
        .sheet(item: $editing, onDismiss: { form.returnToCall() }) { contact in
            EditSheet(contact: contact)
        }
        .sheet(isPresented: $showsStation, onDismiss: { form.returnToCall() }) {
            StationSheet()
        }
        .alert("LogSheet", isPresented: $logbook.showsAlert) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(logbook.alert ?? "")
        }
        .onAppear {
            if logbook.station.call.isEmpty, logbook.alert == nil { showsStation = true }
        }
    }

    private var statusBar: some View {
        HStack {
            Button {
                showsStation = true
            } label: {
                Label(stationText, systemImage: "antenna.radiowaves.left.and.right")
            }
            .buttonStyle(.borderless)
            .help("Your callsign, grid and power, saved with each new contact")
            Spacer()
            Text(countText)
                .foregroundStyle(.secondary)
        }
        .font(.callout)
        .padding(.horizontal, 16)
        .padding(.vertical, 7)
    }

    private var stationText: String {
        let station = logbook.station
        guard !station.call.isEmpty else { return "Set Your Station…" }
        let power = station.power.map { "\($0.formatted()) W" } ?? ""
        return [station.call, station.grid, power].filter { !$0.isEmpty }.joined(separator: "  ")
    }

    private var countText: String {
        let total = logbook.contacts.count
        let contacts = total == 1 ? "1 contact" : "\(total.formatted()) contacts"
        return logbook.search.isEmpty ? contacts : "\(logbook.rows.count.formatted()) of \(contacts)"
    }
}

/// The log itself. Double-click a contact to edit it.
struct LogTable: View {
    @Environment(Logbook.self) private var logbook
    let edit: (QSO) -> Void

    @State private var doomed: Set<QSO.ID>?
    @State private var confirmsDelete = false

    var body: some View {
        @Bindable var logbook = logbook
        Table(logbook.rows, selection: $logbook.selection, sortOrder: $logbook.sortOrder) {
            TableColumn("UTC", value: \.start) { qso in
                Text(UTC.minutes(qso.start)).monospacedDigit()
            }
            .width(min: 112, ideal: 118, max: 150)

            TableColumn("Call", value: \.call) { qso in
                Text(qso.call).fontWeight(.semibold)
            }
            .width(min: 60, ideal: 80)

            TableColumn("Band", value: \.bandOrder) { qso in
                Text(qso.bandText)
            }
            .width(min: 50, ideal: 64)

            TableColumn("Mode", value: \.mode.rawValue) { qso in
                Text(qso.mode.rawValue)
            }
            .width(min: 40, ideal: 56)

            TableColumn("RST", value: \.reportText) { qso in
                Text(qso.reportText).monospacedDigit()
            }
            .width(min: 50, ideal: 58)

            TableColumn("Grid", value: \.grid) { qso in
                Text(qso.grid)
            }
            .width(min: 50, ideal: 74)

            TableColumn("Satellite", value: \.satellite) { qso in
                Text(qso.satellite)
            }
            .width(min: 50, ideal: 64)

            TableColumn("Name", value: \.name) { qso in
                Text(qso.name)
            }
            .width(min: 50, ideal: 80)

            TableColumn("QTH", value: \.qth) { qso in
                Text(qso.qth)
            }
            .width(min: 50, ideal: 100)

            TableColumn("Comment", value: \.comment) { qso in
                Text(qso.comment).foregroundStyle(.secondary)
            }
            .width(min: 60, ideal: 100)
        }
        .contextMenu(forSelectionType: QSO.ID.self) { ids in
            if !ids.isEmpty {
                Button("Edit…") { open(ids) }
                    .disabled(ids.count != 1)
                Button("Export to ADIF…") {
                    Export.run(logbook.contacts.filter { ids.contains($0.id) }, call: logbook.station.call)
                }
                Divider()
                Button("Delete…", role: .destructive) { askToDelete(ids) }
            }
        } primaryAction: { ids in
            open(ids)
        }
        .onDeleteCommand { askToDelete(logbook.selection) }
        .overlay {
            if logbook.contacts.isEmpty {
                ContentUnavailableView("No Contacts Yet", systemImage: "list.bullet.rectangle",
                                       description: Text("Type a callsign above and press Return to log it."))
            } else if logbook.rows.isEmpty {
                ContentUnavailableView.search(text: logbook.search)
            }
        }
        .confirmationDialog(deleteQuestion, isPresented: $confirmsDelete, presenting: doomed) { ids in
            Button("Delete", role: .destructive) { delete(ids) }
        } message: { _ in
            Text("You can’t undo this.")
        }
    }

    private func open(_ ids: Set<QSO.ID>) {
        if ids.count == 1, let id = ids.first, let contact = logbook.contact(id) { edit(contact) }
    }

    private func askToDelete(_ ids: Set<QSO.ID>) {
        guard !ids.isEmpty else { return }
        doomed = ids
        confirmsDelete = true
    }

    private var deleteQuestion: String {
        let ids = doomed ?? []
        if ids.count == 1, let id = ids.first, let contact = logbook.contact(id) {
            return "Delete the contact with \(contact.call)?"
        }
        return "Delete \(ids.count) contacts?"
    }

    private func delete(_ ids: Set<QSO.ID>) {
        do {
            try logbook.delete(ids)
        } catch {
            logbook.alert = error.localizedDescription
        }
    }
}
