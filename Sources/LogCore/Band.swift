/// The bands of the ADIF 3.1.7 Band enumeration. Raw values are the ADIF names.
public enum Band: String, CaseIterable, Codable, Sendable {
    case m2190 = "2190m", m630 = "630m", m560 = "560m", m160 = "160m", m80 = "80m", m60 = "60m"
    case m40 = "40m", m30 = "30m", m20 = "20m", m17 = "17m", m15 = "15m", m12 = "12m", m10 = "10m"
    case m8 = "8m", m6 = "6m", m5 = "5m", m4 = "4m", m2 = "2m", m1_25 = "1.25m"
    case cm70 = "70cm", cm33 = "33cm", cm23 = "23cm", cm13 = "13cm", cm9 = "9cm", cm6 = "6cm"
    case cm3 = "3cm", cm1_25 = "1.25cm"
    case mm6 = "6mm", mm4 = "4mm", mm2_5 = "2.5mm", mm2 = "2mm", mm1 = "1mm", submm = "submm"

    /// Band edges in MHz, as ADIF defines them. These are wider than some countries' allocations.
    public var edges: ClosedRange<Double> {
        switch self {
        case .m2190: return 0.1357...0.1378
        case .m630: return 0.472...0.479
        case .m560: return 0.501...0.504
        case .m160: return 1.8...2.0
        case .m80: return 3.5...4.0
        case .m60: return 5.06...5.45
        case .m40: return 7.0...7.3
        case .m30: return 10.1...10.15
        case .m20: return 14.0...14.35
        case .m17: return 18.068...18.168
        case .m15: return 21.0...21.45
        case .m12: return 24.89...24.99
        case .m10: return 28.0...29.7
        case .m8: return 40...45
        case .m6: return 50...54
        case .m5: return 54.000001...69.9
        case .m4: return 70...71
        case .m2: return 144...148
        case .m1_25: return 222...225
        case .cm70: return 420...450
        case .cm33: return 902...928
        case .cm23: return 1240...1300
        case .cm13: return 2300...2450
        case .cm9: return 3300...3500
        case .cm6: return 5650...5925
        case .cm3: return 10_000...10_500
        case .cm1_25: return 24_000...24_250
        case .mm6: return 47_000...47_200
        case .mm4: return 75_500...81_000
        case .mm2_5: return 119_980...123_000
        case .mm2: return 134_000...149_000
        case .mm1: return 241_000...250_000
        case .submm: return 300_000...7_500_000
        }
    }

    /// The band that holds a frequency in MHz, if any does.
    public init?(containing megahertz: Double) {
        guard let band = Band.allCases.first(where: { $0.edges.contains(megahertz) }) else { return nil }
        self = band
    }
}
