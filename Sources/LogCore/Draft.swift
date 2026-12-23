import Foundation

/// A contact as typed, in the entry form or the edit sheet, before it is checked and becomes a `QSO`.
public struct Draft: Equatable, Sendable {
    public enum Field: Hashable, Sendable {
        case call, grid, sent, received, name, qth, comment
        case day, time, frequency, satellite, rxFrequency
        case stationCall, stationGrid, power
    }

    /// The first thing that needs fixing, and the field to put the cursor in.
    public struct Problem: LocalizedError, Equatable, Sendable {
        public let field: Field
        public let message: String
        public var errorDescription: String? { message }
    }

    /// The start in UTC: 2026-12-23 and 13:17, 1317 or 13:17:05.
    public var day = ""
    public var time = ""
    public var call = ""
    public var grid = ""
    public var sent = Mode.ssb.usualReport
    public var received = Mode.ssb.usualReport
    public var name = ""
    public var qth = ""
    public var comment = ""

    // A frequency picks its band, and picking another band drops a frequency that isn't in it.
    // The two can then never disagree in an export.
    public var band = Band.m20 {
        didSet { if let mhz = Parse.megahertz(frequency), !band.edges.contains(mhz) { frequency = "" } }
    }
    public var frequency = "" {
        didSet { if let mhz = Parse.megahertz(frequency), let match = Band(containing: mhz) { band = match } }
    }
    public var mode = Mode.ssb {
        didSet {
            if sent == oldValue.usualReport { sent = mode.usualReport }
            if received == oldValue.usualReport { received = mode.usualReport }
        }
    }

    public var satellite = ""
    public var rxBand: Band? {
        didSet { if let mhz = Parse.megahertz(rxFrequency), rxBand?.edges.contains(mhz) != true { rxFrequency = "" } }
    }
    public var rxFrequency = "" {
        didSet { if let mhz = Parse.megahertz(rxFrequency), let match = Band(containing: mhz) { rxBand = match } }
    }

    public var stationCall = ""
    public var stationGrid = ""
    public var power = ""

    public init() {}

    /// The text to edit an existing contact.
    public init(_ qso: QSO) {
        setStart(qso.start)
        call = qso.call
        grid = qso.grid
        sent = qso.sent
        received = qso.received
        name = qso.name
        qth = qso.qth
        comment = qso.comment
        band = qso.band
        frequency = qso.frequency.map(Format.megahertz) ?? ""
        mode = qso.mode
        satellite = qso.satellite
        rxBand = qso.rxBand
        rxFrequency = qso.rxFrequency.map(Format.megahertz) ?? ""
        stationCall = qso.stationCall
        stationGrid = qso.stationGrid
        power = qso.power.map(Format.number) ?? ""
    }

    public mutating func setStart(_ date: Date) {
        let text = UTC.seconds(date)
        day = String(text.prefix(10))
        time = String(text.suffix(8))
    }

    /// Clears what belongs to one contact. Band, frequency, mode and satellite stay for the next one.
    public mutating func clearContact() {
        call = ""
        grid = ""
        name = ""
        qth = ""
        comment = ""
        sent = mode.usualReport
        received = mode.usualReport
    }

    /// Writes calls, grids, dates and times the usual way. Unreadable text is left for the check to report.
    public mutating func tidy() {
        if let date = Parse.day(day) { day = String(UTC.minutes(date).prefix(10)) }
        if let seconds = Parse.time(time) {
            let hasSeconds = time.filter(\.isNumber).count == 6
            time = String(format: "%02d:%02d", seconds / 3600, seconds / 60 % 60)
                + (hasSeconds ? String(format: ":%02d", seconds % 60) : "")
        }
        call = Parse.callsign(call) ?? call
        stationCall = Parse.callsign(stationCall) ?? stationCall
        grid = Parse.grids(grid)?.joined(separator: ",") ?? grid
        stationGrid = Parse.grids(stationGrid)?.joined(separator: ",") ?? stationGrid
        satellite = satellite.trimmed.uppercased()
    }

    /// The finished contact. Throws a `Problem` when something needs fixing first.
    public func contact(id: UUID = UUID()) throws -> QSO {
        let isSatellite = !satellite.trimmed.isEmpty
        return QSO(
            id: id,
            start: try checkedStart(),
            call: try checkedCall(call, .call, missing: "Enter the callsign you worked."),
            band: band,
            frequency: try checkedFrequency(frequency, .frequency),
            mode: mode,
            sent: sent.trimmed,
            received: received.trimmed,
            grid: try checkedGrid(grid, .grid),
            name: name.trimmed,
            qth: qth.trimmed,
            comment: comment.trimmed,
            satellite: satellite.trimmed.uppercased(),
            rxBand: isSatellite ? rxBand : nil,
            rxFrequency: isSatellite ? try checkedFrequency(rxFrequency, .rxFrequency) : nil,
            stationCall: try checkedCall(stationCall, .stationCall, missing: "Enter your own callsign."),
            stationGrid: try checkedGrid(stationGrid, .stationGrid),
            power: try checkedPower()
        )
    }

    /// Your station details from this draft, checked the same way.
    public func station() throws -> Station {
        var station = Station()
        station.call = try checkedCall(stationCall, .stationCall, missing: "Enter your own callsign.")
        station.grid = try checkedGrid(stationGrid, .stationGrid)
        station.power = try checkedPower()
        return station
    }

    public mutating func use(_ station: Station) {
        stationCall = station.call
        stationGrid = station.grid
        power = station.power.map(Format.number) ?? ""
    }

    // MARK: Checks

