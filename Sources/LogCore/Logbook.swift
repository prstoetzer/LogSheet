import Foundation
import Observation

/// The open log. Every change is on disk before it shows in the window.
@MainActor @Observable
public final class Logbook {
    public private(set) var contacts: [QSO] = []
    public private(set) var station = Station()

    /// What the table shows: the contacts that match the search, in the chosen order.
    public private(set) var rows: [QSO] = []
    public var search = "" { didSet { updateRows() } }
    public var sortOrder = [KeyPathComparator(\QSO.start, order: .reverse)] { didSet { updateRows() } }
    public var selection: Set<QSO.ID> = []

    /// Satellites in the log, the most recently used first.
    public private(set) var satellites: [String] = []

    /// A failure for the window to show.
    public var alert: String?
    public var showsAlert: Bool {
        get { alert != nil }
        set { if !newValue { alert = nil } }
    }

    private var file: LogFile
    private var isLocked = false

    /// Opens the log in Application Support, or another file for tests.
    public init(url: URL? = nil) {
        file = LogFile(url: url ?? LogFile.standardURL)
        do {
            show(try file.load())
        } catch {
            do {
                let aside = try file.setAside()
                alert = "Your log couldn’t be read, so LogSheet kept it as “\(aside.lastPathComponent)” and started "
                    + "a new one. Both are in \(aside.deletingLastPathComponent().path)."
            } catch {
                isLocked = true
                alert = LogFile.Failure.unreadable.localizedDescription
            }
        }
    }

    // MARK: Changes

    public func add(_ contact: QSO) throws {
        try save(contacts + [contact], station)
    }

    public func replace(_ contact: QSO) throws {
        try save(contacts.map { $0.id == contact.id ? contact : $0 }, station)
    }

    public func delete(_ ids: Set<QSO.ID>) throws {
        try save(contacts.filter { !ids.contains($0.id) }, station)
    }

    public func setStation(_ station: Station) throws {
        try save(contacts, station)
    }

    private func save(_ contacts: [QSO], _ station: Station) throws {
        guard !isLocked else { throw LogFile.Failure.unreadable }
        let contents = LogContents(station: station, contacts: contacts)
        try file.save(contents)
        show(contents)
    }

    private func show(_ contents: LogContents) {
        contacts = contents.contacts
        station = contents.station
        var seen: Set<String> = [""]
        satellites = contacts.reversed().map(\.satellite).filter { seen.insert($0).inserted }
        updateRows()
    }

    // MARK: Looking things up

    /// Every word in the search has to appear somewhere in the contact.
    private func updateRows() {
        let words = search.split(whereSeparator: \.isWhitespace)
        let matches = words.isEmpty ? contacts : contacts.filter { qso in
            let text = [
                UTC.minutes(qso.start), qso.call, qso.bandText, qso.mode.rawValue, qso.grid, qso.satellite,
                qso.name, qso.qth, qso.comment,
            ].joined(separator: "\n")
            return words.allSatisfy { text.localizedStandardContains($0) }
        }
        rows = matches.sorted(using: sortOrder)
        // Contacts hidden by the search must not stay selected, or Delete would reach them unseen.
        if !selection.isEmpty { selection.formIntersection(rows.map(\.id)) }
    }

    public var selectedContacts: [QSO] {
        contacts.filter { selection.contains($0.id) }
    }

    public func contact(_ id: QSO.ID) -> QSO? {
        contacts.first { $0.id == id }
    }

    /// The latest contact through a satellite, which is where its bands and mode come from next time.
    func lastContact(via satellite: String) -> QSO? {
        contacts.last { $0.satellite == satellite }
    }

    /// "Worked W1AW twice, last on 2026-11-02 14:32 UTC: 2m/70cm FM via SO-50 (Hiram, FN31pr)."
    public func summary(of typed: String) -> String? {
        guard let call = Parse.callsign(typed) else { return nil }
        let earlier = contacts.filter { $0.call == call }
        guard let last = earlier.max(by: { $0.start < $1.start }) else { return "\(call) is new to your log." }
        let times = earlier.count == 1 ? "once, on" : earlier.count == 2 ? "twice, last on" : "\(earlier.count) times, last on"
        let satellite = last.satellite.isEmpty ? "" : " via \(last.satellite)"
        let details = [last.name, last.grid].filter { !$0.isEmpty }.joined(separator: ", ")
        return "Worked \(call) \(times) \(UTC.minutes(last.start)) UTC: \(last.bandText) \(last.mode.rawValue)\(satellite)"
            + (details.isEmpty ? "." : " (\(details)).")
    }
}
