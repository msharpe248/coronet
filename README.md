# Coronet

A queens logic puzzle for iPhone, iPad and Mac, on square and hexagon boards.

Place one queen in every row, every column and every colored region, with no two queens touching. On hexagon boards the lines run in three directions instead of rows and columns. Every puzzle has exactly one solution and can be solved by reasoning alone.

## What is here

| Folder | Contents |
|---|---|
| `App/` | The SwiftUI app (one target for iOS, iPadOS and macOS). Open `App/Coronet.xcodeproj` in Xcode. |
| `Sources/PuzzleCore` | The puzzle model, the logic solver and the generator. |
| `Sources/packgen` | A command-line tool that generates puzzle packs. |
| `Packs/recipe.json` | The recipe the packs of version 1.0 were generated from. |
| `Packs/recipe-2.json` | The recipe for the 600 puzzles added after it. |
| `Tests/` | Unit tests for the solver and generator. |
| `Tools/screenshots.sh` | Takes the App Store screenshots from a demo build. |
| `store-assets/` | Store listing, privacy policy, terms, support page, brand notes and screenshots. |

## Building

- The app: open `App/Coronet.xcodeproj` and run the `Coronet` scheme.
- The tests: `swift test` from this folder.

The packs shipped in `App/Coronet/Resources/Packs` are fixed. Players' progress is keyed to them, so do not regenerate them.

To add packs, write a new recipe and run:

```
swift run -c release packgen --recipe Packs/<recipe>.json --out-dir App/Coronet/Resources/Packs --add
```

`--add` leaves the packs already there alone and makes nothing that repeats a puzzle in them, even turned or mirrored, or with the same queen positions. Give each segment `"maxSingleCells": 0` to keep out one-cell regions, which give a queen away.

## Support

Questions and bug reports: please open an issue in this repository.

## License

See [LICENSE](LICENSE). The source is available for non-commercial use.
