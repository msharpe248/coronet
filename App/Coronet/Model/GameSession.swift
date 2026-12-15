import Foundation
import PuzzleCore

/// What the player has put in a cell.
enum Mark: UInt8, Codable {
    case empty, cross, queen
}

/// What a cell shows. A dot is an automatic cross: the cell is ruled out by a queen on the board.
/// A clash is a queen that breaks a rule; a wrong queen breaks none yet but is not in the solution.
enum Shown: Equatable {
    case none, cross, dot, queen, clash, wrong
}

/// What the Lines tool lights up.
enum Highlight: Equatable {
    /// Everything a queen in this cell would rule out: its lines, its region and the cells around it.
    case cell(Int)
    /// One row, column or diagonal.
    case line(UnitRef)
}

/// A hint: one deduction, the cells it is about, and what it lets the player do.
struct Hint: Equatable {
    enum Action: Equatable {
        case place(Int)
        case cross([Int])
        case clear(Int)
        case clearAll([Int])
        /// Show which marks are wrong, after Check has said that some are.
        case reveal
        /// Take back this many moves. If that uncovers a cross under the queen that stood in
        /// `cell`, the hint goes on to offer clearing it.
        case rewind(moves: Int, cell: Int?)
    }

    /// One button on the hint.
    struct Choice: Equatable {
        let title: String
        let action: Action
    }

    let message: String
    /// Every cell of the lines and regions the reasoning uses. Other cells are dimmed.
    let focus: Set<Int>
    /// Each line the reasoning uses, as its two end cells. Drawn as a band across the board,
    /// so "the marked line" is never confused with a region.
    var bands: [[Int]] = []
    /// The cells the hint changes.
    let targets: Set<Int>
    /// What the player can do about it. Most hints offer one thing.
    let choices: [Choice]
    /// True for a deduction. It talks about the cells still open, so the cells the queens rule
    /// out are marked while it shows, even with Auto-cross off.
    var showsOpenCells = false
}

extension Hint {
    init(message: String, focus: Set<Int>, bands: [[Int]] = [], targets: Set<Int>, action: Action) {
        self.init(message: message, focus: focus, bands: bands, targets: targets, choices: [Choice(title: "Apply", action: action)])
        showsOpenCells = true
    }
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
    /// Shows a queen that is not in the solution in red as soon as it is placed.
    var showMistakes: Bool
    var hint: Hint?
    /// True while the Lines tool is on. Touches then light up lines instead of marking cells.
    private(set) var linesOn = false
    var highlight: Highlight?
    var elapsed: TimeInterval

