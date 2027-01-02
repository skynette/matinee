import Testing
@testable import MatineeCore

@Test func searchOrder() {
    let library = LibraryBuilder.build(files: ["The Jetty.mkv", "Old Café.mkv", "Café Nord.mkv",
                                               "Harbor.S01E01.Lanterns.mkv"].map { file($0) })
    #expect(LibrarySearch.find("cafe", in: library).map(\.name) == ["Café Nord", "Old Café"])
    #expect(LibrarySearch.find("Lanterns", in: library).map(\.name) == ["Harbor"])
    #expect(LibrarySearch.find("", in: library).map(\.name) == ["Café Nord", "Harbor", "The Jetty", "Old Café"])
}
