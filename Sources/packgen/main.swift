import Foundation
import PuzzleCore

let usage = """
    packgen: generate packs of logic-solvable levels.

    Build every pack the app ships from a recipe file:
      packgen --recipe <recipe.json> --out-dir <folder>

    Add a recipe's packs to the ones already in the folder. Those stay as they are, and
    nothing new repeats a puzzle in them:
      packgen --recipe <recipe.json> --out-dir <folder> --add

    Or generate one ad-hoc pack:
      --name <text>          pack name (default "Pack")
      --geometry <kind>      square or hex (default square)
      --sizes <n,n,...>      board sizes; for hex, cells along each edge (default 7)
      --count <n>            levels per size (default 10)
      --difficulty <d,...>   easy, medium, hard, expert (default: any)
      --shapes <n>           template shapes stamped into each level; square only (default 0)
      --single-cells <n>     one-cell regions allowed in each level (default 1)
      --seed <n>             random seed; the same seed gives the same pack (default 1)
      --out <path>           write the pack as JSON
      --preview <path>       write a web page that draws every level and lets you play it
      --print                print each board (capital letter = queen)
    """

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data((message + "\n\n" + usage + "\n").utf8))
    exit(2)
}

func log(_ message: String) {
    FileHandle.standardError.write(Data((message + "\n").utf8))
}

/// One run of similar levels inside a pack.
struct Segment: Codable {
    var geometry: Layout.Kind
    var size: Int
    var count: Int
    var difficulty: [Difficulty]?
    var shapes: Int?
    /// Skip levels easier than this score (0 means solvable by single-cell steps alone).
    var minScore: Int?
    /// How many one-cell regions a level may have (default 1).
    var maxSingleCells: Int?

    var layout: Layout {
        switch geometry {
        case .hex:
            guard (3...8).contains(size) else { fail("hex sizes must be 3...8") }
            guard (shapes ?? 0) == 0 else { fail("shapes are not available for hex boards") }
            return .hex(side: size)
        case .square:
            guard (4...16).contains(size) else { fail("square sizes must be 4...16") }
            return .square(size: size)
        }
    }
}

struct PackRecipe: Codable {
    var id: String
    var name: String
    var subtitle: String
    var free: Bool
    var segments: [Segment]
}

struct Recipe: Codable {
    var seed: UInt64
    var unlockProductID: String
    var packs: [PackRecipe]
}

/// What has been made so far, so that nothing is made twice.
struct Seen {
    /// Finds a repeat even when it is turned or mirrored, and boards with the same queen
    /// positions. Off for the first recipe, whose packs were made without it.
    var strict = false
    private var puzzles = Set<Puzzle>()
    private var answers = Set<[Int]>()

    init(strict: Bool) {
        self.strict = strict
    }

    /// Notes a puzzle. Returns false if it repeats an earlier one.
    mutating func insert(_ puzzle: Puzzle, solution: [Int]) -> Bool {
        guard strict else { return puzzles.insert(puzzle).inserted }
        let layout = puzzle.layout
        let answer = [layout.kind == .hex ? 1 : 0, layout.size] + solution
        let reduced = puzzle.symmetryReduced()
        guard !puzzles.contains(reduced), !answers.contains(answer) else { return false }
        puzzles.insert(reduced)
        answers.insert(answer)
        return true
    }

    /// Notes the levels of a shipped pack, which may share queen positions with each other.
    mutating func add(shipped pack: Pack) {
        for level in pack.levels {
            guard let puzzle = level.puzzle else { fail("level \(level.id) of \(pack.id) is damaged") }
            puzzles.insert(puzzle.symmetryReduced())
            answers.insert([level.geometry == .hex ? 1 : 0, level.size] + level.solutionCells(in: puzzle.layout))
        }
    }
}

