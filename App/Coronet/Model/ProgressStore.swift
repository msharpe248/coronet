import Foundation
import PuzzleCore

/// What the player has done on one level.
struct LevelRecord: Codable, Equatable {
    var solved = false
    var bestTime: Double?
    /// Marks of an unfinished attempt, one per cell.
    var marks: [UInt8]?
    var elapsed: Double?
    var hints: Int?
    /// When this record last changed, in seconds since 1970. Decides which device's
    /// unfinished attempt wins when two devices disagree.
    var modified: Double?

    var inProgress: Bool {
        !solved && (marks?.contains { $0 != 0 } ?? false)
    }

    /// Combines the records of two devices. A level solved anywhere stays solved, the best
    /// time is the lower one, and the unfinished attempt comes from whichever changed last.
    func merged(with other: LevelRecord) -> LevelRecord {
        var result = (modified ?? 0) >= (other.modified ?? 0) ? self : other
        result.solved = solved || other.solved
        result.bestTime = [bestTime, other.bestTime].compactMap { $0 }.min()
        return result
    }
}

/// Saves progress to a file on this device and mirrors it to iCloud, so the same Apple
/// Account sees the same progress on iPhone, iPad and Mac.
///
/// iCloud needs the iCloud key-value capability; without it the mirror quietly does nothing.
@MainActor @Observable
final class ProgressStore {
    private(set) var records: [String: LevelRecord] = [:]
    private let url: URL
    private var pendingSave: Task<Void, Never>?
    private var unsentPacks = Set<String>()
    private let cloud = NSUbiquitousKeyValueStore.default
    private static let cloudPrefix = "progress."
    /// False in a demo run, which starts empty and never reads or writes real progress.
    private let persists: Bool

    init(persists: Bool = true) {
        self.persists = persists
        let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent(Bundle.main.bundleIdentifier ?? "Coronet", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        url = folder.appendingPathComponent("progress.json")
        guard persists else { return }
        if let data = try? Data(contentsOf: url),
           let saved = try? JSONDecoder().decode([String: LevelRecord].self, from: data) {
            records = saved
        }
        NotificationCenter.default.addObserver(
            forName: NSUbiquitousKeyValueStore.didChangeExternallyNotification, object: cloud, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.mergeFromCloud() }
        }
        cloud.synchronize()
        mergeFromCloud()
    }

    private func key(_ pack: String, _ level: Int) -> String {
        "\(pack)/\(level)"
    }

    func record(pack: String, level: Int) -> LevelRecord {
        records[key(pack, level)] ?? LevelRecord()
    }

    func update(pack: String, level: Int, _ change: (inout LevelRecord) -> Void) {
        var record = self.record(pack: pack, level: level)
        change(&record)
        guard records[key(pack, level)] != record else { return }
        record.modified = Date().timeIntervalSince1970
        records[key(pack, level)] = record
        unsentPacks.insert(pack)
        scheduleSave()
    }

    func solvedCount(in pack: Pack) -> Int {
        pack.levels.filter { record(pack: pack.id, level: $0.id).solved }.count
    }

    var totalSolved: Int {
        records.values.filter(\.solved).count
    }

    /// The first unsolved level of a pack, as an index into its levels.
    func nextUnsolved(in pack: Pack) -> Int? {
        pack.levels.firstIndex { !record(pack: pack.id, level: $0.id).solved }
    }

    /// Writes shortly after the last change, so a burst of taps is one write.
    private func scheduleSave() {
        pendingSave?.cancel()
        pendingSave = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(400))
            guard !Task.isCancelled else { return }
            self?.saveNow()
        }
    }

    func saveNow() {
        pendingSave?.cancel()
        guard persists else { return }
        if let data = try? JSONEncoder().encode(records) {
            try? data.write(to: url, options: .atomic)
        }
        sendToCloud()
    }

    // MARK: iCloud

    /// One iCloud value per pack: that pack's records, keyed by level number.
    private func packRecords(_ pack: String) -> [String: LevelRecord] {
        var result: [String: LevelRecord] = [:]
        for (key, record) in records where key.hasPrefix(pack + "/") {
            result[String(key.dropFirst(pack.count + 1))] = record
        }
        return result
    }

    private func sendToCloud() {
        guard !unsentPacks.isEmpty else { return }
        for pack in unsentPacks {
            if let data = try? JSONEncoder().encode(packRecords(pack)) {
                cloud.set(data, forKey: Self.cloudPrefix + pack)
            }
        }
        unsentPacks.removeAll()
        cloud.synchronize()
    }

    /// Folds in whatever other devices have saved, then sends back anything they are missing.
    private func mergeFromCloud() {
        var changedHere = false
        for (cloudKey, value) in cloud.dictionaryRepresentation where cloudKey.hasPrefix(Self.cloudPrefix) {
            guard let data = value as? Data,
                  let remote = try? JSONDecoder().decode([String: LevelRecord].self, from: data)
            else { continue }
            let pack = String(cloudKey.dropFirst(Self.cloudPrefix.count))
            for (level, theirs) in remote {
                let key = "\(pack)/\(level)"
                let mine = records[key]
                let merged = mine.map { $0.merged(with: theirs) } ?? theirs
                if merged != mine {
                    records[key] = merged
                    changedHere = true
                }
                if merged != theirs {
                    unsentPacks.insert(pack)
                }
            }
            // Levels played here that the other devices have not seen yet.
            if packRecords(pack).count > remote.count {
                unsentPacks.insert(pack)
            }
        }
        // Packs played here that iCloud has never seen.
        for key in records.keys {
            let pack = String(key.prefix { $0 != "/" })
            if cloud.object(forKey: Self.cloudPrefix + pack) == nil {
                unsentPacks.insert(pack)
            }
        }
        if changedHere || !unsentPacks.isEmpty {
            saveNow()
        }
    }

    #if DEBUG
    /// Marks a share of each pack as solved, for screenshots. Only for a store that does not persist.
    func fillForDemo(_ packs: [Pack]) {
        guard !persists else { return }
        let shares = [0.62, 0.3, 0.22, 0.14, 0.07]
        for (index, pack) in packs.enumerated() {
            let count = Int(Double(pack.levels.count) * shares[index % shares.count])
            for level in pack.levels.prefix(count) {
                records[key(pack.id, level.id)] = LevelRecord(solved: true, bestTime: Double(60 + (level.id * 37) % 240))
            }
        }
    }
    #endif
}
