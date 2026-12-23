import Foundation
import Observation

/// The state of the entry form at the top of the window.
@MainActor @Observable
public final class EntryForm {
    public var draft: Draft {
        didSet { if draft != oldValue { problem = nil } }
    }
    public private(set) var problem: Draft.Problem?

    /// Live, the contact starts when you leave the Call field. Otherwise you type the date and time.
    public var isLive = true {
        didSet {
            guard isLive != oldValue else { return }
            if !isLive { draft.setStart(startedAt ?? Date()) }
            startedAt = nil
            startedCall = ""
        }
    }
    public private(set) var startedAt: Date?
    private var startedCall = ""

    /// Goes up each time the cursor should return to the Call field, which the view then does.
    public private(set) var cursorRequests = 0

    /// Starts on the band and mode of the last contact, so that you can carry on where you stopped.
    public init(after last: QSO? = nil) {
        draft = Draft()
        if let last {
            draft.band = last.band
            draft.mode = last.mode
        }
    }

    /// Call when the cursor leaves a field.
    public func finished(_ field: Draft.Field?, at now: Date = Date()) {
        draft.tidy()
        // A different call is a different contact, so it starts the clock again.
        guard field == .call, draft.call != startedCall else { return }
        startedCall = draft.call
        startedAt = draft.call.isEmpty ? nil : now
    }

    /// Fills in the bands, frequencies and mode you last used through this satellite.
    public func use(satellite: String, from logbook: Logbook) {
        draft.satellite = satellite
        guard let last = logbook.lastContact(via: satellite) else { return }
        draft.band = last.band
        draft.frequency = last.frequency.map(Format.megahertz) ?? ""
        draft.mode = last.mode
        draft.rxBand = last.rxBand
        draft.rxFrequency = last.rxFrequency.map(Format.megahertz) ?? ""
    }

    /// Saves the contact and empties the form for the next one. If something needs fixing it returns the
    /// problem, and if the file can't be written it raises the log's alert. The form keeps its text both times.
    @discardableResult
    public func log(in logbook: Logbook, at now: Date = Date()) -> Draft.Problem? {
        draft.tidy()
        var complete = draft
        complete.use(logbook.station)
        if isLive { complete.setStart(startedAt ?? now) }
        do {
            try logbook.add(complete.contact())
            clear()
        } catch let found as Draft.Problem {
            // Your own call is entered in the station sheet, so this form has nothing to point at.
            problem = found.field == .stationCall ? nil : found
            return found
        } catch {
            logbook.alert = error.localizedDescription
        }
        return nil
    }

    public func clear() {
        draft.clearContact()
        problem = nil
        startedAt = nil
        startedCall = ""
        returnToCall()
    }

    public func returnToCall() {
        cursorRequests += 1
    }
}
