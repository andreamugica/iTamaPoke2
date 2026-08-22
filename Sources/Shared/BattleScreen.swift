//
// Region -> gym ladder -> turn-based fight, all new this phase. Backed
// entirely by the TPBattle/TPParty/TPTrainers Objective-C++ bridges -- this
// file only renders TPCombatant/TPTrainer state and forwards taps to
// TPBattle's turn-resolution calls (battleAct/battleEndTurn/aiChooseMove/
// battleMovesFirst). No damage/AI/turn-order math is reimplemented here.
//
// Deliberately regular SwiftUI (NavigationStack/List/Button) rather than
// PetScreen's hand-drawn Canvas: that renderer's hit-test layout was built
// for the original small screen set (idle/gallery/card/keyboard/settings),
// and re-deriving a whole pixel-accurate layout for a move-menu + two HP
// bars would not make the battle any more backed by the real engine. Layout
// is guided by upstream/docs/screens/{region,gympick,gymsj,btlmenu,btlmoves,
// win,moves}.png -- region list, then a trainer ladder, then a move menu
// with HP bars for both sides.
//

import SwiftUI

// MARK: - Small shared bits

/// A species' Pokedex thumbnail, or a placeholder circle when the sprite
/// bundle (never committed -- see README "Sprites") is not present.
struct TPThumbImage: View {
    let dex: Int16
    var size: CGFloat = 56

    var body: some View {
        Group {
            if let cg = TPThumbs.shared.image(dex: dex, silhouette: false) {
                Image(decorative: cg, scale: 1)
                    .interpolation(.none)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
            } else {
                Image(systemName: "questionmark.circle")
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .foregroundColor(Color(UI.track))
            }
        }
        .frame(width: size, height: size)
    }
}

struct HPBar: View {
    let hp: Int
    let maxHp: Int
    var body: some View {
        GeometryReader { geo in
            let frac = maxHp > 0 ? max(0, min(1, CGFloat(hp) / CGFloat(maxHp))) : 0
            let color: UInt16 = frac > 0.5 ? UI.barOK : (frac > 0.2 ? UI.barWarn : UI.barBad)
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 5).fill(Color(UI.track))
                RoundedRectangle(cornerRadius: 5).fill(Color(color))
                    .frame(width: geo.size.width * frac)
            }
        }
        .frame(height: 12)
    }
}

/// Type-coloured chip, matching upstream's TYPE_COL palette (via TPMoveInfo).
struct TypeChip: View {
    let type: UInt8
    var body: some View {
        Text(TPMoveInfo.name(forType: type))
            .font(.caption2.bold())
            .padding(.horizontal, 6).padding(.vertical, 2)
            .background(Color(TPMoveInfo.color(forType: type)))
            .foregroundColor(.black.opacity(0.75))
            .clipShape(Capsule())
    }
}

// MARK: - Flow container

/// Entry point, presented from the stat card's Battle page. Owns the whole
/// region -> trainer -> fighter -> arena flow as a simple state machine
/// rather than pushing view-model objects around.
struct BattleFlowView: View {
    @ObservedObject var model: GameModel
    @Environment(\.dismiss) private var dismiss

    @State private var region: Int?
    @State private var trainerIndex: Int?
    @State private var hard = false
    @State private var fighterSlot: Int?   // party slot; nil = the live pet
    @State private var arenaKey = 0        // bumped to force a fresh BattleArenaView on rematch