    init?(packID: String, level: Level, record: LevelRecord, autoCross: Bool, showMistakes: Bool = false) {
        guard let puzzle = level.puzzle else { return nil }
        self.packID = packID
        self.level = level
        self.puzzle = puzzle
        self.autoCross = autoCross
        self.showMistakes = showMistakes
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
        case .queen:
            if attackers[cell] > 0 { return .clash }
            return showMistakes && !solution.contains(cell) ? .wrong : .queen
        case .cross: return .cross
        case .empty: return (autoCross || hint?.showsOpenCells == true) && attackers[cell] > 0 ? .dot : .none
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

    // MARK: Lines

    /// Turns the Lines tool on or off. It and a hint are never on the board together.
    func setLines(_ on: Bool) {
        linesOn = on && !solved
        highlight = nil
        if linesOn {
            hint = nil
        }
    }

    /// The cells the highlight leaves lit; the rest of the board is dimmed.
    var highlightCells: Set<Int> {
        switch highlight {
        case nil: []
        case .cell(let cell): Set(peers[cell]).union([cell])
        case .line(let unit): Set(puzzle.cells(in: unit))
        }
    }

    /// The lines of the highlight, each as its two end cells.
    var highlightBands: [[Int]] {
        switch highlight {
        case nil: []
        case .cell(let cell): lines(through: cell).map { geometry.ends(of: $0) }
        case .line(let unit): [geometry.ends(of: unit)]
        }
    }

    func lines(through cell: Int) -> [UnitRef] {
        puzzle.layout.lineOf.enumerated().map { UnitRef(family: $0.offset, index: $0.element[cell]) }
    }

    // MARK: Check

    /// Says whether anything on the board is wrong, without saying what. Finding out what is
    /// a second step, so a player who only wants to know can go and look for it.
    func check() {
        guard !solved else { return }
        setLines(false)
        let wrong = mistakes
        guard !wrong.isEmpty else {
            hint = Hint(message: "Everything on the board is right so far.", focus: [], targets: [], choices: [])
            return
        }
        hint = Hint(
            message: wrong.count == 1 ? "1 mark on the board is wrong." : "\(wrong.count) marks on the board are wrong.",
            focus: [], targets: [],
            choices: [Hint.Choice(title: wrong.count == 1 ? "Show it" : "Show them", action: .reveal)] + goBackToCorrect())
    }

    /// Every queen that does not belong and every cross where a queen has to go.
    private var mistakes: [Int] {
        marks.indices.filter { cell in
            switch marks[cell] {
            case .empty: false
            case .cross: solution.contains(cell)
            case .queen: !solution.contains(cell)
            }
        }
    }

    private func reveal() {
        let wrong = mistakes
        guard !wrong.isEmpty else { return }
        let one = wrong.count == 1
        let noun = wrong.allSatisfy { marks[$0] == .queen } ? (one ? "queen is" : "queens are")
            : wrong.allSatisfy { marks[$0] == .cross } ? (one ? "cross is" : "crosses are")
            : "marks are"
        hint = Hint(
            message: "The circled \(noun) wrong.", focus: Set(wrong), targets: Set(wrong),
            choices: [Hint.Choice(title: one ? "Clear it" : "Clear them", action: .clearAll(wrong))] + goBackToCorrect())
    }

    /// The button that goes back to the last right board, when the undo history reaches one.
    private func goBackToCorrect() -> [Hint.Choice] {
        movesSinceCorrect().map { [goBack($0, cell: nil)] } ?? []
    }

    // MARK: Hints

    /// Finds the easiest next deduction from what is on the board, or points out a mistake first.
    func requestHint() {
        guard !solved else { return }
        setLines(false)
        hintsUsed += 1
        let queens = marks.indices.filter { marks[$0] == .queen }
        let crossed = marks.indices.filter { marks[$0] == .cross }
        // With several wrong queens, start with the oldest: the later ones may follow from it.
        let wrongQueens = queens.filter { !solution.contains($0) }
        if let wrong = wrongQueens.max(by: { (movesSincePlaced($0) ?? .max) < (movesSincePlaced($1) ?? .max) }) {
            var message = "This queen cannot stay here."
            var choices = [Hint.Choice(title: "Remove", action: .clear(wrong))]
            if let moves = movesSinceCorrect() {
                message += " Remove it, or go back to when the board was last right."
                choices.append(goBack(moves, cell: wrong))
            } else if let moves = movesSincePlaced(wrong) {
                message += " Remove it, or go back to before you placed it."
                choices.append(goBack(moves, cell: wrong))
            }
            hint = Hint(message: message, focus: [wrong], targets: [wrong], choices: choices)
            return
        }
        if let wrong = crossed.first(where: { solution.contains($0) }) {
            var message = "This cross is a mistake. The cell is still possible."
            var choices = [Hint.Choice(title: "Clear", action: .clear(wrong))]
            if let moves = movesSinceCorrect() {
                message += " Clear it, or go back to when the board was last right."
                choices.append(goBack(moves, cell: nil))
            }
            hint = Hint(message: message, focus: [wrong], targets: [wrong], choices: choices)
            return
        }
        guard let step = PuzzleSolver.nextStep(puzzle, queens: queens, crossed: crossed) else {
            hint = nil
            return
        }
        hint = describe(step)
    }

    /// Does what one of the hint's buttons offers.
    func apply(_ action: Hint.Action) {
        guard hint?.choices.contains(where: { $0.action == action }) == true else { return }
        switch action {
        case .place(let cell): commit([(cell, .queen)])
        case .cross(let cells): commit(cells.filter { marks[$0] == .empty }.map { ($0, Mark.cross) })
        case .clear(let cell): commit([(cell, .empty)])
        case .clearAll(let cells): commit(cells.map { ($0, Mark.empty) })
        case .reveal: reveal()
        case .rewind(let moves, let cell): rewind(moves, uncovering: cell)
        }
    }

    /// How many moves ago the queen in a cell went down, counting that move. Nil when the
    /// move is older than the undo history, as after leaving the puzzle and coming back.
    private func movesSincePlaced(_ cell: Int) -> Int? {
        // Every move on record changed the cells it lists, so the last one to list this cell
        // is the one that left the queen there.
        guard let index = undoStack.lastIndex(where: { $0.contains { $0.cell == cell } }) else { return nil }
        return undoStack.count - index
    }

    private func goBack(_ moves: Int, cell: Int?) -> Hint.Choice {
        Hint.Choice(title: moves == 1 ? "Go back 1 move" : "Go back \(moves) moves", action: .rewind(moves: moves, cell: cell))
    }

    /// True when nothing in the marks contradicts the solution: every queen belongs, and no
    /// cross sits where a queen has to go.
    private func isCorrect(_ marks: [Mark]) -> Bool {
        marks.indices.allSatisfy { cell in
            switch marks[cell] {
            case .empty: true
            case .cross: !solution.contains(cell)
            case .queen: solution.contains(cell)
            }
        }
    }

    /// The board as it was before the last `moves` moves.
    private func marks(before moves: Int) -> [Mark] {
        var earlier = marks
        for changes in undoStack.suffix(moves).reversed() {
            for change in changes.reversed() {
                earlier[change.cell] = change.was
            }
        }
        return earlier
    }

    /// The fewest moves to take back for the board to hold no mistake. Nil when the board is
    /// right already, or was wrong for as long as the undo history goes back.
    private func movesSinceCorrect() -> Int? {
        guard !isCorrect(marks) else { return nil }
        var earlier = marks
        for (taken, changes) in undoStack.reversed().enumerated() {
            for change in changes.reversed() {
                earlier[change.cell] = change.was
            }
            if isCorrect(earlier) {
                return taken + 1
            }
        }
        return nil
    }

    /// Puts the board back as it was before the last `moves` moves. That is one move of its
    /// own, so Undo brings the later work back. If a queen's cell is then left with the cross
    /// that was under the queen, offers to clear that too.
    private func rewind(_ moves: Int, uncovering cell: Int?) {
        guard moves <= undoStack.count else { return }
        let earlier = marks(before: moves)
        commit(marks.indices.filter { marks[$0] != earlier[$0] }.map { (cell: $0, to: earlier[$0]) })
        if let cell, marks[cell] == .cross {
            hint = Hint(
                message: "You are back to before the queen. The cross that was under it is still here.",
                focus: [cell], targets: [cell], choices: [Hint.Choice(title: "Clear the cross", action: .clear(cell))])
        }
    }

    private func describe(_ step: Step) -> Hint {
        let isRegion: (UnitRef) -> Bool = { $0.family == self.puzzle.regionFamily }
        func cells(_ units: [UnitRef]) -> Set<Int> {
            Set(units.flatMap { puzzle.cells(in: $0) })
        }
        /// The two end cells of each line among the units.
        func bands(_ units: [UnitRef]) -> [[Int]] {
            units.filter { !isRegion($0) }.map { geometry.ends(of: $0) }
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
    /// Shows a highlight as the Lines tool would, for screenshots.
    func debugLines(_ highlight: Highlight?) {
        setLines(true)
        self.highlight = highlight
    }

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
