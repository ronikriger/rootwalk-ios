import Foundation
import HealthKit
import Observation

/// Reads today's step count from Apple Health and keeps it fresh.
/// Rootwalk only reads steps; it never writes to Health.
@MainActor
@Observable
final class HealthSteps {
    enum Status: Equatable {
        case notAsked
        case ready
        case unavailable
        case failed(String)
    }

    private(set) var status: Status = .notAsked
    private(set) var todaySteps: Int?

    /// Called with each new step count.
    @ObservationIgnored var onUpdate: (@MainActor (Int) -> Void)?

    private let store = HKHealthStore()
    @ObservationIgnored private var observer: HKObserverQuery?
    private let stepType = HKQuantityType(.stepCount)

    init() {
        if !HKHealthStore.isHealthDataAvailable() { status = .unavailable }
    }

    #if DEBUG
    /// For screenshots: a fixed status that never asks Health anything.
    init(preview status: Status) { self.status = status }
    #endif

    /// On later launches: reads steps if the player has already answered the
    /// Health question, and never brings the question up by itself.
    func resume() async {
        guard status == .notAsked else { return await refresh() }
        let answer = try? await store.statusForAuthorizationRequest(toShare: [], read: [stepType])
        if answer == .unnecessary { await start() }
    }

    /// Asks for access (iOS shows its sheet only the first time), then reads
    /// steps and watches for new ones.
    func start() async {
        guard HKHealthStore.isHealthDataAvailable() else {
            status = .unavailable
            return
        }
        do {
            try await store.requestAuthorization(toShare: [], read: [stepType])
            status = .ready
        } catch {
            status = .failed(error.localizedDescription)
            return
        }
        await refresh()
        startObserving()
    }

    /// Today's total, from local midnight until now.
    func refresh() async {
        guard status == .ready else { return }
        let start = Calendar.current.startOfDay(for: .now)
        let predicate = HKQuery.predicateForSamples(withStart: start, end: nil, options: .strictStartDate)
        let descriptor = HKStatisticsQueryDescriptor(
            predicate: HKSamplePredicate.quantitySample(type: stepType, predicate: predicate),
            options: .cumulativeSum
        )
        let count: Int
        do {
            let stats = try await descriptor.result(for: store)
            count = Int(stats?.sumQuantity()?.doubleValue(for: .count()) ?? 0)
        } catch {
            // Health reports "no data" as an error early in the day.
            count = 0
        }
        // Midnight passed while Health was answering: that was yesterday's
        // total, so read again instead of adding it to the new day.
        guard Calendar.current.startOfDay(for: .now) == start else { return await refresh() }
        todaySteps = count
        onUpdate?(count)
    }

    private func startObserving() {
        guard observer == nil else { return }
        let query = HKObserverQuery(sampleType: stepType, predicate: nil) { [weak self] _, completion, _ in
            Task { @MainActor in await self?.refresh() }
            completion()
        }
        observer = query
        store.execute(query)
    }
}
