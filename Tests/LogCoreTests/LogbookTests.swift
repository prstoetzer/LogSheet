import XCTest
@testable import LogCore

@MainActor
final class LogbookTests: XCTestCase {
    private var folder = URL(fileURLWithPath: "/")
    private var url: URL { folder.appending(path: "LogSheet/Log.json") }

    override func setUp() async throws {
        folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
    }

    private func openLog() throws -> Logbook {
        let logbook = Logbook(url: url)
        var station = Station()
        station.call = "N0CALL"
        station.grid = "EN34jx"
        station.power = 50
        try logbook.setStation(station)
        return logbook
    }

    private func log(_ call: String, in logbook: Logbook, at time: TimeInterval = 0,
                     _ change: (inout Draft) -> Void = { _ in }) {
        let form = EntryForm()
        form.draft.call = call
        change(&form.draft)
        XCTAssertNil(form.log(in: logbook, at: Date(timeIntervalSince1970: 1_766_531_109 + time)))
    }

    func testContactsSurviveReopening() throws {
        let logbook = try openLog()
        log("w1aw", in: logbook) { $0.name = "José"; $0.grid = "fn31pr" }
        let reopened = Logbook(url: url)
        XCTAssertNil(reopened.alert)
        XCTAssertEqual(reopened.contacts, logbook.contacts)
        XCTAssertEqual(reopened.station, logbook.station)
        XCTAssertEqual(reopened.contacts.first?.stationGrid, "EN34jx")
        XCTAssertEqual(reopened.contacts.first?.power, 50)
    }

    func testEditAndDelete() throws {
        let logbook = try openLog()
        log("W1AW", in: logbook)
        log("K1ABC", in: logbook, at: 60)
        var first = logbook.contacts[0]
        first.name = "Hiram"
        try logbook.replace(first)
        XCTAssertEqual(logbook.contacts.map(\.name), ["Hiram", ""])
        try logbook.delete([first.id])
        XCTAssertEqual(Logbook(url: url).contacts.map(\.call), ["K1ABC"])
    }

    func testSearchAndSort() throws {
        let logbook = try openLog()
        log("W1AW", in: logbook) { $0.satellite = "RS-44"; $0.name = "José" }
        log("K1ABC", in: logbook, at: 60) { $0.satellite = "SO-50" }
        log("W9XYZ", in: logbook, at: 120)
        XCTAssertEqual(logbook.rows.map(\.call), ["W9XYZ", "K1ABC", "W1AW"])
        logbook.sortOrder = [KeyPathComparator(\.call)]
        XCTAssertEqual(logbook.rows.map(\.call), ["K1ABC", "W1AW", "W9XYZ"])
        logbook.selection = Set(logbook.contacts.map(\.id))
        logbook.search = "rs-44 jose"
        XCTAssertEqual(logbook.rows.map(\.call), ["W1AW"])
        XCTAssertEqual(logbook.selectedContacts.map(\.call), ["W1AW"], "hidden contacts must not stay selected")
        XCTAssertEqual(logbook.satellites, ["SO-50", "RS-44"])
    }

