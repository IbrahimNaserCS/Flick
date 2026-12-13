/// Preserve the integer values written by Flick 1.0.
enum SortOrder: Int, CaseIterable {
    case oldest = 0
    case newest = 1
    case largest = 2
    case random = 3
    var title: String {
        switch self {
        case .oldest: "Oldest first"
        case .newest: "Newest first"
        case .largest: "Largest first"
        case .random: "Random"
        }
    }
}
