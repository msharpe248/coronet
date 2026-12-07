import Foundation
import PuzzleCore

/// What the player has put in a cell.
enum Mark: UInt8, Codable {
    case empty, cross, queen
}

/// What a cell shows. A dot is an automatic cross: the cell is ruled out by a queen on the board.
enum Shown: Equatable {
    case none, cross, dot, queen, clash
}

/// A hint: one deduction, the cells it is about, and what it lets the player do.
struct Hint: Equatable {
    enum Action: Equatable {
        case place(Int)
        case cross([Int])
        case clear(Int)
    }

    let message: String
    /// Every cell of the lines and regions the reasoning uses. Other cells are dimmed.
    let focus: Set<Int>
    /// Each line the reasoning uses, as its two end cells. Drawn as a band across the board,
    /// so "the marked line" is never confused with a region.
    var bands: [[Int]] = []
    /// The cells the hint changes.
    let targets: Set<Int>
    let action: Action
}

/// One level being played.
@MainActor @Observable
final class GameSession {
    let packID: String
    let level: Level
    let puzzle: Puzzle
    let geometry: BoardGeometry

    private let peers: [[Int]]
    private let solution: Set<Int>

    private(set) var marks: [Mark]
    /// For each cell, how many queens on the board rule it out.
    private(set) var attackers: [Int]
    private(set) var solved = false
    /// The most recently placed queen; automatic crosses ripple outward from it.
    private(set) var lastQueen: Int?
    private(set) var hintsUsed = 0
    private var undoStack: [[(cell: Int, was: Mark)]] = []
    private var stroke: (erasing: Bool, changes: [(cell: Int, was: Mark)])?

    var autoCross: Bool
    var hint: Hint?
    var elapsed: TimeInterval

    init?(packID: String, level: Level, record: LevelRecord, autoCross: Bool) {
        guard let puzzle = level.puzzle else { return nil }
        self.packID = packID
        self.level = level
        self.puzzle = puzzle
        self.autoCross = autoCross
        geometry = BoardGeometry(puzzle: puzzle)
        peers = puzzle.peers()
        solution = Set(level.solutionCells(in: puzzle.layout))
        let count = puzzle.layout.cellCount
        if let saved = record.marks, saved.count == count {
            marks = saved.map { Mark(rawValue: $0) ?? .empty }
            elapsed = record.elapsed ?? 0
            hintsUsed = record.hints ?? 0
        } else {
            marks = [Mark](repeating: .empty, count: count)
            elapsed = 0
        }
        attackers = [Int](repeating: 0, count: count)
        recount()
    }

    // MARK: What the board shows

    var queenCount: Int { marks.filter { $0 == .queen }.count }
    var queensNeeded: Int { puzzle.layout.queenCount }
    var canUndo: Bool { !undoStack.isEmpty && !solved }
    var canReset: Bool { !solved && marks.contains { $0 != .empty } }

    func shown(_ cell: Int) -> Shown {
        switch marks[cell] {
        case .queen: return attackers[cell] > 0 ? .clash : .queen
        case .cross: return .cross
        // While a hint is showing, cells ruled out by queens are always marked, because the
        // hint talks about the cells that are still open.
        case .empty: return (autoCross || hint != nil) && attackers[cell] > 0 ? .dot : .none
        }
    }

    /// Distance from the last placed queen, in cell widths. Sets the ripple delay of automatic crosses.
    func distanceFromLastQueen(_ cell: Int) -> Double {
        guard let lastQueen else { return 0 }
        let a = geometry.centers[cell], b = geometry.centers[lastQueen]
        return hypot(a.x - b.x, a.y - b.y) / geometry.cellWidth
    }

    // MARK: Moves

    /// A tap steps a cell through empty, cross, queen.
    func tap(_ cell: Int) {
        let next: Mark = switch marks[cell] {
        case .empty: .cross
        case .cross: .queen
        case .queen: .empty
        }
        commit([(cell, next)])
    }