/// Generates one segment. Every level is re-checked by brute force before it is accepted.
func makeLevels(_ segment: Segment, using rng: inout SeededRNG, seen: inout Seen) -> [Level] {
    let layout = segment.layout
    var options = PuzzleGenerator.Options(layout: layout)
    options.shapeCount = segment.shapes ?? 0
    options.maxSingleCellRegions = segment.maxSingleCells ?? options.maxSingleCellRegions
    if let wanted = segment.difficulty {
        options.difficulties = Set(wanted)
    }

    var made: [PuzzleGenerator.Output] = []
    var attempts = 0
    let start = Date()
    while made.count < segment.count {
        guard let level = PuzzleGenerator.generate(options, using: &rng) else {
            log("  gave up after \(options.maxAttempts) attempts on one level")
            break
        }
        attempts += level.attempts
        guard level.analysis.score >= (segment.minScore ?? 0), seen.insert(level.puzzle, solution: level.solution) else { continue }
        guard PuzzleSolver.solutions(level.puzzle, limit: 2) == [level.solution] else {
            fail("internal error: a generated board does not have exactly one solution")
        }
        made.append(level)
    }
    let seconds = Date().timeIntervalSince(start)
    let byDifficulty = Difficulty.allCases.map { d in
        "\(d.rawValue) \(made.filter { $0.difficulty == d }.count)"
    }.joined(separator: ", ")
    log(String(
        format: "  %@ size %d: %d levels, %d boards tried, %.0f ms per level  [%@]",
        segment.geometry.rawValue, segment.size, made.count, attempts,
        made.isEmpty ? 0 : seconds / Double(made.count) * 1000, byDifficulty))

    made.sort { ($0.difficulty, $0.analysis.score) < ($1.difficulty, $1.analysis.score) }
    return made.map { level in
        // Store each queen as its position within its row, counted from the left.
        let positions = zip(layout.rows, level.solution).map { row, cell in row.firstIndex(of: cell)! }
        return Level(
            id: 0, geometry: segment.geometry, size: segment.size, regions: level.puzzle.rows,
            solution: positions, difficulty: level.difficulty, score: level.analysis.score,
            shapes: level.shapes)
    }
}

func write(_ data: Data, to url: URL, describing what: String) {
    do {
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url)
        log("wrote \(what) to \(url.path)")
    } catch {
        fail("could not write \(url.path): \(error.localizedDescription)")
    }
}

func printBoard(_ level: Level) {
    let shapes = level.shapes.isEmpty ? "" : "  shapes: " + level.shapes.joined(separator: ", ")
    print("#\(level.id)  \(level.geometry.rawValue) \(level.size)  \(level.difficulty.rawValue)  score \(level.score)\(shapes)")
    for (row, text) in level.regions.enumerated() {
        let hex = level.geometry == .hex
        let indent = String(repeating: " ", count: hex ? abs(row - (level.size - 1)) : 0)
        let cells = text.enumerated().map { i, ch in level.solution[row] == i ? Character(ch.uppercased()) : ch }
        print(indent + (hex ? cells.map(String.init).joined(separator: " ") : String(cells)))
    }
    print("")
}

/// Builds every pack in a recipe, plus the catalogue that lists them. When adding, the packs
/// already in the folder are kept and listed first.
func build(recipePath: String, outDir: String, adding: Bool) {
    let recipe: Recipe
    do {
        recipe = try JSONDecoder().decode(Recipe.self, from: Data(contentsOf: URL(fileURLWithPath: recipePath)))
    } catch {
        fail("could not read recipe \(recipePath): \(error)")
    }
    var rng = SeededRNG(seed: recipe.seed)
    var seen = Seen(strict: adding)
    let folder = URL(fileURLWithPath: outDir)
    var entries: [Catalog.Entry] = []
    do {
        if adding {
            let catalog = try JSONDecoder().decode(
                Catalog.self, from: Data(contentsOf: folder.appendingPathComponent("catalog.json")))
            guard catalog.unlockProductID == recipe.unlockProductID else { fail("the recipe has a different unlockProductID") }
            for entry in catalog.packs {
                if recipe.packs.contains(where: { $0.id == entry.id }) {
                    fail("\(entry.id) is already in \(outDir). Players' progress is keyed to it, so it is never replaced.")
                }
                seen.add(shipped: try Pack.decode(Data(contentsOf: folder.appendingPathComponent("\(entry.file).json"))))
            }
            entries = catalog.packs
        }
        for packRecipe in recipe.packs {
            log("\(packRecipe.name)")
            var levels: [Level] = []
            for segment in packRecipe.segments {
                for var level in makeLevels(segment, using: &rng, seen: &seen) {
                    level.id = levels.count + 1
                    levels.append(level)
                }
            }
            let wanted = packRecipe.segments.reduce(0) { $0 + $1.count }
            guard levels.count == wanted else { fail("\(packRecipe.name) has \(levels.count) of \(wanted) levels") }
            let pack = Pack(id: packRecipe.id, name: packRecipe.name, levels: levels)
            write(try pack.encoded(), to: folder.appendingPathComponent("\(packRecipe.id).json"),
                  describing: "\(levels.count) levels")
            entries.append(Catalog.Entry(
                id: packRecipe.id, name: packRecipe.name, subtitle: packRecipe.subtitle,
                file: packRecipe.id, free: packRecipe.free))
        }
        let catalog = Catalog(unlockProductID: recipe.unlockProductID, packs: entries)
        write(try catalog.encoded(), to: folder.appendingPathComponent("catalog.json"), describing: "catalogue")
    } catch {
        fail("could not encode: \(error.localizedDescription)")
    }
}

