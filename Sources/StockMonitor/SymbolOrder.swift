/// Reorders the tracked symbol list (issue #60).
///
/// The list order is the menu bar order, first symbol leftmost (docs/adr/0004),
/// so moving a symbol left means moving it one place toward the start.
enum SymbolOrder {
    enum Direction {
        case left, right
    }

    /// Whether `symbol` can move one place in `direction`. False at the
    /// matching end of the list, and for a symbol that is not in it.
    static func canMove(_ symbol: String, _ direction: Direction, in symbols: [String]) -> Bool {
        moving(symbol, direction, in: symbols) != nil
    }

    /// The list with `symbol` swapped with its neighbor in `direction`, or nil
    /// when it cannot move: it is already first (left) or last (right), or it
    /// is not in the list.
    static func moving(_ symbol: String, _ direction: Direction, in symbols: [String]) -> [String]? {
        guard let index = symbols.firstIndex(of: symbol) else { return nil }
        let target = direction == .left ? index - 1 : index + 1
        guard symbols.indices.contains(target) else { return nil }
        var reordered = symbols
        reordered.swapAt(index, target)
        return reordered
    }
}
