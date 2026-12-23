import Foundation

struct LogContents: Codable, Equatable {
    var station = Station()
    var contacts: [QSO] = []
}

/// The log on disk: one readable JSON file, replaced whole on each save so that it is never half written.
struct LogFile {
    enum Failure: LocalizedError {
        case changedElsewhere, unreadable

        var errorDescription: String? {
            switch self {
            case .changedElsewhere:
                return "The log file was changed outside this window, perhaps by a second copy of LogSheet. "
                    + "Nothing was saved. Quit and reopen LogSheet to continue with the newer log."
            case .unreadable:
                return "The log file couldn’t be read, so LogSheet won’t write over it."
            }
        }
    }

    let url: URL
    /// When the file was last read or written here. A different date later means someone else wrote to it.
    private var knownDate: Date?

    init(url: URL) {
        self.url = url
    }

    static var standardURL: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appending(path: "LogSheet/Log.json")
    }

    mutating func load() throws -> LogContents {
        guard FileManager.default.fileExists(atPath: url.path) else { return LogContents() }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let contents = try decoder.decode(LogContents.self, from: Data(contentsOf: url))
        knownDate = modificationDate
        return contents
    }

    mutating func save(_ contents: LogContents) throws {
        if let date = modificationDate, date != knownDate { throw Failure.changedElsewhere }
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        let data = try encoder.encode(contents)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url, options: .atomic)
        knownDate = modificationDate
    }

    /// Renames a file that can't be read, so that a new log can start without losing it.
    func setAside(at date: Date = Date()) throws -> URL {
        let stamp = UTC.seconds(date).replacingOccurrences(of: ":", with: "")
        let aside = url.deletingLastPathComponent().appending(path: "Log unreadable \(stamp).json")
        try FileManager.default.moveItem(at: url, to: aside)
        return aside
    }

    private var modificationDate: Date? {
        (try? FileManager.default.attributesOfItem(atPath: url.path))?[.modificationDate] as? Date
    }
}
