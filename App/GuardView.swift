import SwiftUI
import RootwalkCore

/// The guard mission card on the main screen.
struct GuardCard: View {
    @Environment(GameStore.self) private var store
    @State private var chatOpen = false
    @State private var paywallOpen = false

    var body: some View {
        Card {
            Text("Guard mission").font(Theme.display(21))
            Text("Talk your way past a guard. Each message costs \(Rules.guardMessageMB) MB. Win their trust and you'll spot one slot of today's vault on the way past.")
                .font(.subheadline)
                .foregroundStyle(Theme.muted)

            if store.guardAvailability != .ready {
                Label(store.guardAvailability.explanation, systemImage: "lock")
                    .font(.subheadline)
                    .foregroundStyle(Theme.gold)
            } else if let mission = store.guardMission, mission.status == .open {
                Button("Keep talking to \(mission.persona.name)") { chatOpen = true }
                    .buttonStyle(PillButtonStyle(primary: true))
            } else {
                if let mission = store.guardMission {
                    Text(mission.status == .won ? "You got past \(mission.persona.name) today." : "\(mission.persona.name) sent you away today.")
                        .font(.subheadline)
                        .foregroundStyle(mission.status == .won ? Theme.root : Theme.muted)
                }
                if store.canStartGuardMission {
                    Text("Word is: \(store.nextGuardRumour)")
                        .font(.subheadline)
                        .italic()
                    Button(store.guardMission == nil ? "Approach the guard" : "Try another guard") {
                        store.startGuardMission()
                        chatOpen = true
                    }
                    .buttonStyle(PillButtonStyle(primary: true))
                } else {
                    Text("Your free guard for today is done. A new one turns up tomorrow.")
                        .font(.footnote)
                        .foregroundStyle(Theme.muted)
                    Button("More guards with Rootwalk Plus") { paywallOpen = true }
                        .buttonStyle(PillButtonStyle())
                }
            }
        }
        .sheet(isPresented: $chatOpen) { GuardChatView() }
        .sheet(isPresented: $paywallOpen) { PaywallView() }
    }
}

/// The conversation with a guard.
struct GuardChatView: View {
    @Environment(GameStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var draft = ""
    @FocusState private var typing: Bool

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if let mission = store.guardMission {
                    trustBar(mission)
                    messages(mission)
                    footer(mission)
                } else {
                    ContentUnavailableView("No guard yet", systemImage: "person.badge.shield.checkmark", description: Text("Approach a guard from the main screen."))
                }
            }
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle(store.guardMission?.persona.name ?? "Guard")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
        .preferredColorScheme(.dark)
        .tint(Theme.root)
    }

    private func trustBar(_ mission: GuardMission) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("\(mission.persona.name), \(mission.persona.role)").font(.subheadline.weight(.semibold))
                Spacer()
                Text(mission.status == .open ? "\(mission.turnsLeft) messages left" : mission.status == .won ? "Let in" : "Sent away")
                    .font(.footnote)
                    .foregroundStyle(Theme.muted)
            }
            HStack(spacing: 8) {
                Text("Trust").font(.footnote).foregroundStyle(Theme.muted)
                ProgressView(value: Double(mission.trust), total: Double(Rules.guardWinTrust))
                    .tint(mission.trust >= 7 ? Theme.root : mission.trust <= 2 ? Theme.hot : Theme.gold)
                Text("\(mission.trust)/\(Rules.guardWinTrust)").font(.footnote).monospacedDigit()
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Trust \(mission.trust) out of \(Rules.guardWinTrust)")
        }
        .padding(16)
        .background(Theme.panel)
    }

    private func messages(_ mission: GuardMission) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Word is: \(mission.persona.rumour)")
                        .font(.footnote)
                        .italic()
                        .foregroundStyle(Theme.muted)
                        .padding(.bottom, 4)
                    ForEach(Array(mission.lines.enumerated()), id: \.offset) { i, line in
                        bubble(line).id(i)
                    }
                    if store.guardBusy {
                        Text("\(mission.persona.name) is thinking…")
                            .font(.footnote)
                            .foregroundStyle(Theme.muted)
                            .id("busy")
                    }
                }
                .padding(16)
            }
            .onChange(of: mission.lines.count) { _, count in
                withAnimation { proxy.scrollTo(count - 1, anchor: .bottom) }
            }
            .onAppear { proxy.scrollTo(mission.lines.count - 1, anchor: .bottom) }
        }
    }

    private func bubble(_ line: GuardLine) -> some View {
        let mine = line.speaker == .walker
        return HStack {
            if mine { Spacer(minLength: 40) }
            VStack(alignment: mine ? .trailing : .leading, spacing: 4) {
                Text(line.text)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .foregroundStyle(mine ? Theme.onRoot : Theme.ink)
                    .background(mine ? Theme.root : Theme.raised, in: RoundedRectangle(cornerRadius: 14))
                if mine && line.trustChange != 0 {
                    Text(line.trustChange > 0 ? "Trust +\(line.trustChange)" : "Trust \(line.trustChange)")
                        .font(.caption)
                        .foregroundStyle(line.trustChange > 0 ? Theme.root : Theme.hot)
                }
            }
            if !mine { Spacer(minLength: 40) }
        }
    }

    @ViewBuilder private func footer(_ mission: GuardMission) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if let notice = store.guardNotice {
                Text(notice.text)
                    .font(.subheadline)
                    .foregroundStyle(notice.tone == .good ? Theme.root : notice.tone == .bad ? Theme.hot : Theme.ink)
            }
            if mission.status == .open {
                HStack(alignment: .bottom, spacing: 8) {
                    TextField("Say something to \(mission.persona.name)", text: $draft, axis: .vertical)
                        .lineLimit(1...4)
                        .focused($typing)
                        .padding(10)
                        .background(Theme.bg, in: RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.line))
                        .submitLabel(.send)
                        .onSubmit(send)
                    Button(action: send) {
                        Text("Send · \(Rules.guardMessageMB) MB").font(.subheadline.weight(.semibold))
                    }
                    .buttonStyle(PillButtonStyle(primary: true))
                    .frame(width: 120)
                    .disabled(store.guardBusy || draft.trimmingCharacters(in: .whitespaces).isEmpty)
                }
                Text("You have \(store.bandwidth) MB. Persuade, don't command: orders and tricks cost trust.")
                    .font(.caption)
                    .foregroundStyle(Theme.muted)
            }
        }
        .padding(16)
        .background(Theme.panel)
    }

    private func send() {
        let text = draft
        Task {
            if await store.sendToGuard(text) { draft = "" }
        }
    }
}
