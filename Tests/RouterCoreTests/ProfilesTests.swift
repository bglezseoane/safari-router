import Testing

@testable import RouterCore

@Test func stripsSpanishMenuWording() {
    let titles = ["Nueva ventana de Personal", "Nueva ventana de Side", "Nueva ventana de School"]
    #expect(profileNames(fromMenuTitles: titles) == ["Personal", "Side", "School"])
}

@Test func stripsEnglishMenuWording() {
    let titles = ["New Personal Window", "New Work Window"]
    #expect(profileNames(fromMenuTitles: titles) == ["Personal", "Work"])
}

@Test func keepsLettersSharedByProfileNames() {
    let titles = ["New Work Window", "New Workshop Window"]
    #expect(profileNames(fromMenuTitles: titles) == ["Work", "Workshop"])
}

@Test func stripsWordingWithoutSpaces() {
    let titles = ["新規個人ウインドウ", "新規仕事ウインドウ"]
    #expect(profileNames(fromMenuTitles: titles) == ["個人", "仕事"])
}

@Test func keepsMultiWordProfileNames() {
    let titles = ["New Side Project Window", "New Work Window"]
    #expect(profileNames(fromMenuTitles: titles) == ["Side Project", "Work"])
}

@Test func fewerThanTwoTitlesMeansNoProfiles() {
    #expect(profileNames(fromMenuTitles: ["New Window"]).isEmpty)
    #expect(profileNames(fromMenuTitles: []).isEmpty)
}
