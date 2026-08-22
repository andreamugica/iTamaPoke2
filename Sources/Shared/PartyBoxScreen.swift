//
// Party (6 fighting slots) + Box (18 storage slots) management -- new this
// phase. Everything here reads TPParty.shared and calls its add/replace/
// release/swap methods directly; no party mutation logic is reimplemented,
// this file only renders TPPartyMon values and forwards taps.
//
// Reference: upstream/docs/screens/box.png, player.png, player2.png.
//

import SwiftUI

struct PartyBoxScreen: View {
    @Environment(\.dismiss) private var dismiss
    @State private var refresh = 0   // bumped after any mutation so the lists reread TPParty.shared
    @State private var selected: PartyBoxSlot?

    private var party: [TPPartyMon] { TPParty.shared.partySlots }
    private var box: [TPPartyMon] { TPParty.shared.boxSlots }

    var body: some View {
        NavigationStack {
            List {
                Section("Party (\(TPParty.shared.count)/6)") {
                    ForEach(0..<party.count, id: \.self) { i in
                        SlotRow(mon: party[i]) { selected = PartyBoxSlot(index: i, inBox: false) }
                    }
                }
                Section("Box (\(TPParty.shared.boxCount)/18)") {
                    ForEach(0..<box.count, id: \.self) { i in
                        SlotRow(mon: box[i]) { selected = PartyBoxSlot(index: i, inBox: true) }
                    }
                }
            }
            .id(refresh)
            .navigationTitle("Party & Box")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
            .sheet(item: $selected) { slot in
                SlotDetailView(slot: slot) {
                    selected = nil
                    refresh += 1
                }
            }
        }
    }
}

struct PartyBoxSlot: Identifiable {
    let index: Int
    let inBox: Bool
    var id: String { "\(inBox ? "box" : "party")-\(index)" }
}

private struct SlotRow: View {
    let mon: TPPartyMon
    let onTap: () -> Void
    var body: some View {
        Button(action: onTap) {
            HStack {
                if mon.empty {
                    Image(systemName: "circle.dashed").foregroundColor(.secondary)
                    Text("Empty").foregroundColor(.secondary)
                } else {
                    TPThumbImage(dex: mon.dex, size: 40)
                    VStack(alignment: .leading) {
                        HStack(spacing: 4) {
                            Text(mon.nickname.isEmpty ? TPDexName(mon.dex) : mon.nickname)
                                .font(.subheadline.bold())
                            if mon.shiny { Image(systemName: "sparkles").font(.caption2) }
                        }
                        Text("Lv.\(mon.level)").font(.caption).foregroundColor(.secondary)
                    }
                    Spacer()
                    Image(systemName: "chevron.right").font(.caption).foregroundColor(.secondary)
                }
            }
        }
        .foregroundColor(.primary)
    }
}

private struct SlotDetailView: View {
    let slot: PartyBoxSlot
    let onChanged: () -> Void
    @Environment(\.dismiss) private var dismiss

    private var mon: TPPartyMon {
        slot.inBox ? TPParty.shared.boxSlots[slot.index] : TPParty.shared.partySlots[slot.index]
    }

    var body: some View {
        NavigationStack {
            if mon.empty {
                emptySlotBody
            } else {
                filledSlotBody
            }
        }
    }

    private var emptySlotBody: some View {
        VStack(spacing: 16) {
            Image(systemName: "circle.dashed").font(.largeTitle).foregroundColor(.secondary)
            Text("Empty slot").foregroundColor(.secondary)
            if !slot.inBox {
                Text("Swap a box creature in from the Box section.")
                    .font(.caption).foregroundColor(.secondary).multilineTextAlignment(.center)
                    .padding(.horizontal)
            }
        }
        .padding()
        .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } } }
    }

    private var filledSlotBody: some View {
        List {
            Section {
                HStack {
                    TPThumbImage(dex: mon.dex, size: 64)
                    VStack(alignment: .leading) {
                        Text(mon.nickname.isEmpty ? TPDexName(mon.dex) : mon.nickname)
                            .font(.title3.bold())
                        Text("Lv.\(mon.level)\(mon.shiny ? "  ✨" : "")").foregroundColor(.secondary)
                    }
                }
            }
            Section("IVs / Training") {
                statRow("HP IV", Int(mon.ivHp))
                statRow("ATK IV", Int(mon.ivAtk)); statRow("ATK training", Int(mon.trAtk))
                statRow("DEF IV", Int(mon.ivDef)); statRow("DEF training", Int(mon.trDef))
                statRow("SPE IV", Int(mon.ivSpe)); statRow("SPE training", Int(mon.trSpe))
                statRow("Medals", Int(mon.medals))
            }
            Section("Moves") {
                let moves = mon.moves
                ForEach(0..<moves.count, id: \.self) { i in
                    let id = UInt8(truncating: moves[i])
                    HStack {
                        Text(TPMoveInfo.name(forMove: id))
                        Spacer()
                        if id != 0 { TypeChip(type: TPMoveInfo.type(forMove: id)) }
                    }
                }
            }
            Section {
                if slot.inBox {
                    if let free = firstFreePartySlot() {
                        Button("Send to Party") {
                            TPParty.shared.swapPartySlot(UInt(free), withBoxSlot: UInt(slot.index))
                            onChanged()
                        }
                    } else {
                        Text("Party is full").foregroundColor(.secondary)
                    }
                    Button("Release", role: .destructive) {
                        TPParty.shared.boxRelease(atSlot: UInt(slot.index))
                        onChanged()
                    }
                } else {
                    if let free = firstFreeBoxSlot() {
                        Button("Send to Box") {
                            TPParty.shared.swapPartySlot(UInt(slot.index), withBoxSlot: UInt(free))
                            onChanged()
                        }
                    } else {
                        Text("Box is full").foregroundColor(.secondary)
                    }
                    Button("Release", role: .destructive) {
                        TPParty.shared.release(atSlot: UInt(slot.index))
                        onChanged()
                    }
                }
            }
        }
        .navigationTitle(mon.nickname.isEmpty ? TPDexName(mon.dex) : mon.nickname)
        .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } } }
    }

    private func statRow(_ label: String, _ value: Int) -> some View {
        HStack { Text(label); Spacer(); Text("\(value)").foregroundColor(.secondary) }
    }

    private func firstFreePartySlot() -> Int? {
        let s = TPParty.shared.partySlots
        for (i, m) in s.enumerated() where m.empty { return i }
        return nil
    }
    private func firstFreeBoxSlot() -> Int? {
        let s = TPParty.shared.boxSlots
        for (i, m) in s.enumerated() where m.empty { return i }
        return nil
    }
}
