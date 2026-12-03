/// Extracts profile names from the titles of Safari's "new window for
/// profile" menu items, without knowing the menu's language.
///
/// The wording around the name ("New … Window", "Nueva ventana de …") is what
/// all titles share at their start and end. When that shared part contains a
/// space it is cut back to a word boundary, so that names sharing letters
/// ("Work", "Workshop") stay whole. Profiles that all begin or end with the
/// same word cannot be told apart from the wording and lose that word.
public func profileNames(fromMenuTitles titles: [String]) -> [String] {
    guard titles.count >= 2 else { return [] }
    let items = titles.map(Array.init)
    let shortest = items.map(\.count).min() ?? 0

    var prefix = 0
    while prefix < shortest, items.allSatisfy({ $0[prefix] == items[0][prefix] }) {
        prefix += 1
    }
    if let space = items[0][..<prefix].lastIndex(of: " ") {
        prefix = space + 1
    }

    var suffix = 0
    while suffix < shortest - prefix,
        items.allSatisfy({ $0[$0.count - 1 - suffix] == items[0][items[0].count - 1 - suffix] })
    {
        suffix += 1
    }
    let tail = items[0].suffix(suffix)
    if let space = tail.firstIndex(of: " ") {
        suffix = items[0].count - space
    }

    return items.map { String($0[prefix..<($0.count - suffix)]) }
}