    private func checkedStart() throws -> Date {
        guard let midnight = Parse.day(day) else {
            throw Problem(field: .day, message: "Enter the UTC date as 2026-12-23.")
        }
        guard let seconds = Parse.time(time) else {
            throw Problem(field: .time, message: "Enter the UTC time as 13:17 or 1317.")
        }
        let start = midnight.addingTimeInterval(TimeInterval(seconds))
        guard start.timeIntervalSinceNow < 600 else {
            throw Problem(field: .day, message: "\(UTC.minutes(start)) UTC hasn’t happened yet.")
        }
        return start
    }

    private func checkedCall(_ text: String, _ field: Field, missing: String) throws -> String {
        guard !text.trimmed.isEmpty else { throw Problem(field: field, message: missing) }
        guard let call = Parse.callsign(text) else {
            throw Problem(field: field, message: "“\(text.trimmed)” doesn’t look like a callsign.")
        }
        return call
    }

    private func checkedGrid(_ text: String, _ field: Field) throws -> String {
        guard !text.trimmed.isEmpty else { return "" }
        guard let grids = Parse.grids(text) else {
            throw Problem(field: field, message: "“\(text.trimmed)” isn’t a grid. Use FN31, FN31pr, or two or four "
                + "grids such as FN31,FN32 for a station on a line.")
        }
        return grids.joined(separator: ",")
    }

    private func checkedFrequency(_ text: String, _ field: Field) throws -> Double? {
        guard !text.trimmed.isEmpty else { return nil }
        guard let mhz = Parse.megahertz(text) else {
            throw Problem(field: field, message: "“\(text.trimmed)” isn’t a frequency. Use MHz, such as 14.250.")
        }
        guard Band(containing: mhz) != nil else {
            throw Problem(field: field, message: "\(text.trimmed) MHz isn’t in an amateur band. Use MHz, such as 14.250.")
        }
        return mhz
    }

    private func checkedPower() throws -> Double? {
        guard !power.trimmed.isEmpty else { return nil }
        guard let watts = Parse.decimal(power), watts >= 0 else {
            throw Problem(field: .power, message: "“\(power.trimmed)” isn’t a power in watts.")
        }
        return watts
    }
}

// MARK: - Reading and writing dates, numbers, calls and grids

enum Parse {
    /// 2026-12-23 or 20261223, as midnight UTC. Month-first dates are refused rather than misread.
    static func day(_ text: String) -> Date? {
        let digits = text.trimmed.filter { $0 != "-" }
        return digits.allSatisfy({ ("0"..."9").contains($0) }) ? UTC.midnight(digits) : nil
    }

    /// 13:17, 1317, 13:17:05 or 131705, as seconds after midnight.
    static func time(_ text: String) -> Int? {
        let digits = text.trimmed.filter { $0 != ":" }
        guard digits.allSatisfy({ ("0"..."9").contains($0) }), [4, 6].contains(digits.count),
              let number = Int(digits.count == 4 ? digits + "00" : digits) else { return nil }
        let (hour, minute, second) = (number / 10_000, number / 100 % 100, number % 100)
        guard hour < 24, minute < 60, second < 60 else { return nil }
        return hour * 3600 + minute * 60 + second
    }

    /// Letters, digits and "/", with at least one letter and one digit.
    static func callsign(_ text: String) -> String? {
        let call = text.trimmed.uppercased()
        let letters = call.filter { ("A"..."Z").contains($0) }.count
        let digits = call.filter { ("0"..."9").contains($0) }.count
        let slashes = call.filter { $0 == "/" }.count
        guard call.count >= 3, letters > 0, digits > 0, letters + digits + slashes == call.count else { return nil }
        return call
    }

    /// One locator, or the two or four that meet where the station is, each written like FN31pr.
    static func grids(_ text: String) -> [String]? {
        let parts = text.split(whereSeparator: { $0 == "," || $0 == "/" || $0.isWhitespace }).map(String.init)
        guard [1, 2, 4].contains(parts.count), Set(parts.map { $0.uppercased() }).count == parts.count else { return nil }
        let grids = parts.compactMap(locator)
        guard grids.count == parts.count, grids.count == 1 || grids.allSatisfy({ $0.count >= 4 }) else { return nil }
        return grids
    }

    /// A locator of 2, 4, 6 or 8 characters: field AA–RR, square 00–99, subsquare aa–xx, then two digits.
    private static func locator(_ text: String) -> String? {
        guard [2, 4, 6, 8].contains(text.count) else { return nil }
        let ranges: [ClosedRange<Character>] = ["A"..."R", "A"..."R", "0"..."9", "0"..."9", "A"..."X", "A"..."X", "0"..."9", "0"..."9"]
        guard zip(text.uppercased(), ranges).allSatisfy({ $1.contains($0) }) else { return nil }
        return text.prefix(4).uppercased() + text.dropFirst(4).lowercased()
    }

    static func megahertz(_ text: String) -> Double? { decimal(text) }

    /// Plain decimal digits only, so "1e3", "nan" and "0x10" are refused. A comma works as the decimal point.
    static func decimal(_ text: String) -> Double? {
        let plain = text.trimmed.replacingOccurrences(of: ",", with: ".")
        guard !plain.isEmpty, plain.allSatisfy({ ("0"..."9").contains($0) || $0 == "." }) else { return nil }
        return Double(plain)
    }
}

enum Format {
    /// "50" or "0.5"
    static func number(_ value: Double) -> String {
        var text = String(format: "%.6f", value)
        while text.hasSuffix("0") { text.removeLast() }
        if text.hasSuffix(".") { text.removeLast() }
        return text
    }

    /// "14.250" or "435.1025": to the hertz, with at least three decimals.
    static func megahertz(_ value: Double) -> String {
        var text = String(format: "%.6f", value)
        for _ in 0..<3 where text.hasSuffix("0") { text.removeLast() }
        return text
    }
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
