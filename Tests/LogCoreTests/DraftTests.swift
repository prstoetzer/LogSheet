import XCTest
@testable import LogCore

final class DraftTests: XCTestCase {
    private func typical() -> Draft {
        var draft = Draft()
        draft.call = "w1aw"
        draft.day = "2025-12-23"
        draft.time = "2305"
        draft.stationCall = "n0call"
        return draft
    }

    private func problem(_ draft: Draft) -> Draft.Problem? {
        do { _ = try draft.contact(); return nil } catch { return error as? Draft.Problem }
    }

    func testFrequencyPicksTheBand() {
        var draft = Draft()
        draft.frequency = "145.850"
        XCTAssertEqual(draft.band, .m2)
        draft.frequency = "7,074"
        XCTAssertEqual(draft.band, .m40)
        draft.rxFrequency = "435.1"
        XCTAssertEqual(draft.rxBand, .cm70)
    }

    func testChangingBandDropsAFrequencyOutsideIt() {
        var draft = Draft()
        draft.frequency = "14.250"
        draft.band = .m20
        XCTAssertEqual(draft.frequency, "14.250")
        draft.band = .m40
        XCTAssertEqual(draft.frequency, "")
        draft.rxFrequency = "435.1"
        draft.rxBand = nil
        XCTAssertEqual(draft.rxFrequency, "")
    }

    func testModeChangesOnlyUntouchedReports() {
        var draft = Draft()
        draft.received = "57"
        draft.mode = .cw
        XCTAssertEqual(draft.sent, "599")
        XCTAssertEqual(draft.received, "57")
        draft.mode = .ft8
        XCTAssertEqual(draft.sent, "")
    }

    func testCallsigns() {
        XCTAssertEqual(Parse.callsign(" ve3/w1aw "), "VE3/W1AW")
        XCTAssertEqual(Parse.callsign("w1aw/7"), "W1AW/7")
        for bad in ["", "W1", "ABCD", "1234", "W1AW!", "W1 AW", "JÖ1ABC"] {
            XCTAssertNil(Parse.callsign(bad), bad)
        }
    }

    func testGrids() {
        XCTAssertEqual(Parse.grids("en34JX"), ["EN34jx"])
        XCTAssertEqual(Parse.grids("en34jx32"), ["EN34jx32"])
        XCTAssertEqual(Parse.grids("em98, fm08 em97/fm07"), ["EM98", "FM08", "EM97", "FM07"])
        for bad in ["F", "FM1", "SM18", "FM1X", "FM18ZZ", "FM18,FM19,FM28", "FM18,FM18", "FM,EM"] {
            XCTAssertNil(Parse.grids(bad), bad)
        }
    }

    func testNumbers() {
        XCTAssertEqual(Parse.decimal(" 0,5 "), 0.5)
        for bad in ["", ".", "1e3", "nan", "inf", "-5", "0x10", "10,368.1"] { XCTAssertNil(Parse.decimal(bad), bad) }
        XCTAssertEqual(Format.megahertz(14.25), "14.250")
        XCTAssertEqual(Format.megahertz(435.1025), "435.1025")
        XCTAssertEqual(Format.megahertz(10_368), "10368.000")
        XCTAssertEqual(Format.number(100), "100")
        XCTAssertEqual(Format.number(0.5), "0.5")
    }

    func testDatesAndTimes() throws {
        XCTAssertEqual(Parse.day("2025-12-23"), Date(timeIntervalSince1970: 1_766_448_000))
        XCTAssertEqual(Parse.day("20240229"), Date(timeIntervalSince1970: 1_709_164_800))
        for bad in ["", "2025-02-29", "2025-13-01", "12-23-2025", "12/23/2025", "01-02-2025", "251223", "2025-12-2x"] {
            XCTAssertNil(Parse.day(bad), bad)
        }
        XCTAssertEqual(Parse.time("2305"), 83_100)
        XCTAssertEqual(Parse.time("23:05:09"), 83_109)
        for bad in ["", "2400", "2360", "1:17", "5", "13:17:60", "13.17"] { XCTAssertNil(Parse.time(bad), bad) }
        XCTAssertEqual(try typical().contact().start, Date(timeIntervalSince1970: 1_766_531_100))
    }

    func testProblemsNameTheField() {
        XCTAssertNil(problem(typical()))
        var draft = typical(); draft.call = " "
        XCTAssertEqual(problem(draft)?.field, .call)
        draft = typical(); draft.grid = "FM1"
        XCTAssertEqual(problem(draft)?.field, .grid)
        draft = typical(); draft.frequency = "14250"
        XCTAssertEqual(problem(draft)?.field, .frequency)
        draft = typical(); draft.day = "12/23/2025"
        XCTAssertEqual(problem(draft)?.field, .day)
        draft = typical(); draft.day = "2099-01-01"
        XCTAssertEqual(problem(draft)?.field, .day)
        draft = typical(); draft.time = "2500"
        XCTAssertEqual(problem(draft)?.field, .time)
        draft = typical(); draft.power = "lots"
        XCTAssertEqual(problem(draft)?.field, .power)
        draft = typical(); draft.stationCall = ""
        XCTAssertEqual(problem(draft)?.field, .stationCall)
        draft = typical(); draft.satellite = "RS-44"; draft.rxFrequency = "12"
        XCTAssertEqual(problem(draft)?.field, .rxFrequency)
    }

    func testDownlinkIsSavedOnlyWithASatellite() throws {
        var draft = typical()
        draft.rxFrequency = "435.640"
        XCTAssertNil(try draft.contact().rxBand)
        draft.satellite = "rs-44"
        let contact = try draft.contact()
        XCTAssertEqual(contact.satellite, "RS-44")
        XCTAssertEqual(contact.rxBand, .cm70)
        XCTAssertEqual(contact.rxFrequency, 435.64)
    }

    func testEditingWithoutChangesGivesTheSameContact() throws {
        var draft = typical()
        draft.frequency = "145.9425"
        draft.satellite = "RS-44"
        draft.rxFrequency = "435.6400"
        draft.grid = "FM18,FM19"
        draft.power = "2.5"
        draft.mode = .ft4
        draft.received = "-07"
        let contact = try draft.contact()
        XCTAssertEqual(try Draft(contact).contact(id: contact.id), contact)
    }
}
