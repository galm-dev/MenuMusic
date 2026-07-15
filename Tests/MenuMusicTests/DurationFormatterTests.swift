import Testing
@testable import MenuMusic

@Test func formatsMinutesAndSeconds() {
    #expect(DurationFormatter.string(from: 102) == "1:42")
    #expect(DurationFormatter.string(from: 0) == "0:00")
}

@Test func formatsHours() {
    #expect(DurationFormatter.string(from: 3_661) == "1:01:01")
}

@Test func rejectsInvalidDurations() {
    #expect(DurationFormatter.string(from: -.infinity) == "0:00")
    #expect(DurationFormatter.string(from: .nan) == "0:00")
    #expect(DurationFormatter.string(from: Double(Int.max) * 2) == "0:00")
}
