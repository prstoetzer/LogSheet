import Foundation

/// Writes contacts as an ADIF 3.1.7 .adi file (https://adif.org/317/ADIF_317.htm).
public enum ADIF {
    public static let version = "3.1.7"

    /// The whole file, oldest contact first.
    public static func document(_ contacts: [QSO], programVersion: String, created: Date = Date()) -> String {
        let header = [
            "Exported by LogSheet",
            field("ADIF_VER", version),
            field("CREATED_TIMESTAMP", "\(day(created)) \(time(created))"),
            field("PROGRAMID", "LogSheet"),
            field("PROGRAMVERSION", programVersion),
            "<EOH>",
        ]
        let records = contacts.sorted { $0.start < $1.start }.map(record)
        return (header + records).filter { !$0.isEmpty }.joined(separator: "\n") + "\n"
    }

    /// "W1AW 2026-12-23.adi"
    public static func fileName(call: String, date: Date = Date()) -> String {
        let name = call.isEmpty ? "Log" : call.replacingOccurrences(of: "/", with: "-")
        return "\(name) \(UTC.minutes(date).prefix(10)).adi"
    }

    static func record(_ qso: QSO) -> String {
        let mode = qso.mode.adif
        var fields = [
            field("QSO_DATE", day(qso.start)),
            field("TIME_ON", time(qso.start)),
            field("CALL", qso.call),
            field("BAND", qso.band.rawValue),
            field("FREQ", qso.frequency.map(Format.megahertz)),
            field("MODE", mode.mode),
            field("SUBMODE", mode.submode),
            field("RST_SENT", qso.sent),
            field("RST_RCVD", qso.received),
        ]
        fields += gridFields(qso.grid, one: "GRIDSQUARE", several: "VUCC_GRIDS")
        fields += [
            field("NAME", qso.name),
            field("QTH", qso.qth),
            field("COMMENT", qso.comment),
        ]
        if !qso.satellite.isEmpty {
            fields += [
                field("PROP_MODE", "SAT"),
                field("SAT_NAME", qso.satellite),
                field("BAND_RX", qso.rxBand?.rawValue),
                field("FREQ_RX", qso.rxFrequency.map(Format.megahertz)),
            ]
        }
        fields += [field("STATION_CALLSIGN", qso.stationCall)]
        fields += gridFields(qso.stationGrid, one: "MY_GRIDSQUARE", several: "MY_VUCC_GRIDS")
        fields += [field("TX_PWR", qso.power.map(Format.number)), "<EOR>"]
        return fields.filter { !$0.isEmpty }.joined(separator: " ")
    }

    /// A station on a grid line goes in the VUCC field, as the four-character squares that award counts.
    private static func gridFields(_ grid: String, one: String, several: String) -> [String] {
        let grids = grid.split(separator: ",")
        guard grids.count > 1 else { return [field(one, grid)] }
        return [field(several, grids.map { $0.prefix(4) }.joined(separator: ","))]
    }

    /// `<NAME:length>data`, or nothing when there is no data.
    static func field(_ name: String, _ value: String?) -> String {
        let data = ascii(value ?? "")
        return data.isEmpty ? "" : "<\(name):\(data.count)>\(data)"
    }

    /// An .adi file may hold only printable ASCII, so José becomes Jose in the export. The log keeps José.
    static func ascii(_ text: String) -> String {
        let printable: ClosedRange<UInt32> = 32...126
        if text.unicodeScalars.allSatisfy({ printable.contains($0.value) }) { return text }
        let latin = text.applyingTransform(StringTransform("Any-Latin; Latin-ASCII"), reverse: false) ?? text
        let scalars = latin.unicodeScalars.map { scalar -> Unicode.Scalar in
            if printable.contains(scalar.value) { return scalar }
            return scalar.properties.isWhitespace ? " " : "?"
        }
        return String(String.UnicodeScalarView(scalars))
    }

    private static func day(_ date: Date) -> String {
        let p = UTC.parts(date)
        return String(format: "%04d%02d%02d", p.year, p.month, p.day)
    }

    private static func time(_ date: Date) -> String {
        let p = UTC.parts(date)
        return String(format: "%02d%02d%02d", p.hour, p.minute, p.second)
    }
}
