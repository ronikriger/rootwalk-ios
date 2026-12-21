import SwiftUI
import RootwalkCore

/// Three short pages on first launch, then the Health permission.
struct OnboardingView: View {
    @Environment(GameStore.self) private var store
    @Environment(HealthSteps.self) private var health
    @Environment(Reminders.self) private var reminders
    var onDone: () -> Void

    @State private var page: Int

    init(startPage: Int = 0, onDone: @escaping () -> Void) {
        _page = State(initialValue: startPage)
        self.onDone = onDone
    }

    var body: some View {
        VStack(spacing: 0) {
            TabView(selection: $page) {
                walkPage.tag(0)
                crackPage.tag(1)
                startPage.tag(2)
            }
            .tabViewStyle(.page(indexDisplayMode: .always))

            HStack {
                if page < 2 {
                    Button("Skip") { page = 2 }
                        .foregroundStyle(Theme.muted)
                    Spacer()
                    Button("Next") { withAnimation { page += 1 } }
                        .buttonStyle(PillButtonStyle(primary: true))
                        .frame(width: 140)
                }
            }
            .padding(20)
            .frame(height: 84)
        }
        .background(Theme.bg.ignoresSafeArea())
        .foregroundStyle(Theme.ink)
        .preferredColorScheme(.dark)
    }

    private var walkPage: some View {
        VStack(alignment: .leading, spacing: 16) {
            HeroScene(steps: 4200, vault: VaultState(), code: [0, 1, 2, 3])
                .clipShape(RoundedRectangle(cornerRadius: 18))
            Text("Walk to charge").font(Theme.display(32))
            Text("Every \(Rules.stepsPerMB) steps you walk gives you 1 MB of bandwidth. As you walk, roots grow under the city toward today's vault.")
                .font(.body)
                .foregroundStyle(Theme.muted)
            Spacer()
        }
        .padding(24)
    }

    private var crackPage: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 8) {
                ForEach([4, 2, 7, 0], id: \.self) { d in
                    Text("\(d)")
                        .font(Theme.display(40))
                        .frame(maxWidth: .infinity, minHeight: 76)
                        .background(Theme.panel, in: RoundedRectangle(cornerRadius: 14))
                        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.root, lineWidth: 2))
                }
            }
            .padding(.top, 24)
            Text("Crack the vault").font(Theme.display(32))
            Text("One 4-digit code a day, the same for everyone. Spend bandwidth on guesses. **Locked** means a right digit in the right slot, **loose** means a right digit in the wrong slot. Eight guesses and the trace closes.")
                .font(.body)
                .foregroundStyle(Theme.muted)
            Text("Crack it to keep your streak and read the next message of the story.")
                .font(.body)
                .foregroundStyle(Theme.muted)
            Spacer()
        }
        .padding(24)
    }

    private var startPage: some View {
        VStack(alignment: .leading, spacing: 16) {
            Image(systemName: "figure.walk.motion")
                .font(.system(size: 64))
                .foregroundStyle(Theme.root)
                .padding(.top, 40)
            Text("Count your steps").font(Theme.display(32))
            Text("Rootwalk reads your step count from Apple Health. It never writes to Health, and your steps stay on this iPhone unless you choose to share them on a leaderboard.")
                .font(.body)
                .foregroundStyle(Theme.muted)
            Spacer()
            Button("Connect Apple Health") {
                Task {
                    await health.start()
                    onDone()
                }
            }
            .buttonStyle(PillButtonStyle(primary: true))
            Button(reminders.isOn ? "Reminders are on" : "Remind me when a vault opens") {
                Task { await reminders.setOn(true, profile: store.profile) }
            }
            .buttonStyle(PillButtonStyle())
            .disabled(reminders.isOn)
            Button("Not now") { onDone() }
                .frame(maxWidth: .infinity)
                .foregroundStyle(Theme.muted)
                .padding(.top, 4)
        }
        .padding(24)
        .padding(.bottom, 24)
    }
}
