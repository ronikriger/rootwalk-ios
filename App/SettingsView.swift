import StoreKit
import SwiftUI
import RootwalkCore

struct SettingsView: View {
    @Environment(GameStore.self) private var store
    @Environment(HealthSteps.self) private var health
    @Environment(GameCenter.self) private var gameCenter
    @Environment(Reminders.self) private var reminders
    @Environment(PlusStore.self) private var plus
    @Environment(\.dismiss) private var dismiss
    @State private var paywallOpen = false
    @State private var manageOpen = false

    static let privacyURL = URL(string: "https://github.com/ronikriger/rootwalk-ios/blob/main/docs/PRIVACY.md")!

    var body: some View {
        NavigationStack {
            Form {
                Group {
                    Section {
                        switch health.status {
                        case .ready:
                            Label("Reading your steps", systemImage: "heart.fill").foregroundStyle(Theme.root)
                            Text("If steps stay at 0, open the Health app, then Sharing, Apps, Rootwalk, and turn on Steps.")
                                .font(.footnote).foregroundStyle(Theme.muted)
                        case .notAsked, .failed:
                            Button("Connect Apple Health") { Task { await health.start() } }
                        case .unavailable:
                            Text("Apple Health isn't available on this device.").foregroundStyle(Theme.muted)
                        }
                    } header: { Text("Apple Health") }

                    Section {
                        Toggle("Vault reminders", isOn: Binding(
                            get: { reminders.isOn },
                            set: { on in Task { await reminders.setOn(on, profile: store.profile) } }
                        ))
                    } header: { Text("Reminders") } footer: {
                        Text(reminders.blockedInSettings
                             ? "Notifications are off for Rootwalk. Turn them on in the iPhone Settings app."
                             : "One nudge at 7 pm if today's vault is still open, and one at 8:30 am when a new vault opens.")
                    }

                    Section {
                        if gameCenter.isSignedIn {
                            Text("Signed in as \(gameCenter.playerName ?? "you")")
                            Button("Leaderboards") { gameCenter.showLeaderboards() }
                            Button("Achievements") { gameCenter.showAchievements() }
                            Toggle("Share my daily steps", isOn: Binding(
                                get: { gameCenter.sharesSteps },
                                set: { gameCenter.setSharesSteps($0, profile: store.profile) }
                            ))
                        } else if gameCenter.signInFailed {
                            Text("Not signed in. Open the iPhone Settings app, then Game Center, and sign in there.")
                                .foregroundStyle(Theme.muted)
                        } else {
                            Button("Sign in to Game Center") { gameCenter.signIn() }
                        }
                        NavigationLink("Your achievements") { AchievementsList() }
                    } header: { Text("Game Center") } footer: {
                        if gameCenter.isSignedIn {
                            Text("Vaults cracked and your best streak go to Game Center. Your steps are only sent if you turn on sharing: today's count goes on the daily steps leaderboard, where other players can see it, and 10,000 steps in a day earns an achievement.")
                        }
                    }

                    Section {
                        if plus.isPlus {
                            Label("Rootwalk Plus is active", systemImage: "checkmark.seal.fill").foregroundStyle(Theme.root)
                            Button("Manage subscription") { manageOpen = true }
                        } else {
                            Button("See Rootwalk Plus") { paywallOpen = true }
                            Button("Restore purchases") { Task { await plus.restore() } }
                        }
                        if let message = plus.message {
                            Text(message).font(.footnote).foregroundStyle(Theme.muted)
                        }
                    } header: { Text("Rootwalk Plus") }

                    Section {
                        NavigationLink("Season 1 so far · \(store.unlockedStory.count) of \(story.count)") { StoryList() }
                    } header: { Text("Story") }

                    Section {
                        Text("Rootwalk reads your step count from Apple Health and keeps your progress on this iPhone. Guard conversations run on Apple's on-device model. No Rootwalk account, no ads, no tracking.")
                            .font(.footnote)
                        Link("Privacy policy", destination: SettingsView.privacyURL)
                        LabeledContent("Version", value: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "–")
                    } header: { Text("About") }
                }
                .listRowBackground(Theme.panel)
            }
            .scrollContentBackground(.hidden)
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .sheet(isPresented: $paywallOpen) { PaywallView() }
            .manageSubscriptionsSheet(isPresented: $manageOpen)
        }
        .preferredColorScheme(.dark)
        .tint(Theme.root)
    }
}

struct AchievementsList: View {
    @Environment(GameStore.self) private var store

