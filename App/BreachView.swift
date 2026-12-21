import SwiftUI
import RootwalkCore

/// Today's vault: the code slots, past guesses, notes, keypad and tools.
struct BreachView: View {
    @Environment(GameStore.self) private var store

    @State private var paywallOpen = false

    private let keys = [1, 2, 3, 4, 5, 6, 7, 8, 9, 0]

    private var heading: String {
        switch store.mode {
        case .daily: "Today's breach"
        case .archive: "Past vaults"
        case .training: "Training"
        }
    }

    /// The board shows unless the archive is locked or has nothing in it yet.
    private var showsBoard: Bool {
        store.mode != .archive || (!store.isLocked && !store.archiveDays.isEmpty)
    }

    // MARK: Archive

    @ViewBuilder private var archiveHeader: some View {
        if store.isLocked {
            VStack(alignment: .leading, spacing: 8) {
                Text("Replay every daily vault you missed, back to vault #1. Archive vaults are free to play and don't touch your streak.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.muted)
                Button("Unlock with Rootwalk Plus") { paywallOpen = true }
                    .buttonStyle(PillButtonStyle(primary: true))
            }
        } else if store.archiveDays.isEmpty {
            Text("No past vaults yet. The archive fills up from tomorrow.")
                .font(.subheadline)
                .foregroundStyle(Theme.muted)
        } else {
            Menu {
                ForEach(store.archiveDays, id: \.self) { day in
                    Button("Vault #\(day.vaultNumber) · \(GameStore.shortDate(day))\(archiveMark(day))") {
                        store.selectArchiveDay(day)
                    }
                }
            } label: {
                HStack {
                    Text("Vault #\(store.archiveDay.vaultNumber) · \(GameStore.shortDate(store.archiveDay))")
                    Spacer()
                    Image(systemName: "chevron.up.chevron.down")
                }
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, 12)
                .frame(minHeight: 44)
                .background(Theme.raised, in: RoundedRectangle(cornerRadius: 12))
            }
            .accessibilityLabel("Choose a past vault")
        }
    }

    private func archiveMark(_ day: DayKey) -> String {
        let daily = store.profile.days[day]?.vault.status
        let replay = store.profile.archive[day]?.status
        if daily == .won || replay == .won { return " · cracked" }
        if daily == .lost || replay == .lost { return " · traced" }
        return ""
    }