    var body: some View {
        NavigationStack {
            Group {
                if let region, let trainerIndex {
                    BattleArenaView(model: model, region: region, trainerIndex: trainerIndex,
                                     hard: hard, fighterSlot: fighterSlot,
                                     onLeave: { self.trainerIndex = nil })
                        .id(arenaKey)
                } else if let region {
                    TrainerPickerView(region: region, hard: $hard) { idx in
                        self.trainerIndex = idx
                        self.arenaKey += 1
                    }
                } else {
                    RegionPickerView { self.region = $0 }
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
                if region != nil {
                    ToolbarItem(placement: .automatic) {
                        Button("Back") {
                            if trainerIndex != nil { trainerIndex = nil }
                            else { region = nil }
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Region picker

private struct RegionPickerView: View {
    let onPick: (Int) -> Void
    var body: some View {
        List {
            Section("Regions") {
                ForEach(0..<Int(TPTrainers.regionCount), id: \.self) { r in
                    Button {
                        onPick(r)
                    } label: {
                        HStack {
                            VStack(alignment: .leading) {
                                Text(TPTrainers.regionName(at: UInt(r)))
                                    .font(.headline)
                                let badges = TPPet.shared.badgeCount(inRegion: UInt(r), hard: false)
                                Text("\(badges)/\(Int(TPTrainers.gymCount)) badges")
                                    .font(.caption).foregroundColor(.secondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right").foregroundColor(.secondary)
                        }
                    }
                }
            }
        }
        .navigationTitle("Gym Regions")
    }
}

// MARK: - Trainer picker

private struct TrainerPickerView: View {
    let region: Int
    @Binding var hard: Bool
    let onPick: (Int) -> Void

    var body: some View {
        List {
            Section {
                Toggle("Hard mode", isOn: $hard)
            }
            Section("Ladder") {
                ForEach(0..<Int(TPTrainers.trainerCountPerRegion), id: \.self) { i in
                    if let t = TPTrainers.trainer(at: UInt(i), inRegion: UInt(region)) {
                        let isGym = i < Int(TPTrainers.gymCount)
                        let earned = TPPet.shared.hasBadge(inRegion: UInt(region), trainer: UInt(i), hard: hard)
                        Button { onPick(i) } label: {
                            HStack(spacing: 10) {
                                ForEach(Array(t.team.prefix(3).enumerated()), id: \.offset) { _, mon in
                                    TPThumbImage(dex: Int16(mon.dex), size: 34)
                                }
                                VStack(alignment: .leading) {
                                    Text(t.name).font(.headline)
                                    Text("\(t.place) - \(kindLabel(isGym: isGym, index: i)) - \(t.team.count) mon(s)")
                                        .font(.caption2).foregroundColor(.secondary)
                                }
                                Spacer()
                                if earned {
                                    Image(systemName: "checkmark.seal.fill").foregroundColor(.green)
                                }
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle(TPTrainers.regionName(at: UInt(region)))
    }

    private func kindLabel(isGym: Bool, index: Int) -> String {
        if isGym { return "Gym Leader" }
        let elite4Start = Int(TPTrainers.trainerCountPerRegion) - Int(TPTrainers.elite4Count) - 1
        if index < elite4Start + Int(TPTrainers.elite4Count) { return "Elite Four" }
        return "Champion"
    }
}

// MARK: - Battle arena

/// One trainer fight: the player's live pet or a chosen party member against
/// the trainer's whole team, chained one KO at a time exactly like
/// upstream's own headless gym simulator (tools/emu/tests/gym_test.cpp).
private struct BattleArenaView: View {
    @ObservedObject var model: GameModel
    let region: Int
    let trainerIndex: Int
    let hard: Bool
    let fighterSlot: Int?
    let onLeave: () -> Void

    @State private var fighterChosen = false
    @State private var chosenSlot: Int?    // nil = the live pet, once fighterChosen is true
    @StateObject private var battle = BattleState()

    var body: some View {
        Group {
            if !fighterChosen {
                FighterPickerView(preselect: fighterSlot) { slot in
                    self.chosenSlot = slot
                    self.fighterChosen = true
                    startBattle(slot: slot)
                }
            } else {
                arena
            }
        }
    }

    private func startBattle(slot: Int?) {
        guard let trainer = TPTrainers.trainer(at: UInt(trainerIndex), inRegion: UInt(region)) else { return }
        let iv = hard ? TPTrainers.hardIV : TPTrainers.easyIV
        let enemies = trainer.team.compactMap {
            TPCombatant(forTrainerDex: Int16($0.dex), level: $0.level, iv: iv)
        }
        let player: TPCombatant?
        if let slot {
            player = TPCombatant(fromPartySlot: UInt(slot))
        } else {
            let pet = model.pet
            player = TPCombatant(dex: pet.speciesId, level: pet.level,
                                    hp: pet.vitStat, atk: pet.atkStat, def: pet.defStat,
                                    spa: pet.spaStat, spd: pet.spdStat, spe: pet.speStat,
                                    moves: pet.moves, shiny: pet.shiny,
                                    name: pet.nick.isEmpty ? TPDexName(pet.speciesId) : pet.nick)
        }
        guard let player, !enemies.isEmpty else { return }
        let isGym = trainerIndex < Int(TPTrainers.gymCount)
        battle.begin(player: player, enemyTeam: enemies, hard: hard,
                     region: region, trainerIndex: trainerIndex, isGym: isGym)
    }

    private var arena: some View {
        VStack(spacing: 14) {
            if let trainer = TPTrainers.trainer(at: UInt(trainerIndex), inRegion: UInt(region)) {
                Text(trainer.name).font(.title3.bold())
            }

            if let foe = battle.enemy {
                CombatantRow(c: foe, alignment: .leading)
            }

            Spacer(minLength: 4)

            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(Array(battle.log.enumerated()), id: \.offset) { i, line in
                            Text(line).font(.footnote).id(i)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(height: 110)
                .background(Color(UI.bgDay).opacity(0.4))
                .cornerRadius(8)
                .onChange(of: battle.log.count) { _, _ in
                    if let last = battle.log.indices.last {
                        proxy.scrollTo(last, anchor: .bottom)
                    }
                }
            }

            Spacer(minLength: 4)

            if let player = battle.player {
                CombatantRow(c: player, alignment: .trailing)
            }

            moveMenu
        }
        .padding()
        .navigationTitle("Battle")
        .toolbar {
            ToolbarItem(placement: .automatic) {
                Button("Flee") { onLeave() }
            }
        }
        .alert("Victory!", isPresented: Binding(get: { battle.outcome == .win }, set: { _ in })) {
            Button("Continue") { onLeave() }
        } message: {
            Text(battle.badgeAwarded ? "You beat \(battle.trainerName ?? "the trainer") and won a badge!"
                                      : "You beat \(battle.trainerName ?? "the trainer")!")
        }
        .alert("Defeat", isPresented: Binding(get: { battle.outcome == .lose }, set: { _ in })) {
            Button("Retry") { startBattle(slot: chosenSlot) }
            Button("Leave", role: .cancel) { onLeave() }
        } message: {
            Text("Your fighter fainted.")
        }
    }

    // Plain HStack/VStack rows rather than LazyVGrid: this menu is not inside
    // a ScrollView, and LazyVGrid's layout/hit-testing is only reliably eager
    // inside a scrollable container -- outside one it rendered visually but
    // silently ate every tap during simulator verification. Four fixed slots
    // never need laziness anyway.
    private var moveMenu: some View {
        let moves = battle.player?.moves ?? []
        func button(_ slot: Int) -> some View {
            let moveId = slot < moves.count ? UInt8(truncating: moves[slot]) : 0
            return Button {
                battle.playerAct(moveSlot: slot)
            } label: {
                VStack(spacing: 2) {
                    Text(TPMoveInfo.name(forMove: moveId)).font(.subheadline.bold())
                    if moveId != 0 {
                        HStack {
                            TypeChip(type: TPMoveInfo.type(forMove: moveId))
                            Text("PWR \(TPMoveInfo.power(forMove: moveId))").font(.caption2)
                        }
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(8)
                .background(Color(UI.white))
                .cornerRadius(8)
            }
            .buttonStyle(.plain)
            .disabled(moveId == 0 || battle.outcome != .ongoing || battle.busy)
        }
        return VStack(spacing: 8) {
            HStack(spacing: 8) { button(0); button(1) }
            HStack(spacing: 8) { button(2); button(3) }
        }
    }
}

private struct CombatantRow: View {
    let c: TPCombatant
    let alignment: HorizontalAlignment
    var body: some View {
        VStack(alignment: alignment, spacing: 4) {
            HStack {
                if alignment == .trailing { Spacer() }
                TPThumbImage(dex: c.dex, size: 44)
                VStack(alignment: alignment) {
                    Text("\(c.name.isEmpty ? TPDexName(c.dex) : c.name) Lv.\(c.level)")
                        .font(.subheadline.bold())
                    Text("HP \(c.hp)/\(c.maxHp)").font(.caption2)
                }
                if alignment == .leading { Spacer() }
            }
            HPBar(hp: Int(c.hp), maxHp: Int(c.maxHp)).frame(width: 220)
        }
    }
}

// MARK: - Fighter picker

private struct FighterPickerView: View {
    let preselect: Int?
    let onPick: (Int?) -> Void

    var body: some View {
        List {
            Section("Your Party") {
                let slots = TPParty.shared.partySlots
                ForEach(0..<slots.count, id: \.self) { i in
                    let m = slots[i]
                    if !m.empty {
                        Button {
                            onPick(i)
                        } label: {
                            HStack {
                                TPThumbImage(dex: m.dex, size: 40)
                                VStack(alignment: .leading) {
                                    Text(m.nickname.isEmpty ? TPDexName(m.dex) : m.nickname)
                                    Text("Lv.\(m.level)").font(.caption).foregroundColor(.secondary)
                                }
                            }
                        }
                    }
                }
            }
            Section("Or") {
                Button {
                    onPick(nil)
                } label: {
                    Label("Fight with your live creature", systemImage: "heart.fill")
                }
            }
        }
        .navigationTitle("Choose your fighter")
        .onAppear {
            // If exactly one obvious choice was pre-resolved by the caller
            // (a non-empty party exists), still let the player confirm here
            // rather than silently locking a slot in -- this screen is the
            // "species select" step the brief calls for.
        }
    }
}

// MARK: - Battle state / turn loop

/// Owns the live turn loop. Every mutation here is a direct call into
/// TPBattle's forwarding methods (battleAct/battleEndTurn/aiChooseMove/
/// battleMovesFirst) -- this class only sequences those calls and narrates
/// their TPBattleTurnResult output; it computes no damage or odds itself.
@MainActor
final class BattleState: ObservableObject {
    enum Outcome { case ongoing, win, lose }

    @Published var log: [String] = []
    @Published var outcome: Outcome = .ongoing
    @Published var busy = false
    @Published private(set) var refreshTick = 0   // bumped so @Published reads force a redraw of the mutable TPCombatants

    private(set) var player: TPCombatant?
    private var enemyTeam: [TPCombatant] = []
    private var enemyIndex = 0
    private var hard = false
    private var region = 0
    private var trainerIndex = 0
    private var isGym = false
    private(set) var badgeAwarded = false

    var enemy: TPCombatant? { enemyIndex < enemyTeam.count ? enemyTeam[enemyIndex] : nil }
    var trainerName: String? { TPTrainers.trainer(at: UInt(trainerIndex), inRegion: UInt(region))?.name }

    func begin(player: TPCombatant, enemyTeam: [TPCombatant], hard: Bool,
               region: Int, trainerIndex: Int, isGym: Bool) {
        self.player = player
        self.enemyTeam = enemyTeam
        self.enemyIndex = 0
        self.hard = hard
        self.region = region
        self.trainerIndex = trainerIndex
        self.isGym = isGym
        self.outcome = .ongoing
        self.badgeAwarded = false
        self.log = ["A trainer battle begins!"]
    }

    func playerAct(moveSlot: Int) {
        guard outcome == .ongoing, !busy, let player, let foe = enemy else { return }
        let moves = player.moves
        guard moveSlot < moves.count else { return }
        let moveId = UInt8(truncating: moves[moveSlot])
        guard moveId != 0 else { return }

        busy = true
        let enemyMove = TPBattle.aiChooseMove(for: foe, foe: player, smart: hard)

        var first: (TPCombatant, TPCombatant, UInt8)
        var second: (TPCombatant, TPCombatant, UInt8)
        let playerFirst = enemyMove == 0
            || TPBattle.combatant(player, movesFirstWithMove: moveId, against: foe, move: enemyMove)
        if playerFirst {
            first = (player, foe, moveId)
            second = (foe, player, enemyMove)
        } else {
            first = (foe, player, enemyMove)
            second = (player, foe, moveId)
        }

        act(attacker: first.0, defender: first.1, move: first.2)
        if !first.1.fainted, second.2 != 0 {
            act(attacker: second.0, defender: second.1, move: second.2)
        }

        if !player.fainted {
            let r = TPBattle.endTurn(for: player)
            narrateEndTurn(name: player.name.isEmpty ? TPDexName(player.dex) : player.name, r: r)
        }
        if !foe.fainted {
            let r = TPBattle.endTurn(for: foe)
            narrateEndTurn(name: foe.name.isEmpty ? TPDexName(foe.dex) : foe.name, r: r)
        }

        refreshTick += 1
        checkOutcome()
        busy = false
    }

    private func act(attacker: TPCombatant, defender: TPCombatant, move: UInt8) {
        guard move != 0 else { return }
        let r = TPBattle.act(withAttacker: attacker, defender: defender, move: move)
        narrate(attackerName: attacker.name.isEmpty ? TPDexName(attacker.dex) : attacker.name,
                defenderName: defender.name.isEmpty ? TPDexName(defender.dex) : defender.name, r: r)
    }

    private func narrate(attackerName: String, defenderName: String, r: TPBattleTurnResult) {
        if r.skipped { log.append("\(attackerName) can't move!"); return }
        if r.missed { log.append("\(attackerName)'s attack missed!"); return }
        var line = "\(attackerName) used \(TPMoveInfo.name(forMove: r.move))!"
        // A move's damage genuinely floors at 1 (see battleDamage in battle.cpp)
        // rather than ever landing on a true 0 unless it's immune or a status
        // move -- so a freshly-hatched creature's un-upgraded starting move
        // chipping a resistant opponent for 1 HP a turn is correct low-level
        // play, not a bug. Verified against the real engine standalone (see
        // the investigation this fix followed) before trusting that reading.
        if r.immune { line += " No effect." }
        else if r.damage > 0 {
            if r.crit { line += " Critical hit!" }
            if r.effPct > 100 { line += " Super effective!" }
            else if r.effPct > 0 && r.effPct < 100 { line += " Not very effective." }
        }
        log.append(line)
        if r.hurtSelf { log.append("\(attackerName) hurt itself in confusion!") }
        if r.inflicted != 0 { log.append("\(defenderName) was afflicted!") }
        if r.targetFainted { log.append("\(defenderName) fainted!") }
    }

    private func narrateEndTurn(name: String, r: TPBattleTurnResult) {
        if r.damage > 0 { log.append("\(name) is hurt by its ailment!") }
        if r.targetFainted { log.append("\(name) fainted!") }
    }

    private func checkOutcome() {
        guard let player else { return }
        if player.fainted {
            outcome = .lose
            return
        }
        if let foe = enemy, foe.fainted {
            enemyIndex += 1
            if enemyIndex >= enemyTeam.count {
                outcome = .win
                if isGym {
                    TPPet.shared.winBadge(inRegion: UInt(region), trainer: UInt(trainerIndex), hard: hard)
                    badgeAwarded = true
                }
            } else {
                log.append("\(trainerName ?? "The trainer") sends out \(enemy.map { $0.name.isEmpty ? TPDexName($0.dex) : $0.name } ?? "a new creature")!")
            }
        }
    }
}
