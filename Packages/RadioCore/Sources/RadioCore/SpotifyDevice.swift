/// A place where Spotify can play, as its Web API gives it.
public struct SpotifyDevice: Decodable, Sendable {
    public let id: String?
    let isActive: Bool
    let isRestricted: Bool
    let type: String

    private enum CodingKeys: String, CodingKey {
        case id, type
        case isActive = "is_active"
        case isRestricted = "is_restricted"
    }

    /// The phone, never a speaker or computer elsewhere in the house. An active phone goes first.
    public static func phone(in devices: [SpotifyDevice]) -> SpotifyDevice? {
        let phones = devices.filter { $0.id != nil && !$0.isRestricted && $0.type.lowercased() == "smartphone" }
        return phones.first(where: \.isActive) ?? phones.first
    }
}
