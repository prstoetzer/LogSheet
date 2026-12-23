# LogSheet

A simple amateur radio log for macOS, written in SwiftUI. It logs contacts from the keyboard, keeps them in a searchable table and exports them to ADIF 3.1.7. Nothing else needs to be installed.

## Build

You need macOS 14 or later with Xcode or the Command Line Tools.

```sh
git clone https://github.com/prstoetzer/LogSheet.git
cd LogSheet
./build-app.sh
open build/LogSheet.app
```

Drag `LogSheet.app` to Applications to keep it. To work on the code, open `Package.swift` in Xcode. `swift test` runs the tests and needs Xcode.

## Use

The first launch asks for your callsign, grid and power. They are saved with each contact you log. Click them at the bottom left of the window to change them, for example when you move to a new grid.

- **Log a contact.** Type the call, press Tab to move along the row, and press Return from any field to log it. The line under the form says when you last worked that station.
- **Time.** All times are UTC. A contact starts when you leave the Call field. To enter older contacts, turn off **Live** and type the date and time.
- **Band and frequency.** Typing a frequency in MHz picks the band, and you can leave the frequency out. Band, frequency, mode and satellite stay set for the next contact.
- **Satellites.** Type the satellite's name. The band becomes the uplink, and you can add the downlink. The arrow beside the field lists satellites already in your log, and choosing one brings back the bands, frequencies and mode you last used through it.
- **Grid lines.** For a station on a line or corner, enter two or four grids, such as `FN31,FN32`.
- **Edit and delete.** Double-click a contact to edit it. Select contacts and press Delete to remove them.
- **Export.** File ▸ Export Log to ADIF… (⌘E) exports everything. Export Selected Contacts to ADIF… (⇧⌘E) exports the selection, so you can search first, press ⌘A in the table, and export just those.

## What the ADIF file contains

| In LogSheet | ADIF fields |
|---|---|
| Date and time | `QSO_DATE`, `TIME_ON` |
| Call, reports, name, QTH, comment | `CALL`, `RST_SENT`, `RST_RCVD`, `NAME`, `QTH`, `COMMENT` |
| Band, frequency | `BAND`, `FREQ` |
| Mode | `MODE`, and `SUBMODE` where ADIF uses one (FT4 is `MFSK` with submode `FT4`) |
| Grid | `GRIDSQUARE`, or `VUCC_GRIDS` for two or four grids |
| Satellite and downlink | `PROP_MODE` = `SAT`, `SAT_NAME`, `BAND_RX`, `FREQ_RX` |
| Your station | `STATION_CALLSIGN`, `MY_GRIDSQUARE` or `MY_VUCC_GRIDS`, `TX_PWR` |

An `.adi` file may hold only plain ASCII, so accented letters lose their accents in the export (José becomes Jose). The log itself keeps them.

## Where the log is

`~/Library/Application Support/LogSheet/Log.json`, a readable text file that is saved after every change. Copy it to back up the log or move it to another Mac.

## Code

- `Sources/LogCore`: contacts, validation, ADIF and the log file. It has no interface code, and the tests cover it.
- `Sources/LogSheet`: the SwiftUI app.
- `.github/workflows/build.yml`: builds the app on macOS 15 and 27, runs the tests, and logs contacts from the keyboard.

## License

MIT. See [LICENSE](LICENSE).
