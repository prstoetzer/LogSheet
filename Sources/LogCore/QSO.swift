import Foundation

/// One contact. Frequencies are in MHz and power is in watts. Text that wasn't entered is empty.
public struct QSO: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var start: Date
    public var call: String
    /// Your transmit side; on a satellite, the uplink.
    public var band: Band
    public var frequency: Double?
    public var mode: Mode
    public var sent: String
    public var received: String
    /// One Maidenhead locator, or two or four with commas for a station on a grid line or corner.
    public var grid: String
    public var name: String
    public var qth: String
    public var comment: String
    /// The satellite's name, or empty. The `rx` pair is its downlink.
    public var satellite: String
    public var rxBand: Band?
    public var rxFrequency: Double?
    public var stationCall: String
    public var stationGrid: String
    public var power: Double?

    /// "20m", or "2m/70cm" for uplink and downlink.
    public var bandText: String {
        guard let rxBand else { return band.rawValue }
        return "\(band.rawValue)/\(rxBand.rawValue)"
    }

    /// Reports sent and received, such as "59/57".
    public var reportText: String {
        sent.isEmpty && received.isEmpty ? "" : "\(sent)/\(received)"
    }

    /// Sorts the Band column by frequency rather than by name.
    public var bandOrder: Double { band.edges.lowerBound }
}

/// Your side of the contact, copied into each contact as it is logged.
public struct Station: Codable, Equatable, Sendable {
    public var call = ""
    public var grid = ""
    public var power: Double?

    public init() {}
}

/// Logs are kept in UTC, whatever the Mac's time zone, calendar or language.
public enum UTC {
    private static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar
    }()

    static func parts(_ date: Date) -> (year: Int, month: Int, day: Int, hour: Int, minute: Int, second: Int) {
        let c = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        return (c.year!, c.month!, c.day!, c.hour!, c.minute!, c.second!)
    }

    /// "2026-12-23 13:17"
    public static func minutes(_ date: Date) -> String {
        let p = parts(date)
        return String(format: "%04d-%02d-%02d %02d:%02d", p.year, p.month, p.day, p.hour, p.minute)
    }

    /// "2026-12-23 13:17:05"
    public static func seconds(_ date: Date) -> String {
        minutes(date) + String(format: ":%02d", parts(date).second)
    }

    /// Midnight on a day that exists, from digits such as 20261223.
    static func midnight(_ digits: String) -> Date? {
        guard digits.count == 8, let number = Int(digits) else { return nil }
        let day = DateComponents(year: number / 10_000, month: number / 100 % 100, day: number % 100)
        return day.isValidDate(in: calendar) ? calendar.date(from: day) : nil
    }
}
