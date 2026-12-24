import Foundation

/// The song a station says it plays.
public struct Track: Equatable, Sendable {
    public let artist: String
    public let title: String

    /// Reads the title in the stream, such as `The Doors - Touch Me`. Gives nil when there is no song in it: between
    /// songs NPO stations send their own name with the programme.
    public init?(streamTitle: String, station: Station) {
        guard let dash = streamTitle.range(of: " - ") else { return nil }
        let first = streamTitle[..<dash.lowerBound].trimmingCharacters(in: .whitespaces)
        let second = streamTitle[dash.upperBound...].trimmingCharacters(in: .whitespaces)
        guard !first.isEmpty, !second.isEmpty, first.lowercased() != station.name.lowercased() else { return nil }
        (artist, title) = station.sendsTitleFirst ? (second, first) : (first, second)
    }
}