    var body: some View {
        let earned = store.profile.earnedAchievements()
        List(Achievement.allCases, id: \.self) { a in
            HStack(spacing: 12) {
                Image(systemName: earned.contains(a) ? "checkmark.seal.fill" : "seal")
                    .foregroundStyle(earned.contains(a) ? Theme.root : Theme.faded)
                    .font(.title3)
                VStack(alignment: .leading, spacing: 2) {
                    Text(a.title).font(.headline)
                    Text(a.detail).font(.footnote).foregroundStyle(Theme.muted)
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityValue(earned.contains(a) ? "Earned" : "Not yet")
            .listRowBackground(Theme.panel)
        }
        .scrollContentBackground(.hidden)
        .background(Theme.bg.ignoresSafeArea())
        .navigationTitle("Achievements")
    }
}

struct StoryList: View {
    @Environment(GameStore.self) private var store

    var body: some View {
        let beats = store.unlockedStory
        List {
            if beats.isEmpty {
                Text("Crack your first daily vault to intercept the first message.")
                    .foregroundStyle(Theme.muted)
                    .listRowBackground(Theme.panel)
            }
            ForEach(season1, id: \.title) { chapter in
                let inChapter = beats.filter { $0.chapter == chapter.title }
                if !inChapter.isEmpty {
                    Section(chapter.title) {
                        ForEach(inChapter, id: \.number) { beat in
                            VStack(alignment: .leading, spacing: 4) {
                                Text("\(beat.number). \(beat.intercept.from)").font(.footnote.weight(.semibold)).foregroundStyle(Theme.gold)
                                Text(beat.intercept.text)
                            }
                            .padding(.vertical, 2)
                            .listRowBackground(Theme.panel)
                        }
                    }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.bg.ignoresSafeArea())
        .navigationTitle("Season 1")
    }
}

struct PaywallView: View {
    @Environment(PlusStore.self) private var plus
    @Environment(\.dismiss) private var dismiss

    static let termsURL = URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!

    private struct Perk: Identifiable {
        let icon: String
        let title: String
        let detail: String
        var id: String { title }
    }

    private let perks = [
        Perk(icon: "clock.arrow.circlepath", title: "The archive", detail: "Replay every past daily vault, back to vault #1."),
        Perk(icon: "person.2.wave.2", title: "More guards", detail: "As many guard missions a day as you like, instead of one."),
        Perk(icon: "heart", title: "Keep Rootwalk walking", detail: "Support new seasons of the story."),
    ]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    (Text("Rootwalk ").foregroundStyle(Theme.ink) + Text("Plus").foregroundStyle(Theme.root))
                        .font(Theme.display(34))
                    ForEach(perks) { perk in
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: perk.icon).font(.title2).foregroundStyle(Theme.root).frame(width: 32)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(perk.title).font(.headline)
                                Text(perk.detail).font(.subheadline).foregroundStyle(Theme.muted)
                            }
                        }
                    }
                    Text("The daily vault, streaks, story and training stay free for everyone.")
                        .font(.footnote)
                        .foregroundStyle(Theme.muted)

                    if plus.isPlus {
                        Label("You have Rootwalk Plus. Thank you.", systemImage: "checkmark.seal.fill")
                            .foregroundStyle(Theme.root)
                    } else if let product = plus.product {
                        Button {
                            Task { await plus.buy() }
                        } label: {
                            Text("Subscribe for \(product.displayPrice) a month")
                        }
                        .buttonStyle(PillButtonStyle(primary: true))
                        .disabled(plus.busy)
                    } else if plus.loading || !plus.triedLoading {
                        ProgressView("Loading price…")
                    } else {
                        Text("Rootwalk Plus isn't available from the App Store right now. Check your connection and try again.")
                            .font(.subheadline)
                            .foregroundStyle(Theme.gold)
                        Button("Try again") { Task { await plus.load() } }
                            .buttonStyle(PillButtonStyle())
                    }

                    Button("Restore purchases") { Task { await plus.restore() } }
                        .buttonStyle(PillButtonStyle())
                        .disabled(plus.busy)

                    if let message = plus.message {
                        Text(message).font(.footnote).foregroundStyle(Theme.muted)
                    }

                    Text("Rootwalk Plus renews every month until you cancel. Payment is charged to your Apple Account. Cancel any time in Settings at least 24 hours before the period ends.")
                        .font(.caption)
                        .foregroundStyle(Theme.muted)
                    HStack(spacing: 16) {
                        Link("Terms of Use", destination: PaywallView.termsURL)
                        Link("Privacy policy", destination: SettingsView.privacyURL)
                    }
                    .font(.caption)
                }
                .padding(20)
            }
            .background(Theme.bg.ignoresSafeArea())
            .foregroundStyle(Theme.ink)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
            }
            .task { await plus.load() }
        }
        .preferredColorScheme(.dark)
        .tint(Theme.root)
    }
}
