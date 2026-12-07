import Foundation
import PuzzleCore

/// Every pack shipped with the app, read from the catalogue file in the bundle.
/// Nothing about the packs (how many, how large, which are free) is fixed in code.
@MainActor @Observable
final class Library {
    struct Shelf: Identifiable {
        let entry: Catalog.Entry
        let pack: Pack
        var id: String { entry.id }
        var isFree: Bool { entry.free }
    }

    let unlockProductID: String
    let shelves: [Shelf]

    init(bundle: Bundle = .main) {
        let decoder = JSONDecoder()
        guard let url = bundle.url(forResource: "catalog", withExtension: "json"),
              let catalog = try? decoder.decode(Catalog.self, from: Data(contentsOf: url))
        else {
            unlockProductID = ""
            shelves = []
            return
        }
        unlockProductID = catalog.unlockProductID
        shelves = catalog.packs.compactMap { entry in
            guard let url = bundle.url(forResource: entry.file, withExtension: "json"),
                  let pack = try? decoder.decode(Pack.self, from: Data(contentsOf: url)),
                  !pack.levels.isEmpty
            else { return nil }
            return Shelf(entry: entry, pack: pack)
        }
    }

    func shelf(_ id: String) -> Shelf? {
        shelves.first { $0.id == id }
    }

    var totalLevels: Int {
        shelves.reduce(0) { $0 + $1.pack.levels.count }
    }
}

/// Where the player is in the app.
enum Route: Hashable {
    case pack(String)
    case level(pack: String, index: Int)
}