    var body: some View {
        let modeBinding = Binding(get: { store.mode }, set: { store.setMode($0) })

        Card {
            Text(heading).font(Theme.display(21))

            Picker("Mode", selection: modeBinding) {
                ForEach(Mode.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)

            if store.mode == .archive {
                archiveHeader
            }

            if showsBoard {
                HStack(alignment: .firstTextBaseline) {
                    Text(store.targetTitle).font(Theme.display(20))
                    Spacer()
                    Text(store.targetSubtitle).font(.footnote).foregroundStyle(Theme.muted)
                }

                slots

                (Text("Crack the 4-digit code. No digit repeats. ")
                    + Text("Locked").foregroundStyle(Theme.root).bold()
                    + Text(" means the right digit in the right slot; ")
                    + Text("loose").foregroundStyle(Theme.root).bold()
                    + Text(" means the right digit in the wrong slot."))
                    .font(.footnote)
                    .foregroundStyle(Theme.muted)

                guessLog

                if !store.isDone {
                    notes
                    keypad
                    tools
                }

                if let notice = store.notice {
                    Text(notice.text)
                        .font(.subheadline)
                        .foregroundStyle(notice.tone == .good ? Theme.root : notice.tone == .bad ? Theme.hot : Theme.ink)
                        .accessibilityAddTraits(.updatesFrequently)
                }

                if store.isDone {
                    ResultView()
                }
            }
        }
        .sheet(isPresented: $paywallOpen) { PaywallView() }
        .sensoryFeedback(.selection, trigger: store.entry.count)
        .sensoryFeedback(.impact(weight: .medium), trigger: store.vault.guesses.count)
        .sensoryFeedback(trigger: store.vault.status) { _, status in
            switch status {
            case .won: return .success
            case .lost: return .error
            case .open: return nil
            }
        }
    }

    // MARK: Slots

    private var slots: some View {
        HStack(spacing: 8) {
            ForEach(0..<Rules.codeLength, id: \.self) { i in
                let digit: Int? = store.isDone ? store.code[i] : (i < store.entry.count ? store.entry[i] : nil)
                let pickable = store.canPick(slot: i)
                Button {
                    store.probe(slot: i)
                } label: {
                    ZStack(alignment: .topTrailing) {
                        Text(digit.map(String.init) ?? " ")
                            .font(Theme.display(40))
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                        if !store.isDone, let hint = store.vault.probed[i] {
                            Text("\(hint)")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(Theme.gold)
                                .padding(.top, 4)
                                .padding(.trailing, 8)
                        }
                    }
                    .aspectRatio(1 / 1.05, contentMode: .fit)
                    .background(Theme.bg, in: RoundedRectangle(cornerRadius: 14))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14)
                            .stroke(
                                pickable ? Theme.gold : (i == store.entry.count && !store.isDone && !store.picking ? Theme.root : Theme.line),
                                style: StrokeStyle(lineWidth: 2, dash: pickable ? [6, 4] : [])
                            )
                    )
                }
                .buttonStyle(.plain)
                .disabled(!pickable)
                .accessibilityLabel(pickable ? "Probe slot \(i + 1)" : "Slot \(i + 1): \(digit.map(String.init) ?? "empty")")
            }
        }
    }

    // MARK: Past guesses

    private var guessLog: some View {
        let counts = store.isDaily ? [] : store.narrowingCounts
        return VStack(spacing: 6) {
            ForEach(Array(store.vault.guesses.enumerated()), id: \.offset) { i, guess in
                let fb = score(code: store.code, guess: guess)
                HStack(spacing: 10) {
                    Text("\(i + 1)").font(.footnote).foregroundStyle(Theme.muted).frame(width: 18)
                    Text(guess.map(String.init).joined(separator: " "))
                        .font(Theme.display(22))
                        .monospacedDigit()
                    Spacer(minLength: 4)
                    VStack(alignment: .trailing, spacing: 3) {
                        HStack(spacing: 5) {
                            ForEach(0..<Rules.codeLength, id: \.self) { p in pin(p < fb.locked ? .locked : p < fb.locked + fb.loose ? .loose : .miss) }
                        }
                        Text("\(fb.locked) locked · \(fb.loose) loose" + (counts.count > i + 1 ? " · \(formatCount(counts[i + 1])) left" : ""))
                            .font(.footnote)
                            .foregroundStyle(Theme.muted)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Theme.bg, in: RoundedRectangle(cornerRadius: 10))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Guess \(i + 1): \(guess.map(String.init).joined(separator: " ")). \(fb.locked) locked, \(fb.loose) loose.")
            }
        }
    }

    private enum PinKind { case locked, loose, miss }

    private func pin(_ kind: PinKind) -> some View {
        Circle()
            .fill(kind == .locked ? Theme.root : Color.clear)
            .overlay(Circle().stroke(kind == .miss ? Theme.raised : Theme.root, lineWidth: 2))
            .frame(width: 14, height: 14)
    }

    // MARK: Notes

    private var notes: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Your notes · free")
                Spacer()
                Text("Tap: out, then in, then clear")
            }
            .font(.footnote)
            .foregroundStyle(Theme.muted)

            HStack(spacing: 4) {
                ForEach(keys, id: \.self) { d in
                    let sniffed = store.vault.sniffed.contains(d)
                    let mark: NoteMark? = sniffed ? .out : store.vault.notes[d]
                    Button {
                        store.cycleNote(d)
                    } label: {
                        Text("\(d)")
                            .font(Theme.display(18))
                            .strikethrough(mark == .out)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .foregroundStyle(mark == .inCode ? Theme.onRoot : mark == .out ? Theme.faded : Theme.muted)
                            .background(mark == .inCode ? Theme.gold : mark == .out ? Theme.bg : Color.clear, in: RoundedRectangle(cornerRadius: 9))
                            .overlay(
                                RoundedRectangle(cornerRadius: 9)
                                    .stroke(mark == .inCode ? Theme.gold : Theme.line, style: StrokeStyle(lineWidth: 1, dash: mark == nil ? [3, 3] : []))
                            )
                    }
                    .buttonStyle(.plain)
                    .disabled(sniffed)
                    .accessibilityLabel("Note \(d): \(mark == .out ? "marked out" : mark == .inCode ? "marked in" : "unknown")")
                }
            }
        }
        .padding(.top, 4)
    }

    // MARK: Keypad and tools

    private var keypad: some View {
        VStack(spacing: 8) {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 5), spacing: 8) {
                ForEach(keys, id: \.self) { d in
                    let out = store.vault.isMarkedOut(d)
                    Button {
                        store.tapDigit(d)
                    } label: {
                        Text("\(d)")
                            .font(Theme.display(24))
                            .strikethrough(out)
                            .foregroundStyle(out ? Theme.faded : Theme.ink)
                            .frame(maxWidth: .infinity, minHeight: 52)
                            .background(out ? Theme.bg : Theme.raised, in: RoundedRectangle(cornerRadius: 12))
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.line))
                    }
                    .buttonStyle(.plain)
                    .disabled(store.entry.contains(d) || store.entry.count >= Rules.codeLength)
                    .opacity(store.entry.contains(d) || store.entry.count >= Rules.codeLength ? 0.35 : 1)
                    .accessibilityLabel(out ? "\(d), marked out" : "\(d)")
                }
            }
            HStack(spacing: 8) {
                Button("Delete") { store.deleteDigit() }
                    .buttonStyle(PillButtonStyle())
                    .disabled(store.entry.isEmpty)
                    .frame(maxWidth: 120)
                Button(store.isDaily ? "Run guess · \(store.vault.nextGuessCost) MB" : "Run guess") { store.runGuess() }
                    .buttonStyle(PillButtonStyle(primary: true))
                    .disabled(store.entry.count < Rules.codeLength)
            }
        }
    }

    private var tools: some View {
        HStack(spacing: 8) {
            toolButton(
                title: store.isDaily ? "Sniff · \(Rules.sniffMB) MB" : "Sniff",
                detail: "Crosses out a digit that isn't in the code"
            ) { store.sniff() }
            toolButton(
                title: store.picking ? "Cancel probe" : store.isDaily ? "Probe · \(Rules.probeMB) MB" : "Probe",
                detail: "Pick a slot and see its digit"
            ) { store.toggleProbe() }
        }
    }

    private func toolButton(title: String, detail: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.weight(.medium)).foregroundStyle(Theme.ink)
                Text(detail).font(.footnote).foregroundStyle(Theme.muted).multilineTextAlignment(.leading)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
            .background(Theme.raised, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.line))
        }
        .buttonStyle(.plain)
    }
}
