import Foundation

/// The song a station says it plays.
public struct Track: Equatable, Sendable {
    public let artist: String
    public let title: String

    /// Reads the title in the stream, such as `The Doors - Touch Me`. Gives nil when there is no song in it: between
    /// songs NPO stations send their own name with the programme.
    public init?(streamTitle: String, station: Station) {
        var text = streamTitle[...]
        // The quotes around the whole title belong to the stream, not to the song.
        if text.count > 1, text.hasPrefix("'"), text.hasSuffix("'") { text = text.dropFirst().dropLast() }
        guard let dash = text.range(of: " - ") else { return nil }
        let first = text[..<dash.lowerBound].trimmingCharacters(in: .whitespaces)
        let second = text[dash.upperBound...].trimmingCharacters(in: .whitespaces)
        guard !first.isEmpty, !second.isEmpty, first.lowercased() != station.name.lowercased() else { return nil }
        (artist, title) = station.sendsTitleFirst ? (second, first) : (first, second)
    }
}
