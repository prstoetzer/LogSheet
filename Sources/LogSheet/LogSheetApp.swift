import AppKit
import LogCore
import SwiftUI
import UniformTypeIdentifiers

@main
struct LogSheetApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var logbook: Logbook
    @State private var form: EntryForm

    init() {
        let logbook = Logbook()
        _logbook = State(initialValue: logbook)
        _form = State(initialValue: EntryForm(after: logbook.contacts.last))
    }

    var body: some Scene {
        Window("LogSheet", id: "log") {
            ContentView()
                .environment(logbook)
                .environment(form)
                .autocorrectionDisabled()  // Calls, grids and names aren't dictionary words.
                .frame(minWidth: 980, minHeight: 480)
        }
        .defaultSize(width: 1120, height: 700)
        .commands {
            CommandGroup(replacing: .newItem) {
                FileMenuItems(logbook: logbook, form: form)
            }
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // Only matters when the program runs outside LogSheet.app, from Xcode or with "swift run".
        NSApp.setActivationPolicy(.regular)
        NSApp.activate()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

/// The top of the File menu. As a view, it follows the log and the selection.
struct FileMenuItems: View {
    let logbook: Logbook
    let form: EntryForm

    var body: some View {
        Button("New Contact") { form.clear() }
            .keyboardShortcut("n")
        Divider()
        Button("Export Log to ADIF…") { Export.run(logbook.contacts, call: logbook.station.call) }
            .keyboardShortcut("e")
            .disabled(logbook.contacts.isEmpty)
        Button("Export Selected Contacts to ADIF…") { Export.run(logbook.selectedContacts, call: logbook.station.call) }
            .keyboardShortcut("e", modifiers: [.command, .shift])
            .disabled(logbook.selection.isEmpty)
    }
}

@MainActor
enum Export {
    /// Asks where to save, then writes the contacts there.
    static func run(_ contacts: [QSO], call: String) {
        let panel = NSSavePanel()
        panel.message = contacts.count == 1 ? "Export 1 contact to ADIF" : "Export \(contacts.count) contacts to ADIF"
        panel.nameFieldStringValue = ADIF.fileName(call: call)
        panel.allowedContentTypes = [UTType(filenameExtension: "adi") ?? .plainText]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
            try ADIF.document(contacts, programVersion: version).write(to: url, atomically: true, encoding: .ascii)
        } catch {
            NSAlert(error: error).runModal()
        }
    }
}
