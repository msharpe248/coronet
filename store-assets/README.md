# Store assets

Everything needed for the App Store listing and for a website about Coronet.

| File | What it is |
|---|---|
| `privacy-policy.md` | Privacy policy. The App Store needs it at a public web address. |
| `terms-of-use.md` | Terms of use. |
| `support.md` | Support page: where to report problems, and common questions. |
| `website-copy.md` | Headline, feature text and pack table for a one-page site. |
| `app-store/listing.md` | Name, subtitle, description, keywords and the other listing fields. |
| `app-store/setup.md` | What to create in App Store Connect: the purchase, Game Center, privacy answers, review notes. |
| `brand/` | App icon, the crown as SVG, colors, type and tone of voice. |
| `screenshots/` | App Store screenshots for each device, at the sizes Apple accepts. |
| `game-center/` | The picture for each Game Center achievement, one per pack. |

## To fill in

These placeholders appear in the documents. Replace each one everywhere before publishing.

| Placeholder | Meaning |
|---|---|
| `{{DEVELOPER_NAME}}` | The person or company publishing the app, as it appears on the App Store. |
| `{{WEBSITE_URL}}` | Address of the website. |
| `{{CONTACT_EMAIL}}` | An address for privacy questions. If there is none, delete it from the last line of the privacy policy. |
| `{{EFFECTIVE_DATE}}` | The date the policy and terms take effect. |
| `{{JURISDICTION}}` | The country or state whose law governs the terms. |
| `{{PRICE}}` | Price of the unlock (in `app-store/setup.md`). |
| `{{COPYRIGHT_HOLDER}}` | In `LICENSE` at the top of the repository. |

## To decide

- **Future packs.** The terms say a later pack "may be included in your purchase or offered separately". If the purchase will always include future packs, say so in section 2 of the terms and in the listing; it is a selling point.
- **Legal review.** The privacy policy, the terms and the license were written to match what the app does, but they have not been reviewed by a lawyer.

## Screenshots

| Folder | For | Pixels |
|---|---|---|
| `screenshots/iphone-6.9` | iPhone, large display | 1320 × 2868 |
| `screenshots/iphone-6.3` | iPhone, medium display (the one size Apple requires) | 1206 × 2622 |
| `screenshots/iphone-duo` | iPhone Duo, outer display | 1398 × 2034 |
| `screenshots/iphone-duo-inner` | iPhone Duo, inner display (unfolded) | 2853 × 2007 |
| `screenshots/ipad-13` | iPad 13-inch | 2064 × 2752 |
| `screenshots/mac` | Mac | 1440 × 900 |

They are taken by `Tools/screenshots.sh`, which runs the app with made-up progress and saves nothing. Run it again whenever the app's look changes.

Each folder holds the numbered pictures for the store (ten, or nine on the Mac, which is as many as Apple takes per size) and a `themes` folder with one board in each of the ten themes the numbered pictures do not show. The `themes` pictures are the same size, so any of them can replace a numbered one.

The inner-display pictures are not retaken by a plain run of the script, because nothing on the command line can unfold the simulator. Run `Tools/screenshots.sh iphone-duo-inner` and unfold the "Coronet screenshots iPhone Duo" simulator in Xcode's Device Hub when it asks.
