# App Store Connect setup

Everything the app expects to find in App Store Connect. The identifiers must match exactly, because the app refers to them by these names.

## App record

| Field | Value |
|---|---|
| Bundle ID | `com.irendi.coronet` |
| Platforms | iOS and macOS, on the same app record. Sharing one record is what makes a single purchase cover iPhone, iPad and Mac. |
| Minimum systems | iOS 17, iPadOS 17, macOS 14 |
| Capabilities | Game Center, iCloud (key-value storage), In-App Purchase |

## In-app purchase

| Field | Value |
|---|---|
| Type | Non-consumable |
| Product ID | `com.irendi.coronet.unlockall` |
| Reference name | Unlock all packs |
| Display name (35 max) | `Unlock All Packs` |
| Description (55 max) | `Every puzzle pack, on iPhone, iPad and Mac.` |
| Price | {{PRICE}} |
| Family Sharing | Your choice. Non-consumables can be shared with a family. |

The purchase needs its own review screenshot: use `screenshots/iphone-6.9/04-packs.png`, or a picture of the unlock screen.

## Game Center

Turn Game Center on for both platforms, then add:

### Leaderboard

| Field | Value |
|---|---|
| Leaderboard ID | `coronet.solved` |
| Type | Classic |
| Name | Puzzles Solved |
| Score format | Integer |
| Submission type | Best score |
| Sort order | High to low |
| Unit | puzzle / puzzles |

### Achievements

The app reports each one as a percentage, so players see it fill up as they work through a pack. Apple allows at most 100 points for one achievement and 1000 across the game, so each is worth 100. The ten packs use all 1000 points: a pack added after these needs points taken from the others, or none.

| Achievement ID | Name | Before it is earned | Once earned | Points |
|---|---|---|---|---|
| `coronet.pack.first_steps` | First Steps | Solve every puzzle in First Steps. | You solved every puzzle in First Steps. | 100 |
| `coronet.pack.honeycomb` | Honeycomb | Solve every puzzle in Honeycomb. | You solved every puzzle in Honeycomb. | 100 |
| `coronet.pack.patchwork` | Patchwork | Solve every puzzle in Patchwork. | You solved every puzzle in Patchwork. | 100 |
| `coronet.pack.shapes` | Shapes | Solve every puzzle in Shapes. | You solved every puzzle in Shapes. | 100 |
| `coronet.pack.grand_boards` | Grand Boards | Solve every puzzle in Grand Boards. | You solved every puzzle in Grand Boards. | 100 |
| `coronet.pack.mosaic` | Mosaic | Solve every puzzle in Mosaic. | You solved every puzzle in Mosaic. | 100 |
| `coronet.pack.basalt` | Basalt | Solve every puzzle in Basalt. | You solved every puzzle in Basalt. | 100 |
| `coronet.pack.medley` | Medley | Solve every puzzle in Medley. | You solved every puzzle in Medley. | 100 |
| `coronet.pack.parquet` | Parquet | Solve every puzzle in Parquet. | You solved every puzzle in Parquet. | 100 |
| `coronet.pack.snowflake` | Snowflake | Solve every puzzle in Snowflake. | You solved every puzzle in Snowflake. | 100 |

Each achievement needs a picture. They are in `game-center/`, one per pack and named after it (`first-steps.png` and so on), 1024 × 1024 with no transparency. Game Center shows them in a circle. `Tools/achievement-icons.swift` draws them; add a picture there for any later pack.

A pack added in a later version needs an achievement with the ID `coronet.pack.` followed by the pack's ID, with any hyphen written as an underscore (App Store Connect allows only letters, digits, periods and underscores).

## App privacy

Answer **"No, we do not collect data from this app."**

Coronet has no analytics, ads or servers. Progress goes to the player's own iCloud storage and scores go to Game Center, both run by Apple and neither readable by us, so under Apple's definitions neither counts as data we collect. Check Apple's current definitions when you fill this in.

The app also ships a privacy manifest (`App/Coronet/PrivacyInfo.xcprivacy`) declaring that it collects nothing and uses the settings store only for its own settings.

## Export compliance

The app uses no encryption of its own. The project already declares this (`ITSAppUsesNonExemptEncryption` is `NO`), so App Store Connect will not ask on each upload.

## Notes for App Review

```
Coronet is a logic puzzle game. No account or sign-in is needed.

The first pack, First Steps (60 puzzles), is free. The non-consumable in-app purchase
com.irendi.coronet.unlockall unlocks the other nine packs. It can be bought from the
"Unlock all packs" button on the first screen and restored from Settings.

Game Center (one leaderboard, ten achievements) and iCloud sync are optional and the
game works without them.
```

## Screenshots

In `screenshots/`. Sizes are the ones App Store Connect accepts.

| Folder | For | Pixels |
|---|---|---|
| `iphone-6.9` | iPhone, large display | 1320 × 2868 |
| `iphone-6.3` | iPhone, medium display (the one size Apple requires) | 1206 × 2622 |
| `iphone-duo` | iPhone Duo, outer display | 1398 × 2034 |
| `iphone-duo-inner` | iPhone Duo, inner display (unfolded) | 2853 × 2007 |
| `ipad-13` | iPad 13-inch (required for iPad) | 2064 × 2752 |
| `mac` | Mac (required for Mac) | 1440 × 900 |

Up to 10 pictures can be uploaded per size, so upload the numbered ones. The `themes` folder inside each device folder has ten more, one per remaining theme, at the same size; swap one in if you would rather show a different look. To take them again after the app changes, run `Tools/screenshots.sh` from the repository.
