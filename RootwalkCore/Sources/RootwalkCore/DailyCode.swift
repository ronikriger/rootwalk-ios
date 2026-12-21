import Foundation

/// A source of numbers in [0, 1), so the same shuffle works with a seeded
/// generator (daily vault) or the system one (training).
public protocol UnitRandom {
    mutating func nextUnit() -> Double
}

public struct SystemUnitRandom: UnitRandom {
    public init() {}
    public mutating func nextUnit() -> Double { Double.random(in: 0..<1) }
}

/// Mulberry32, bit-for-bit the same as the web prototype, so the web page
/// and the app open the same vault on the same day.
public struct Mulberry32: UnitRandom {
    private var state: UInt32

    public init(seed: UInt32) { state = seed }

    public mutating func nextUnit() -> Double {
        state = state &+ 0x6D2B_79F5
        var t = (state ^ (state >> 15)) &* (1 | state)
        t = (t &+ ((t ^ (t >> 7)) &* (61 | t))) ^ t
        return Double(t ^ (t >> 14)) / 4_294_967_296.0
    }
}

/// 32-bit FNV-1a over UTF-16 code units, matching the web prototype.
public func fnv1a(_ text: String) -> UInt32 {
    var h: UInt32 = 2_166_136_261
    for unit in text.utf16 { h = (h ^ UInt32(unit)) &* 16_777_619 }
    return h
}

/// Four different digits, from a Fisher-Yates shuffle of 0...9.
public func makeCode<R: UnitRandom>(_ rng: inout R) -> [Int] {
    var digits = Array(0...9)
    for i in stride(from: 9, to: 0, by: -1) {
        let j = Int((rng.nextUnit() * Double(i + 1)).rounded(.down))
        digits.swapAt(i, j)
    }
    return Array(digits.prefix(Rules.codeLength))
}

public func dailyCode(for day: DayKey) -> [Int] {
    var rng = Mulberry32(seed: fnv1a("rootwalk:" + day.id))
    return makeCode(&rng)
}
