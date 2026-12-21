import Foundation

public struct Intercept: Equatable, Sendable {
    public let from: String
    public let text: String
}

public struct Chapter: Equatable, Sendable {
    public let title: String
    public let intercepts: [Intercept]
}

/// Season 1: four chapters of seven messages. Each cracked vault reveals the
/// next message, so a player who cracks every day finishes in four weeks.
public let season1: [Chapter] = [
    Chapter(title: "The mesh wakes", intercepts: [
        Intercept(from: "OPS-7, night shift", text: "Someone is routing through the old pipe mesh on foot. Every node they pass wakes up. Find them."),
        Intercept(from: "Courier log", text: "Package for \"R.\" left under the bridge. Contents: a map of every buried line in the district."),
        Intercept(from: "OPS-7, morning", text: "The walker never stays connected. In, one file, out, gone before the trace closes."),
        Intercept(from: "Unsigned note", text: "The city grew its network like a tree. Roots under every street. Most people forgot they are there."),
        Intercept(from: "Finance desk", text: "The missing ledgers are not missing. Someone moved them into the archive nobody audits."),
        Intercept(from: "OPS-7, memo", text: "New rule: every terminal locks after eight tries. If the walker wants in, they will have to think, not guess."),
        Intercept(from: "To R.", text: "Good work this week. Keep your walks irregular. They are starting to map your routes."),
    ]),
    Chapter(title: "Ledgers", intercepts: [
        Intercept(from: "Finance desk", text: "Ledger 14 shows the same payment every month: \"Canopy, site prep.\" No site. No prep."),
        Intercept(from: "OPS-7", text: "The walker hit three nodes on the east side today. Same pattern as the old maintenance rounds. Ask who still has those maps."),
        Intercept(from: "Voicemail, retired engineer", text: "We called it the mesh because nobody could own one strand of it. That was the whole point."),
        Intercept(from: "Courier log", text: "Second package for R. Smells like river mud. Contents: a key with no lock."),
        Intercept(from: "Marrow Transit, internal", text: "Tunnel B closed \"for repairs\" again. Third time this year. No contractor on file."),
        Intercept(from: "Finance desk", text: "The Canopy money goes to a company registered last spring. Its address is a parking lot."),
        Intercept(from: "To R.", text: "The ledgers prove someone is buying the mesh piece by piece. Now we need to know why."),
    ]),
    Chapter(title: "Canopy", intercepts: [
        Intercept(from: "Leaked slide", text: "CANOPY: one private network over the whole city. Old mesh switched off. \"Residents will not notice.\""),
        Intercept(from: "OPS-7", text: "Management wants the walker caught before the Canopy launch. I want to know why a launch needs a manhunt."),
        Intercept(from: "Lumen Waterworks, memo", text: "Mesh nodes double as flood sensors. Switching them off blinds the river gauges. Flagged twice. Ignored twice."),
        Intercept(from: "Unsigned note", text: "The key opens the river gate. Not to take anything. To stop it being sealed."),
        Intercept(from: "OPS-7, private", text: "I walked one of the walker's routes tonight. Every node they touched was a flood sensor."),
        Intercept(from: "Courier log", text: "Package for R. returned to sender. The sender was OPS-7."),
        Intercept(from: "To R.", text: "Someone on the inside is with us. Don't trust it yet. Don't waste it either."),
    ]),
    Chapter(title: "Under the river", intercepts: [
        Intercept(from: "Lumen Waterworks", text: "Heavy rain forecast for the end of the month. The highest in ten years."),
        Intercept(from: "OPS-7 to R.", text: "I know what you're doing. I can keep the cameras off for one night. Make it count."),
        Intercept(from: "Finance desk", text: "The Canopy launch moved up. Same week as the storm."),
        Intercept(from: "Voicemail, retired engineer", text: "If the gauges go dark in a storm, nobody gets warned. That's not an upgrade. That's a gamble with other people's homes."),
        Intercept(from: "Courier log", text: "All packages delivered. Every district has its map now."),
        Intercept(from: "OPS-7, final report", text: "Walker not found. Recommend the Canopy launch wait for a flood review. Signed, and meant."),
        Intercept(from: "To everyone", text: "The mesh stays public. The gauges stay on. Thanks for walking. Season 2 starts when the water goes down."),
    ]),
]

public let story: [Intercept] = season1.flatMap(\.intercepts)

public struct StoryBeat: Equatable, Sendable {
    public let intercept: Intercept
    /// 1-based position in the season.
    public let number: Int
    public let chapter: String
    /// True once the season has been read and messages are repeating.
    public let isRerun: Bool
}

/// The message for the player's nth cracked vault (1-based).
public func storyBeat(forCracked n: Int) -> StoryBeat {
    let i = (max(1, n) - 1) % story.count
    let chapter = season1[i / 7].title
    return StoryBeat(intercept: story[i], number: i + 1, chapter: chapter, isRerun: n > story.count)
}

public func intercept(forCracked n: Int) -> Intercept {
    storyBeat(forCracked: n).intercept
}
