import SwiftUI
import RootwalkCore

struct ContentView: View {
    @Environment(GameStore.self) private var store
    @Environment(HealthSteps.self) private var health
    @Environment(GameCenter.self) private var gameCenter
    @Environment(Reminders.self) private var reminders
    @Environment(PlusStore.self) private var plus
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("onboarded") private var onboarded = false
    @State private var settingsOpen = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                header
                HeroScene(steps: store.record.steps, vault: store.vault, code: store.code)
                    .padding(.horizontal, -16)
                StatsRow()
                WalkCard()
                BreachView()
                GuardCard()
                HowItPlays()
                #if DEBUG
                TestControls()
                #endif
                Text("Fictional companies and characters. No real systems are hacked.")
                    .font(.footnote)
                    .foregroundStyle(Theme.muted)
                    .frame(maxWidth: .infinity)
                    .multilineTextAlignment(.center)
                    .padding(.top, 4)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 40)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .background(Theme.bg.ignoresSafeArea())
        .foregroundStyle(Theme.ink)
        .tint(Theme.root)
        .sheet(isPresented: $settingsOpen) { SettingsView() }
        .fullScreenCover(isPresented: Binding(get: { !onboarded }, set: { onboarded = !$0 })) {
            OnboardingView { onboarded = true }
        }
        .task {
            health.onUpdate = { [store] count in store.syncHealthSteps(count) }
            store.onSaved = { [gameCenter, reminders] profile in
                gameCenter.scheduleReport(profile: profile)
                reminders.reschedule(profile: profile)
            }
            if onboarded {
                await health.resume()
                gameCenter.signIn()
            }
            reminders.reschedule(profile: store.profile)
            await plus.load()
        }
        .onChange(of: plus.isPlus, initial: true) { _, isPlus in
            store.hasPlus = isPlus
        }
        .onChange(of: onboarded) { _, done in
            if done { gameCenter.signIn() }
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            store.refreshDay()
            Task {
                await health.refresh()
                await plus.refreshEntitlement()
            }
            reminders.reschedule(profile: store.profile)
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged).receive(on: RunLoop.main)) { _ in
            store.refreshDay()
            Task { await health.refresh() }
            reminders.reschedule(profile: store.profile)
        }
    }

    private var header: some View {
        HStack(spacing: 10) {
            (Text("Root").foregroundStyle(Theme.ink) + Text("walk").foregroundStyle(Theme.root))
                .font(Theme.display(34))
            Spacer()
            HStack(spacing: 6) {
                Text("Streak").foregroundStyle(Theme.muted)
                Text("\(store.streak)").font(Theme.display(18)).foregroundStyle(Theme.gold)
            }
            .font(.subheadline)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Theme.panel, in: Capsule())
            .overlay(Capsule().stroke(Theme.line))
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Streak: \(store.streak) days in a row")
            Button {
                settingsOpen = true
            } label: {
                Image(systemName: "gearshape.fill")
                    .font(.title3)
                    .foregroundStyle(Theme.muted)
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel("Settings")
        }
        .padding(.top, 8)
    }
}

struct StatsRow: View {
    @Environment(GameStore.self) private var store

    var body: some View {
        HStack(spacing: 8) {
            box("Steps today") {
                Text(formatCount(store.record.steps))
            }
            box("Bandwidth") {
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text(store.isDaily ? "\(store.bandwidth)" : "∞")
                    Text("MB").font(.footnote.weight(.medium)).foregroundStyle(Theme.muted)
                }
            }
            box("Trace") {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .firstTextBaseline, spacing: 2) {
                        Text("\(store.vault.guesses.count)")
                        Text("/ \(Rules.maxGuesses)").font(.footnote.weight(.medium)).foregroundStyle(Theme.muted)
                    }
                    ProgressView(value: Double(store.vault.guesses.count), total: Double(Rules.maxGuesses))
                        .tint(Theme.hot)
                }
            }
        }
    }

    private func box<V: View>(_ label: String, @ViewBuilder value: () -> V) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.footnote).foregroundStyle(Theme.muted)
            value().font(Theme.display(24)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, minHeight: 74, alignment: .topLeading)
        .background(Theme.panel, in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.line))
        .accessibilityElement(children: .combine)
    }
}

struct WalkCard: View {
    @Environment(GameStore.self) private var store
    @Environment(HealthSteps.self) private var health