    /// Press and hold puts a queen straight down, or lifts one.
    func toggleQueen(_ cell: Int) {
        commit([(cell, marks[cell] == .queen ? .empty : .queen)])
    }

    /// Dragging paints crosses over empty cells, or wipes crosses if the drag began on one.
    func beginStroke(at cell: Int) {
        guard !solved, marks[cell] != .queen else { return }
        stroke = (erasing: marks[cell] == .cross, changes: [])
        continueStroke(at: cell)
    }

    func continueStroke(at cell: Int) {
        guard var current = stroke else { return }
        let from: Mark = current.erasing ? .cross : .empty
        guard marks[cell] == from else { return }
        current.changes.append((cell, from))
        marks[cell] = current.erasing ? .empty : .cross
        stroke = current
        hint = nil
    }

    func endStroke() {
        if let stroke, !stroke.changes.isEmpty {
            undoStack.append(stroke.changes)
        }
        stroke = nil
    }

    func undo() {
        guard !solved, let changes = undoStack.popLast() else { return }
        for change in changes.reversed() {
            marks[change.cell] = change.was
        }
        hint = nil
        recount()
    }

    /// Wipes every queen and cross. It is one undo step, so a reset by mistake can be taken back.
    /// The timer keeps running.
    func reset() {
        guard !solved else { return }
        let changes = marks.indices.filter { marks[$0] != .empty }.map { (cell: $0, to: Mark.empty) }
        commit(changes)
    }

    private func commit(_ changes: [(cell: Int, to: Mark)]) {
        guard !solved, !changes.isEmpty else { return }
        var undone: [(cell: Int, was: Mark)] = []
        for change in changes where marks[change.cell] != change.to {
            undone.append((change.cell, marks[change.cell]))
            marks[change.cell] = change.to
            if change.to == .queen {
                lastQueen = change.cell
            }
        }
        guard !undone.isEmpty else { return }
        undoStack.append(undone)
        hint = nil
        recount()
    }

    /// Recomputes which cells the queens rule out. Automatic crosses are never stored: they
    /// follow from the queens on the board, so removing a queen removes exactly its own.
    private func recount() {
        var counts = [Int](repeating: 0, count: marks.count)
        var queens = 0
        for cell in marks.indices where marks[cell] == .queen {
            queens += 1
            for other in peers[cell] {
                counts[other] += 1
            }
        }
        attackers = counts
        let clash = marks.indices.contains { marks[$0] == .queen && counts[$0] > 0 }
        solved = queens == queensNeeded && !clash
    }

    // MARK: Hints

    /// Finds the easiest next deduction from what is on the board, or points out a mistake first.
    func requestHint() {
        guard !solved else { return }
        hintsUsed += 1
        let queens = marks.indices.filter { marks[$0] == .queen }
        let crossed = marks.indices.filter { marks[$0] == .cross }
        if let wrong = queens.first(where: { !solution.contains($0) }) {
            hint = Hint(message: "This queen cannot stay here.", focus: [wrong], targets: [wrong], action: .clear(wrong))
            return
        }
        if let wrong = crossed.first(where: { solution.contains($0) }) {
            hint = Hint(message: "This cross is a mistake. The cell is still possible.", focus: [wrong], targets: [wrong], action: .clear(wrong))
            return
        }
        guard let step = PuzzleSolver.nextStep(puzzle, queens: queens, crossed: crossed) else {
            hint = nil
            return
        }
        hint = describe(step)
    }

    func applyHint() {
        guard let hint else { return }
        switch hint.action {
        case .place(let cell): commit([(cell, .queen)])
        case .cross(let cells): commit(cells.filter { marks[$0] == .empty }.map { ($0, Mark.cross) })
        case .clear(let cell): commit([(cell, .empty)])
        }
    }

