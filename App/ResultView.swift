import SwiftUI
import RootwalkCore

/// Shown once a vault is cracked or the trace closes.
struct ResultView: View {
    @Environment(GameStore.self) private var store

    var body: some View {
        let vault = store.vault
        let counts = store.narrowingCounts

        VStack(alignment: .leading, spacing: 12) {
            Text(vault.rank().rawValue)
                .font(Theme.display(24))
                .foregroundStyle(Theme.root)
                .padding(.top, 4)

            VStack(alignment: .leading, spacing: 5) {
                ForEach(Array(counts.enumerated()), id: \.offset) { i, n in
                    HStack(spacing: 8) {
                        Text(i == 0 ? "Start" : "Guess \(i)")
                            .foregroundStyle(Theme.muted)
                            .frame(width: 64, alignment: .leading)
                        GeometryReader { geo in
                            Capsule()
                                .fill(Theme.root)
                                .frame(width: geo.size.width * barFraction(n), height: 8)
                                .frame(maxHeight: .infinity)
                        }
                        .frame(height: 14)
                        Text(formatCount(n))
                            .monospacedDigit()
                            .frame(width: 52, alignment: .trailing)
                    }
                    .font(.subheadline)
                    .accessibilityElement(children: .combine)
                }
                Text("Codes still possible after each guess. Shorter bars mean sharper guesses.")
                    .font(.footnote)
                    .foregroundStyle(Theme.muted)
            }

            interceptView

            if store.isDaily {
                Text(store.shareText)
                    .font(.subheadline)
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Theme.bg, in: RoundedRectangle(cornerRadius: 12))
                    .textSelection(.enabled)
                ShareLink(item: store.shareText) {
                    Label("Share result", systemImage: "square.and.arrow.up")
                }
                .buttonStyle(PillButtonStyle(primary: true))
            } else if store.mode == .training {
                Button("New training run") { store.newTraining() }
                    .buttonStyle(PillButtonStyle(primary: true))
            }
        }
    }

    /// Log scale, so 5,040 fills the bar and 1 shows as a sliver.
    private func barFraction(_ n: Int) -> CGFloat {
        max(0.02, CGFloat(log(Double(max(1, n))) / log(5040.0)))
    }

    @ViewBuilder private var interceptView: some View {
        let vault = store.vault
        HStack(alignment: .top, spacing: 12) {
            Rectangle().fill(Theme.gold).frame(width: 3)
            VStack(alignment: .leading, spacing: 4) {
                switch (store.mode, vault.status) {
                case (.daily, .won):
                    let beat = store.storyBeat
                    Text("Intercepted · \(beat.intercept.from)").font(.footnote.weight(.semibold)).foregroundStyle(Theme.gold)
                    Text(beat.intercept.text)
                    Text(beat.isRerun
                         ? "Season 1 complete · replaying \(beat.number) of \(story.count)"
                         : "Season 1 · \(beat.chapter) · \(beat.number) of \(story.count)")
                        .font(.caption)
                        .foregroundStyle(Theme.muted)
                case (.daily, _):
                    Text("Trace closed").font(.footnote.weight(.semibold)).foregroundStyle(Theme.gold)
                    Text("The vault locked you out. A new one opens tomorrow; walk tonight to come in charged.")
                case (.archive, _):
                    Text(vault.status == .won ? "Archive vault cracked" : "Archive trace closed")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Theme.gold)
                    Text("Code was \(store.code.map(String.init).joined()). Pick another past vault above.")
                case (.training, _):
                    Text(vault.status == .won ? "Training node cracked" : "Training trace closed")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Theme.gold)
                    Text("Code was \(store.code.map(String.init).joined()) in \(vault.guesses.count) \(vault.guesses.count == 1 ? "guess" : "guesses").")
                }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}