/// Generates a single pack from command-line options.
func adHoc(_ arguments: [String]) {
    var name = "Pack", geometry = Layout.Kind.square, sizes = [7], count = 10
    var difficulties: [Difficulty]?, shapes = 0, singles = 1, seed: UInt64 = 1
    var out: String?, preview: String?, printBoards = false
    var index = 0
    func value(for flag: String) -> String {
        index += 1
        guard index < arguments.count else { fail("\(flag) needs a value") }
        return arguments[index]
    }
    while index < arguments.count {
        let flag = arguments[index]
        switch flag {
        case "--name": name = value(for: flag)
        case "--geometry":
            guard let kind = Layout.Kind(rawValue: value(for: flag)) else { fail("--geometry must be square or hex") }
            geometry = kind
        case "--sizes", "--size":
            sizes = value(for: flag).split(separator: ",").map {
                guard let n = Int($0) else { fail("sizes must be whole numbers") }
                return n
            }
        case "--count":
            guard let n = Int(value(for: flag)), n > 0 else { fail("--count must be a positive number") }
            count = n
        case "--difficulty":
            difficulties = value(for: flag).split(separator: ",").map {
                guard let d = Difficulty(rawValue: String($0)) else { fail("unknown difficulty \($0)") }
                return d
            }
        case "--shapes":
            guard let n = Int(value(for: flag)), n >= 0 else { fail("--shapes must be 0 or more") }
            shapes = n
        case "--single-cells":
            guard let n = Int(value(for: flag)), n >= 0 else { fail("--single-cells must be 0 or more") }
            singles = n
        case "--seed":
            guard let n = UInt64(value(for: flag)) else { fail("--seed must be a whole number") }
            seed = n
        case "--out": out = value(for: flag)
        case "--preview": preview = value(for: flag)
        case "--print": printBoards = true
        default: fail("unknown option \(flag)")
        }
        index += 1
    }

    var rng = SeededRNG(seed: seed)
    var seen = Seen(strict: true)
    var levels: [Level] = []
    for size in sizes {
        let segment = Segment(
            geometry: geometry, size: size, count: count, difficulty: difficulties,
            shapes: shapes, minScore: nil, maxSingleCells: singles)
        for var level in makeLevels(segment, using: &rng, seen: &seen) {
            level.id = levels.count + 1
            levels.append(level)
            if printBoards { printBoard(level) }
        }
    }
    let pack = Pack(id: name.lowercased().replacingOccurrences(of: " ", with: "-"), name: name, levels: levels)
    do {
        if let out {
            write(try pack.encoded(pretty: true), to: URL(fileURLWithPath: out), describing: "\(levels.count) levels")
        }
        if let preview {
            write(Data(try previewHTML(for: pack).utf8), to: URL(fileURLWithPath: preview), describing: "preview page")
        }
    } catch {
        fail("could not encode the pack: \(error.localizedDescription)")
    }
}

let arguments = Array(CommandLine.arguments.dropFirst())
if arguments.contains("--help") || arguments.contains("-h") {
    print(usage)
} else if let at = arguments.firstIndex(of: "--recipe") {
    guard at + 1 < arguments.count, let dir = arguments.firstIndex(of: "--out-dir"), dir + 1 < arguments.count else {
        fail("--recipe needs a file, and --out-dir a folder")
    }
    build(recipePath: arguments[at + 1], outDir: arguments[dir + 1], adding: arguments.contains("--add"))
} else {
    adHoc(arguments)
}
