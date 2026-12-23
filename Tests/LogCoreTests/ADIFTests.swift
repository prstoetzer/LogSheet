import XCTest
@testable import LogCore

final class ADIFTests: XCTestCase {
    /// 2025-12-23 23:05:09 UTC
    private let evening = Date(timeIntervalSince1970: 1_766_531_109)

    private func contact(_ change: (inout Draft) -> Void = { _ in }) throws -> QSO {
        var draft = Draft()
        draft.setStart(evening)
        draft.call = "W1AW"
        draft.stationCall = "N0CALL"
        change(&draft)
        return try draft.contact()
    }

    func testPlainRecord() throws {
        XCTAssertEqual(try ADIF.record(contact()),
            "<QSO_DATE:8>20251223 <TIME_ON:6>230509 <CALL:4>W1AW <BAND:3>20m <MODE:3>SSB "
            + "<RST_SENT:2>59 <RST_RCVD:2>59 <STATION_CALLSIGN:6>N0CALL <EOR>")
    }

    func testSatelliteRecord() throws {
        let record = try ADIF.record(contact {
            $0.mode = .ft4
            $0.sent = "-05"
            $0.frequency = "145.95"
            $0.satellite = "rs-44"
            $0.rxFrequency = "435.6395"
            $0.grid = "FN31pr"
            $0.stationGrid = "EN34jx"
            $0.power = "50"
        })
        XCTAssertEqual(record,
            "<QSO_DATE:8>20251223 <TIME_ON:6>230509 <CALL:4>W1AW <BAND:2>2m <FREQ:7>145.950 <MODE:4>MFSK "
            + "<SUBMODE:3>FT4 <RST_SENT:3>-05 <GRIDSQUARE:6>FN31pr <PROP_MODE:3>SAT <SAT_NAME:5>RS-44 "
            + "<BAND_RX:4>70cm <FREQ_RX:8>435.6395 <STATION_CALLSIGN:6>N0CALL <MY_GRIDSQUARE:6>EN34jx <TX_PWR:2>50 <EOR>")
    }

    func testGridLinesUseTheVUCCFields() throws {
        let record = try ADIF.record(contact { $0.grid = "EM98,FM08,EM97,FM07"; $0.stationGrid = "FM18lx,FM19la" })
        XCTAssertTrue(record.contains("<VUCC_GRIDS:19>EM98,FM08,EM97,FM07 "))
        XCTAssertTrue(record.contains("<MY_VUCC_GRIDS:9>FM18,FM19 "))
        XCTAssertFalse(record.contains("GRIDSQUARE"))
    }

    func testExportIsPlainASCIIWithMatchingLengths() throws {
        let record = try ADIF.record(contact { $0.name = "José"; $0.qth = "Łódź"; $0.comment = "Tnx <73>\n🙂 “gl”" })
        XCTAssertTrue(record.contains("<NAME:4>Jose "))
        XCTAssertTrue(record.contains("<QTH:4>Lodz "))
        XCTAssertTrue(record.contains("<COMMENT:15>Tnx <73> ? \"gl\" "))
        XCTAssertTrue(record.allSatisfy(\.isASCII))
    }

    func testDocumentIsOldestFirstWithAHeader() throws {
        let later = try contact { $0.call = "K1ABC"; $0.setStart(evening.addingTimeInterval(3600)) }
        let text = try ADIF.document([later, contact()], programVersion: "1.0", created: evening)
        let lines = text.split(separator: "\n").map(String.init)
        XCTAssertEqual(Array(lines.prefix(6)), [
            "Exported by LogSheet",
            "<ADIF_VER:5>3.1.7",
            "<CREATED_TIMESTAMP:15>20251223 230509",
            "<PROGRAMID:8>LogSheet",
            "<PROGRAMVERSION:3>1.0",
            "<EOH>",
        ])
        XCTAssertEqual(lines.count, 8)
        XCTAssertTrue(lines[6].contains("W1AW"))
        XCTAssertTrue(lines[7].hasPrefix("<QSO_DATE:8>20251224 <TIME_ON:6>000509 <CALL:5>K1ABC"))
    }

    func testFileName() {
        XCTAssertEqual(ADIF.fileName(call: "VE3/N0CALL", date: evening), "VE3-N0CALL 2025-12-23.adi")
    }
}
