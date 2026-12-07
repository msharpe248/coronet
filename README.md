# Coronet

A queens logic puzzle for iPhone, iPad and Mac, on square and hexagon boards.

Place one queen in every row, every column and every colored region, with no two queens touching. On hexagon boards the lines run in three directions instead of rows and columns. Every puzzle has exactly one solution and can be solved by reasoning alone.

## What is here

| Folder | Contents |
|---|---|
| `App/` | The SwiftUI app (one target for iOS, iPadOS and macOS). Open `App/Coronet.xcodeproj` in Xcode. |
| `Sources/PuzzleCore` | The puzzle model, the logic solver and the generator. |
| `Sources/packgen` | A command-line tool that generates puzzle packs. |
| `Packs/recipe.json` | The recipe the shipped packs were generated from. |
| `Tests/` | Unit tests for the solver and generator. |
| `Tools/screenshots.sh` | Takes the App Store screenshots from a demo build. |
| `store-assets/` | Store listing, privacy policy, terms, support page, brand notes and screenshots. |

## Building

- The app: open `App/Coronet.xcodeproj` and run the `Coronet` scheme.
- The tests: `swift test` from this folder.

The packs shipped in `App/Coronet/Resources/Packs` are fixed. Players' progress is keyed to them, so do not regenerate them.

## Support

Questions and bug reports: please open an issue in this repository.

## License

See [LICENSE](LICENSE). The source is available for non-commercial use.