    var body: some View {
        Card {
            Text("Walk to charge").font(Theme.display(21))
            Text("Every \(Rules.stepsPerMB) steps gives 1 MB. Guesses get pricier as the trace heats up: the first costs \(Rules.firstGuessMB) MB, then \(Rules.firstGuessMB + 1), \(Rules.firstGuessMB + 2) and so on.")
                .font(.subheadline)
                .foregroundStyle(Theme.muted)
            status
        }
    }

    @ViewBuilder private var status: some View {
        switch health.status {
        case .ready:
            HStack {
                Label("Steps come from Apple Health", systemImage: "heart.fill")
                    .font(.subheadline)
                    .foregroundStyle(Theme.root)
                Spacer()
                Button("Refresh") { Task { await health.refresh() } }
                    .font(.subheadline.weight(.semibold))
            }
            if store.record.steps == 0 {
                Text("Stuck at 0? Open the Health app, then Sharing, Apps, Rootwalk, and turn on Steps.")
                    .font(.footnote)
                    .foregroundStyle(Theme.muted)
            }
            if !store.isRealToday {
                Text("You're on a test day, so Health steps aren't added. Go back to today in Test controls.")
                    .font(.footnote)
                    .foregroundStyle(Theme.gold)
            }
        case .notAsked:
            Button("Connect Apple Health") { Task { await health.start() } }
                .buttonStyle(PillButtonStyle(primary: true))
        case .unavailable:
            Text("Apple Health isn't available on this device, so steps can't be counted here.")
                .font(.subheadline)
                .foregroundStyle(Theme.gold)
        case let .failed(message):
            Text("Couldn't connect to Apple Health: \(message)")
                .font(.subheadline)
                .foregroundStyle(Theme.hot)
            Button("Try again") { Task { await health.start() } }
                .buttonStyle(PillButtonStyle())
        }
    }
}

struct HowItPlays: View {
    @State private var open = false

    private let points = [
        "One vault a day, the same code for everyone, so friends can compare share cards.",
        "Walking is your only power source, plus \(Rules.starterMB) MB of idle trickle each day. Each guess costs 1 MB more than the last, so a tidy solve takes about 3,000 steps and a messy one about 5,000.",
        "Use the notes row to cross digits out or mark them in. It's free.",
        "Eight guesses and the trace closes: the vault locks until tomorrow and your streak resets.",
        "Crack it and you intercept a message, one more piece of the story.",
        "Training is free and unlimited, so you can learn the logic without spending steps.",
    ]

    var body: some View {
        Card {
            DisclosureGroup(isExpanded: $open) {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(points, id: \.self) { point in
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text("•").foregroundStyle(Theme.root)
                            Text(point)
                        }
                    }
                }
                .font(.subheadline)
                .padding(.top, 8)
            } label: {
                Text("How it plays").font(.headline).foregroundStyle(Theme.ink)
            }
        }
    }
}

#if DEBUG
struct TestControls: View {
    @Environment(GameStore.self) private var store
    @Environment(HealthSteps.self) private var health
    @State private var open = false
    @State private var confirmWipe = false

    var body: some View {
        Card {
            DisclosureGroup(isExpanded: $open) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Only in debug builds. Add steps without walking, jump ahead a day to test streaks, or wipe your progress.")
                        .font(.footnote)
                        .foregroundStyle(Theme.muted)
                    HStack(spacing: 8) {
                        Button("Walk 1,000") { store.addTestSteps(1000) }
                            .buttonStyle(PillButtonStyle(primary: true))
                        Button("Skip a day") { store.skipDay() }
                            .buttonStyle(PillButtonStyle())
                    }
                    HStack(spacing: 8) {
                        Button("Back to today") {
                            store.backToToday()
                            Task { await health.refresh() }
                        }
                        .buttonStyle(PillButtonStyle())
                        Button("Reset all") { confirmWipe = true }
                            .buttonStyle(PillButtonStyle())
                    }
                }
                .padding(.top, 8)
            } label: {
                Text("Test controls").font(.headline).foregroundStyle(Theme.ink)
            }
        }
        .confirmationDialog("Wipe all Rootwalk progress?", isPresented: $confirmWipe, titleVisibility: .visible) {
            Button("Wipe everything", role: .destructive) { store.wipe() }
        }
    }
}
#endif
