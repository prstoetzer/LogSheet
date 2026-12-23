/// The modes offered in the form. Raw values are what the app shows and saves;
/// `adif` is how ADIF spells each one.
public enum Mode: String, CaseIterable, Codable, Sendable {
    case ssb = "SSB", cw = "CW", fm = "FM", am = "AM"
    case ft8 = "FT8", ft4 = "FT4", ft2 = "FT2", js8 = "JS8", q65 = "Q65", msk144 = "MSK144", jt65 = "JT65"
    case rtty = "RTTY", psk31 = "PSK31", olivia = "Olivia", vara = "VARA HF", packet = "Packet", sstv = "SSTV"
    case freeDV = "FreeDV", m17 = "M17", dmr = "DMR", dstar = "D-STAR", c4fm = "C4FM"

    /// ADIF files many digital modes as a submode of a broader mode: FT4, for one, is MFSK/FT4.
    public var adif: (mode: String, submode: String?) {
        switch self {
        case .ssb: return ("SSB", nil)
        case .cw: return ("CW", nil)
        case .fm: return ("FM", nil)
        case .am: return ("AM", nil)
        case .ft8: return ("FT8", nil)
        case .ft4: return ("MFSK", "FT4")
        case .ft2: return ("MFSK", "FT2")
        case .js8: return ("MFSK", "JS8")
        case .q65: return ("MFSK", "Q65")
        case .msk144: return ("MSK144", nil)
        case .jt65: return ("JT65", nil)
        case .rtty: return ("RTTY", nil)
        case .psk31: return ("PSK", "PSK31")
        case .olivia: return ("OLIVIA", nil)
        case .vara: return ("DYNAMIC", "VARA HF")
        case .packet: return ("PKT", nil)
        case .sstv: return ("SSTV", nil)
        case .freeDV: return ("DIGITALVOICE", "FREEDV")
        case .m17: return ("DIGITALVOICE", "M17")
        case .dmr: return ("DIGITALVOICE", "DMR")
        case .dstar: return ("DIGITALVOICE", "DSTAR")
        case .c4fm: return ("DIGITALVOICE", "C4FM")
        }
    }

    /// The report to start with. Weak-signal modes exchange dB figures, so those start empty.
    public var usualReport: String {
        switch self {
        case .ssb, .fm, .am, .freeDV, .m17, .dmr, .dstar, .c4fm: return "59"
        case .cw, .rtty, .psk31, .olivia, .packet: return "599"
        case .sstv: return "595"
        case .ft8, .ft4, .ft2, .js8, .q65, .msk144, .jt65, .vara: return ""
        }
    }
}
