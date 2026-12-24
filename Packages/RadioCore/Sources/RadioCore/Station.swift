import Foundation

/// A radio station with the address of its stream.
public struct Station: Codable, Hashable, Identifiable, Sendable {
    public let name: String
    public let url: URL
    public var id: URL { url }

    public init(name: String, url: URL) {
        self.name = name
        self.url = url
    }

    /// The stations that are there from the start.
    public static let builtIn = [
        Station(name: "NPO Radio 2", url: URL(string: "https://icecast.omroep.nl/radio2-bb-mp3")!),
        Station(name: "100% NL", url: URL(string: "https://stream.100p.nl/100pctnl.mp3")!),
    ]

    /// What is wrong with a typed or pasted station.
    public enum Problem: Error {
        case noName, nameTooLong, noAddress, notSecure, playlistFile
    }

    /// Cleans what someone typed or pasted. Only https, because the phone refuses anything else.
    public static func cleaned(name: String, address: String) throws -> Station {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { throw Problem.noName }
        guard name.count <= Limits.stationNameLength else { throw Problem.nameTooLong }
        var address = address.trimmingCharacters(in: .whitespacesAndNewlines)
        if address.lowercased().hasPrefix("url:") {
            address = address.dropFirst(4).trimmingCharacters(in: .whitespaces)
        }
        if !address.isEmpty, !address.contains("://") { address = "https://" + address }
        guard let url = URL(string: address), let host = url.host(), host.contains(".") else { throw Problem.noAddress }
        guard url.scheme?.lowercased() == "https" else { throw Problem.notSecure }
        guard !["m3u", "m3u8", "pls", "asx"].contains(url.pathExtension.lowercased()) else { throw Problem.playlistFile }
        return Station(name: name, url: url)
    }
}
