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

    /// The stations that are there from the start: music stations, because one that only talks has nothing to skip.
    /// Checked by tools/check_stations.py.
    public static let builtIn = [
        Station(name: "NPO Radio 2", url: URL(string: "https://icecast.omroep.nl/radio2-bb-mp3")!),
        Station(name: "NPO 3FM", url: URL(string: "https://icecast.omroep.nl/3fm-bb-mp3")!),
        Station(name: "NPO Radio 5", url: URL(string: "https://icecast.omroep.nl/radio5-bb-mp3")!),
        Station(name: "NPO Klassiek", url: URL(string: "https://icecast.omroep.nl/radio4-bb-mp3")!),
        Station(name: "NPO FunX", url: URL(string: "https://icecast.omroep.nl/funx-bb-mp3")!),
        Station(name: "100% NL", url: URL(string: "https://stream.100p.nl/100pctnl.mp3")!),
        Station(name: "100% NL Non-stop", url: URL(string: "https://stream.100p.nl/web02_mp3")!),
        Station(name: "Joe", url: URL(string: "https://stream.joe.nl/joe/mp3")!),
        Station(
            name: "KINK",
            url: URL(string: "https://playerservices.streamtheworld.com/api/livestream-redirect/KINK.mp3")!
        ),
        Station(
            name: "Radio 10",
            url: URL(string: "https://playerservices.streamtheworld.com/api/livestream-redirect/RADIO10.mp3")!
        ),
        Station(
            name: "Radio 538",
            url: URL(string: "https://playerservices.streamtheworld.com/api/livestream-redirect/RADIO538.mp3")!
        ),
        Station(name: "Radio Veronica", url: URL(string: "https://stream.radioveronica.nl/veronica.mp3")!),
        Station(
            name: "Sky Radio",
            url: URL(string: "https://playerservices.streamtheworld.com/api/livestream-redirect/SKYRADIO.mp3")!
        ),
        Station(name: "SLAM!", url: URL(string: "https://stream.slam.nl/slam_mp3")!),
        Station(name: "Sublime", url: URL(string: "https://stream.sublime.nl/sublime.mp3")!),
    ]

    /// Qmusic and Joe send `Title - ARTIST`, the others the other way round.
    var sendsTitleFirst: Bool {
        ["stream.qmusic.nl", "stream.joe.nl"].contains(url.host())
    }

    /// NPO takes the title away as soon as a song is over. Other stations often leave it there.
    var titlesFollowSongs: Bool { url.host() == "icecast.omroep.nl" }

    /// Whether this title means there is no music now. Each station has its own way, and most have none.
    func saysNoMusic(_ title: String) -> Bool {
        switch (url.host(), url.lastPathComponent) {
        case ("icecast.omroep.nl", _): title.hasPrefix(name + " - ")
        case ("stream.joe.nl", _): ["Ad break", "JOE nieuws"].contains(title)
        case (_, "RADIO538.mp3"), (_, "SKYRADIO.mp3"), (_, "KINK.mp3"): title.isEmpty
        default: false
        }
    }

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