    private func describe(_ step: Step) -> Hint {
        let isRegion: (UnitRef) -> Bool = { $0.family == self.puzzle.regionFamily }
        func cells(_ units: [UnitRef]) -> Set<Int> {
            Set(units.flatMap { puzzle.cells(in: $0) })
        }
        /// The two end cells of each line among the units.
        func bands(_ units: [UnitRef]) -> [[Int]] {
            units.filter { !isRegion($0) }.map { unit in
                let line = puzzle.cells(in: unit)
                let x = line.map { geometry.centers[$0].x }, y = line.map { geometry.centers[$0].y }
                let spread = (x.max()! - x.min()!) >= (y.max()! - y.min()!)
                let sorted = line.sorted {
                    spread ? geometry.centers[$0].x < geometry.centers[$1].x : geometry.centers[$0].y < geometry.centers[$1].y
                }
                return [sorted.first!, sorted.last!]
            }
        }
        /// "region", "marked row", "3 marked lines" and so on.
        func name(_ units: [UnitRef]) -> String {
            guard let first = units.first else { return "cells" }
            let word = isRegion(first) ? "region" : puzzle.layout.kind == .square ? (first.family == 0 ? "row" : "column") : "line"
            let marked = isRegion(first) ? "" : "marked "
            return units.count == 1 ? "\(marked)\(word)" : "\(units.count) \(marked)\(word)s"
        }

        if let cell = step.placement, let unit = step.units.first {
            let place = isRegion(unit) ? "in this region" : "on the \(name([unit]))"
            return Hint(
                message: "Only one open cell is left \(place), so a queen goes there.",
                focus: cells([unit]), bands: bands([unit]), targets: [cell], action: .place(cell))
        }
        let targets = Set(step.eliminations)
        if step.technique == .attack, let victim = step.within.first {
            let place = isRegion(victim) ? "this region" : "the \(name([victim]))"
            return Hint(
                message: "A queen in the circled cell would leave \(place) with no open cell, so the circled cell can be crossed out.",
                focus: cells([victim]).union(targets), bands: bands([victim]), targets: targets,
                action: .cross(step.eliminations))
        }

        // `units` only have open cells inside `within`, so `within` holds exactly their queens.
        let inner = step.units, outer = step.within
        let one = inner.count == 1
        let message: String
        switch (inner.first.map(isRegion) ?? false, outer.first.map(isRegion) ?? false) {
        case (true, false):
            message = one
                ? "Every open cell of this region is on the \(name(outer)). Its queen must go there, so the other cells on the \(name(outer)) can be crossed out."
                : "These \(inner.count) regions only have open cells on the \(name(outer)). Their queens will fill those, so the other cells there can be crossed out."
        case (false, true):
            message = one
                ? "Every open cell on the \(name(inner)) is in this one region. So the region's queen must be on that line, and the region's other cells can be crossed out."
                : "The \(name(inner)) only have open cells in these \(outer.count) regions. Those regions' queens must be on them, so their other cells can be crossed out."
        default:
            message = "The \(name(inner)) only have open cells where they cross the same \(outer.count) lines the other way. Their queens will take those, so the other cells there can be crossed out."
        }
        return Hint(
            message: message, focus: cells(inner).union(cells(outer)), bands: bands(inner + outer),
            targets: targets, action: .cross(step.eliminations))
    }

    // MARK: Saving

    var savedMarks: [UInt8] { marks.map(\.rawValue) }

    #if DEBUG
    /// Crosses out the given cells, to reproduce a position.
    func debugCross(_ cells: [Int]) {
        commit(cells.filter { marks.indices.contains($0) }.map { (cell: $0, to: Mark.cross) })
    }

    /// Places part of the solution, for screenshots.
    func debugFill(queens count: Int, crosses: Int) {
        let cells = level.solutionCells(in: puzzle.layout)
        var changes = cells.prefix(count).map { (cell: $0, to: Mark.queen) }
        let placed = cells.prefix(count)
        let free = marks.indices.reversed().filter { cell in
            !solution.contains(cell) && !placed.contains { peers[$0].contains(cell) }
        }
        changes += free.prefix(crosses).map { (cell: $0, to: Mark.cross) }
        commit(changes)
    }
    #endif
}