    func testAnUnreadableLogIsKept() throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("not json".utf8).write(to: url)
        let logbook = try openLog()
        XCTAssertNotNil(logbook.alert)
        log("W1AW", in: logbook)
        let files = try FileManager.default.contentsOfDirectory(at: url.deletingLastPathComponent(), includingPropertiesForKeys: nil)
        let kept = try XCTUnwrap(files.first { $0.lastPathComponent.hasPrefix("Log unreadable") })
        XCTAssertEqual(try String(contentsOf: kept, encoding: .utf8), "not json")
        XCTAssertEqual(Logbook(url: url).contacts.count, 1)
    }

    func testAFailedSaveKeepsTheFormAndTheLog() throws {
        let logbook = try openLog()
        log("W1AW", in: logbook)
        // Another copy of the app writes to the same file.
        try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSince1970: 1)], ofItemAtPath: url.path)
        let form = EntryForm()
        form.draft.call = "K1ABC"
        XCTAssertNil(form.log(in: logbook))
        XCTAssertNotNil(logbook.alert)
        XCTAssertEqual(form.draft.call, "K1ABC")
        XCTAssertEqual(logbook.contacts.map(\.call), ["W1AW"])
        XCTAssertEqual(Logbook(url: url).contacts.map(\.call), ["W1AW"])
    }

    func testADeletedLogFileIsWrittenAgain() throws {
        let logbook = try openLog()
        log("W1AW", in: logbook)
        try FileManager.default.removeItem(at: url)
        log("K1ABC", in: logbook)
        XCTAssertNil(logbook.alert)
        XCTAssertEqual(Logbook(url: url).contacts.map(\.call), ["W1AW", "K1ABC"])
    }

    func testYourOwnCallIsAskedForFirst() {
        let logbook = Logbook(url: url)
        let form = EntryForm()
        form.draft.call = "W1AW"
        XCTAssertEqual(form.log(in: logbook)?.field, .stationCall)
        XCTAssertNil(form.problem, "the station sheet asks for it, not the form")
        XCTAssertEqual(form.draft.call, "W1AW")
    }

    func testTheClockStartsWhenYouLeaveTheCallField() throws {
        let logbook = try openLog()
        let start = Date(timeIntervalSince1970: 1_766_531_109)
        let form = EntryForm()
        form.finished(.call, at: start)
        XCTAssertNil(form.startedAt, "an empty call doesn’t start the clock")
        form.draft.call = "k1abc"
        form.finished(.call, at: start.addingTimeInterval(-500))
        form.draft.call = "w1aw"
        form.finished(.call, at: start)
        form.finished(.call, at: start.addingTimeInterval(100))
        XCTAssertEqual(form.draft.call, "W1AW")
        form.log(in: logbook, at: start.addingTimeInterval(900))
        XCTAssertEqual(logbook.contacts.last?.start, start)
        XCTAssertNil(form.startedAt)

        form.isLive = false
        XCTAssertFalse(form.draft.day.isEmpty, "typing starts from the current date and time")
        form.draft.day = "20251222"
        form.draft.time = "2305"
        form.draft.call = "K1ABC"
        form.finished(.call)
        XCTAssertEqual([form.draft.day, form.draft.time], ["2025-12-22", "23:05"])
        form.log(in: logbook)
        XCTAssertEqual(logbook.contacts.last?.start, start.addingTimeInterval(-86_409))
        XCTAssertEqual(form.draft.day, "2025-12-22", "the date stays for the next contact from the same log page")
    }

    func testTheFormKeepsTheRadioAndClearsTheContact() throws {
        let logbook = try openLog()
        let form = EntryForm()
        form.draft.frequency = "145.850"
        form.draft.mode = .fm
        form.draft.satellite = "so-50"
        form.draft.rxFrequency = "436.795"
        form.draft.call = "W1AW"
        form.draft.sent = "55"
        form.draft.grid = "FN31"
        XCTAssertNil(form.log(in: logbook))
        XCTAssertEqual(form.cursorRequests, 1)
        XCTAssertEqual([form.draft.call, form.draft.grid, form.draft.sent], ["", "", "59"])
        XCTAssertEqual([form.draft.satellite, form.draft.frequency, form.draft.rxFrequency], ["SO-50", "145.850", "436.795"])

        let next = EntryForm(after: logbook.contacts.last)
        XCTAssertEqual(next.draft.band, .m2)
        XCTAssertEqual(next.draft.mode, .fm)
        XCTAssertEqual(next.draft.satellite, "")
        next.use(satellite: "SO-50", from: logbook)
        XCTAssertEqual(next.draft.rxBand, .cm70)
        XCTAssertEqual(next.draft.frequency, "145.850")
    }

    func testAProblemStaysUntilTheTextChanges() throws {
        let logbook = try openLog()
        let form = EntryForm()
        form.draft.call = "w1aw"
        form.draft.grid = "FM1"
        XCTAssertEqual(form.log(in: logbook)?.field, .grid)
        form.finished(.call)
        XCTAssertNotNil(form.problem)
        form.draft.grid = "FM18"
        XCTAssertNil(form.problem)
        XCTAssertTrue(logbook.contacts.isEmpty)
    }

    func testWorkedBefore() throws {
        let logbook = try openLog()
        XCTAssertNil(logbook.summary(of: "W1"))
        XCTAssertEqual(logbook.summary(of: "w1aw"), "W1AW is new to your log.")
        log("W1AW", in: logbook)
        XCTAssertEqual(logbook.summary(of: "W1AW"), "Worked W1AW once, on 2025-12-23 23:05 UTC: 20m SSB.")
        log("W1AW", in: logbook, at: 3600) {
            $0.band = .m2; $0.mode = .fm; $0.satellite = "SO-50"; $0.rxBand = .cm70; $0.name = "Hiram"; $0.grid = "FN31"
        }
        XCTAssertEqual(logbook.summary(of: "W1AW"),
                       "Worked W1AW twice, last on 2025-12-24 00:05 UTC: 2m/70cm FM via SO-50 (Hiram, FN31).")
    }
}
