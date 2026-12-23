import LogCore
import SwiftUI

/// The form at the top. Tab moves along the first row and Return logs the contact from any field.
struct EntryView: View {
    @Environment(Logbook.self) private var logbook
    @Environment(EntryForm.self) private var form
    @FocusState private var focus: Draft.Field?
    let showStation: () -> Void

    private var isSatellite: Bool { !form.draft.satellite.isEmpty }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            contactRow
            radioRow
            hint
        }
        .onSubmit { submit() }
        .onChange(of: focus) { left, _ in form.finished(left) }
        .onChange(of: form.cursorRequests) { focus = .call }
        .onAppear { focus = .call }  // Not `defaultFocus`, which takes the cursor back to Call after every Return.
    }

    /// What changes with every contact.
    @ViewBuilder
    private var contactRow: some View {
        @Bindable var form = form
        HStack(alignment: .bottom, spacing: 8) {
            field("Call", $form.draft.call, .call)
                .frame(width: 130)
            field("Grid", $form.draft.grid, .grid)
                .frame(width: 110)
            field("Sent", $form.draft.sent, .sent)
                .frame(width: 52)
            field("Rcvd", $form.draft.received, .received)
                .frame(width: 52)
            field("Name", $form.draft.name, .name)
                .frame(width: 120)
            field("QTH", $form.draft.qth, .qth)
                .frame(width: 140)
            field("Comment", $form.draft.comment, .comment)
                .frame(minWidth: 120, maxWidth: .infinity)
            Button("Clear") { form.clear() }
                .help("Empty the form without logging (⌘N)")
            Button("Log") { submit() }
                .buttonStyle(.borderedProminent)
                .help("Log the contact (Return)")
        }
    }

    /// What stays from one contact to the next.
    @ViewBuilder
    private var radioRow: some View {
        @Bindable var form = form
        HStack(alignment: .top, spacing: 8) {
            Labeled("Start (UTC)") { clock }
                .padding(.trailing, 8)
            Labeled(isSatellite ? "Uplink" : "Band") {
                BandPicker(title: "Band", band: $form.draft.band).labelsHidden()
            }
            .frame(width: 92)
            field("MHz", $form.draft.frequency, .frequency)
                .frame(width: 92)
            Labeled("Mode") {
                ModePicker(mode: $form.draft.mode).labelsHidden()
            }
            .frame(width: 112)
            Labeled("Satellite") {
                HStack(spacing: 4) {
                    TextField("Satellite", text: $form.draft.satellite, prompt: Text(verbatim: ""))
                        .textFieldStyle(.roundedBorder)
                        .focused($focus, equals: .satellite)
                    satelliteMenu
                }
            }
            .frame(width: 136)
            .padding(.leading, 8)
            Labeled("Downlink") {
                DownlinkPicker(band: $form.draft.rxBand).labelsHidden()
            }
            .frame(width: 92)
            .disabled(!isSatellite)
            field("MHz", $form.draft.rxFrequency, .rxFrequency)
                .frame(width: 92)
                .disabled(!isSatellite)
            Spacer(minLength: 0)
        }
    }

    /// The running clock, or a date and time to type for a contact from earlier.
    private var clock: some View {
        @Bindable var form = form
        return HStack(spacing: 6) {
            if form.isLive {
                TimelineView(.periodic(from: .now, by: 1)) { context in
                    Text(UTC.seconds(form.startedAt ?? context.date)).monospacedDigit()
                }
                .frame(width: 182, alignment: .leading)
            } else {
                TextField("UTC date", text: $form.draft.day, prompt: Text(verbatim: "2026-12-23"))
                    .textFieldStyle(.roundedBorder)
                    .focused($focus, equals: .day)
                    .frame(width: 100)
                TextField("UTC time", text: $form.draft.time, prompt: Text(verbatim: "13:17"))
                    .textFieldStyle(.roundedBorder)
                    .focused($focus, equals: .time)
                    .frame(width: 76)
            }
            Toggle("Live", isOn: $form.isLive)
                .toggleStyle(.checkbox)
                .help("On: a contact starts when you leave the Call field. Off: type the date and time yourself.")
        }
    }

    /// Satellites already in the log. Choosing one brings back the bands and mode last used through it.
    private var satelliteMenu: some View {
        Menu {
            ForEach(logbook.satellites, id: \.self) { name in
                Button(name) { form.use(satellite: name, from: logbook) }
            }
            Divider()
            Button("No Satellite") { form.draft.satellite = "" }
        } label: {
            Image(systemName: "chevron.down")
        }
        .menuStyle(.button)
        .buttonStyle(.borderless)
        .menuIndicator(.hidden)
        .fixedSize()
        .disabled(logbook.satellites.isEmpty && !isSatellite)
        .help("Satellites in your log")
    }

    /// What needs fixing, or when you last worked this station.
    private var hint: some View {
        HStack {
            if let problem = form.problem {
                Label(problem.message, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.red)
            } else {
                Text(logbook.summary(of: form.draft.call) ?? "Press Return to log the contact.")
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .font(.callout)
        .lineLimit(1)
    }

    private func field(_ title: LocalizedStringKey, _ text: Binding<String>, _ id: Draft.Field) -> some View {
        Labeled(title) {
            TextField(title, text: text, prompt: Text(verbatim: ""))
                .textFieldStyle(.roundedBorder)
                .focused($focus, equals: id)
        }
    }

    private func submit() {
        guard let problem = form.log(in: logbook) else { return }
        if problem.field == .stationCall {
            showStation()
        } else {
            focus = problem.field
        }
    }
}

/// A small caption above a control.
struct Labeled<Content: View>: View {
    private let title: LocalizedStringKey
    private let content: Content

    init(_ title: LocalizedStringKey, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            content
                .frame(minHeight: 24)  // Text fields and menus differ in height, so center them on one line.
        }
    }
}

struct BandPicker: View {
    let title: LocalizedStringKey
    @Binding var band: Band

    var body: some View {
        Picker(title, selection: $band) {
            ForEach(Band.allCases, id: \.self) { Text($0.rawValue).tag($0) }
        }
    }
}

struct DownlinkPicker: View {
    @Binding var band: Band?

    var body: some View {
        Picker("Downlink band", selection: $band) {
            Text("None").tag(Band?.none)
            ForEach(Band.allCases, id: \.self) { Text($0.rawValue).tag(Band?.some($0)) }
        }
    }
}

struct ModePicker: View {
    @Binding var mode: Mode

    var body: some View {
        Picker("Mode", selection: $mode) {
            ForEach(Mode.allCases, id: \.self) { Text($0.rawValue).tag($0) }
        }
    }
}
