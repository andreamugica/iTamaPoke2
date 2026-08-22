# iTamaPoke2

![Platform](https://img.shields.io/badge/platform-iPhone%20%2B%20Apple%20Watch-black?logo=apple&logoColor=white)
![Code](https://img.shields.io/badge/code-custom%20license-blue)
![Status](https://img.shields.io/badge/status-foundation%20build%2C%20in%20progress-yellow)

A personal-build port of [DylanPDao/TamaPoke](https://github.com/DylanPDao/TamaPoke)
— a much larger, ~3x-bigger fork of the gen-1-Pokémon-inspired tamagotchi
firmware [socquique/TamaPoke](https://github.com/socquique/TamaPoke) targets —
to iPhone and Apple Watch. This fork adds a 493-species Pokédex spanning
Kanto/Johto/Hoenn/Sinnoh, individual values (IVs), a full turn-based battle
engine, a 4-region gym ladder with badges, and a party + box system on top of
the original's care simulator. The game logic itself is unchanged here: the
same C++ that runs on the physical board compiles and runs in this app too,
just drawn on a different screen.

This is the **sibling project** to [iTamaPoke](../iTamaPoke), which ports the
smaller original firmware using the same strategy. If you want the smaller,
more finished 151-species game today, use that one — iTamaPoke2 is a
foundation-first build: the whole new engine is compiled in and bridged, but
only the original's screen set is wired up to it so far. See **Status**
below before you assume something isn't here — it may just not be *drawn*
yet.

> **Personal use only. Do not publish or hand out builds — including
> reskinned versions (different creatures, same engine).**
> See [License](#license) before doing anything with this.

---

## Status

The whole upstream engine — pet care, battle, party/box, save export, the
Game Boy synth — is vendored and compiled unmodified via the `upstream/`
submodule and bridged into Objective-C++ (`Sources/Core/TP*.h/.mm`). Both the
original iTamaPoke screen set and the systems this fork adds on top of it are
now drawn on screen and wired to the real bridges — no reimplemented game
logic in Swift anywhere.

**Working:**
- The original screen set, running against the new 493-species engine: idle
  scene, starter selection, egg and hatching, feed menu, bath, the Pokédex
  gallery (all 493 species — spot-check a Sinnoh-range entry like #450+ to
  confirm it isn't silently truncated to the old 151), the four-page stat
  card, the ball minigame, the training sack, the rename keyboard, settings,
  and the evolution / farewell / runaway decisions with their animations.
- **Battle.** `Sources/Shared/BattleScreen.swift`, backed by
  `Sources/Core/TPBattle.h/.mm`: region → gym trainer roster → a real
  turn-based fight (move selection, HP bars, damage/status/faint feedback,
  win/lose resolution, badge award on a gym win). All turn resolution —
  damage, crits, STAB, ailments, AI move choice — comes straight out of
  `battleAct`/`battleEndTurn`/`aiChooseMove`; Swift only renders it and
  forwards taps.
- **Party / box.** `Sources/Shared/PartyBoxScreen.swift`, backed by
  `Sources/Core/TPParty.h/.mm`: the 6 party slots + 18 box slots, per-slot
  stats, swap between party and box, release.
- **Trainer / gym / badge navigation**, backed by `Sources/Core/TPTrainers.h/.mm`:
  region picker feeding the gym ladder, badges tracked as they're earned.
- **Save export/import**, through the Files app (`Sources/Shared/TPSaveFile.swift`),
  backed by `Sources/Core/TPSave.h/.mm`: a binary blob (`iTamaPoke2-save.tpk2`)
  in the same magic/version/checksum format the firmware's own serial-console
  `EXPORT`/`IMPORT` commands use, validated whole before anything is written.

**Known scope-downs, not bugs:**
- Battle and party/box use the same shared SwiftUI views on iOS and watchOS
  (no platform-specific layout split) — both targets build successfully, but
  the small-screen fit on watchOS has not been visually verified in Simulator
  the way the iOS flow has. Worth a pass before relying on it there.
- The stat card's old "box" concept from iTamaPoke (which meant *wild-caught*
  species in a different, incompatible fork iTamaPoke's bridge had partly
  absorbed) has been retired rather than faked — see `Sources/Core/TPPet.mm`'s
  header comment for why. Party/box is the real replacement for that concept
  in this fork; see the Party/Box screen instead.

**Excluded entirely, not next-phase — a deliberate scope decision:**
- **LAN link battles** (`upstream/link.cpp`/`linknow.cpp`) are not built into
  this app at all, and `project.yml` does not even compile those two files
  in. Per upstream's own `HANDOVER.md`, that transport "has never executed
  on hardware" — it's an unproven, two-board-only feature even in the
  source firmware, so there is nothing working to port.
- **Trading** was never implemented upstream either (`HANDOVER.md`: "Discussed,
  not started"). Nothing to port.

**One deliberate difference from the firmware, same as iTamaPoke:** the
settings screen has no manual clock. The board sets its own clock by hand
because it has no other way to know the time; the phone already knows, so
this port just uses that instead.

---

## How the port works

Same strategy as [iTamaPoke](../iTamaPoke), applied to a bigger upstream:
`Sources/Core/*.mm` is a thin Objective-C++ bridge around the vendored C++,
and Swift/SwiftUI only renders it — nothing about the simulation, battle
resolution, stat decay, evolution rules, egg odds, or gym rosters is
reimplemented in Swift.

The one structural difference from iTamaPoke: there is **no
`upstream-expanded` split**. iTamaPoke needed that because it vendored a
second, patched `pet.cpp` from a different, incompatible fork alongside its
submodule (see `iTamaPoke/upstream-expanded/README.md`). Here there is only
one upstream, DylanPDao/TamaPoke, used as an ordinary git submodule with no
forked-source conflict to route around — `project.yml` points
`Sources/Core`'s bridge straight at `upstream/*.cpp`.

`Sources/Core/TPPet.h`'s public surface is kept **identical** to iTamaPoke's,
even though the underlying `Pet` class is very different (IVs, moves, a much
bigger dex) — that is what lets `Sources/Shared/*.swift` (the idle scene, the
stat card, the minigames, the whole rendering layer) compile and run
**unmodified** against the new engine. See `TPPet.mm`'s header comment for
the handful of members that have no backing in this fork (the old
personality/daily-goal/box-catching section, itself already a port from a
*third*, incompatible fork) and return honest empty values rather than
invented data.

---

## Build

```bash
git submodule update --init --recursive
xcodegen generate
xcodebuild -project TamaPoke2.xcodeproj -scheme TamaPoke2 \
  -destination 'generic/platform=iOS Simulator' build
```

The watchOS scheme is `TamaPoke2Watch`.

---

## Sprites

Same non-distribution reasoning as iTamaPoke: sprite art is fan work derived
from PMD SpriteCollab (CC BY-NC), so it's never baked into a committed build
— `Resources/mons/` is gitignored.

**Unlike what was assumed going in, DylanPDao/TamaPoke does *not* ship
pre-built `.bin` sprite files in its own repository** — `tools/sdcard/mons/`
is itself gitignored upstream (`upstream/.gitignore`), despite
`upstream/tools/assets/README.md` describing them as versioned. `Scripts/
fetch_sprites.sh` still works exactly like iTamaPoke's — it copies whatever
is already packed at `upstream/tools/sdcard/mons/*.bin` into
`Resources/mons/` — but on a fresh submodule checkout that source directory
is simply empty. You (or CI) must run upstream's own Python packer first:

```bash
cd upstream
pip3 install Pillow
python3 tools/pack_pmd.py            # the whole 493-species dex + shiny (large; ~1-2 hours over the SpriteCollab rate limit)
python3 tools/pack_pmd.py 1 4 7 387  # or just a few species, for local testing
python3 tools/make_thumbs.py         # regenerates the Pokédex grid atlas -- needs EVERY species packed first
cd ..
Scripts/fetch_sprites.sh all         # now copies from upstream/tools/sdcard/mons into Resources/mons
xcodegen generate
```

`make_thumbs.py` builds one atlas sized for the full `DEX_COUNT` (493) and
errors on any missing species file, so the Pokédex gallery's thumbnails need
the full pack even if the main-screen sprite set is partial — a species with
no full sprite still falls back to the firmware's own "no sprites" notice
gracefully, same as iTamaPoke.

---

## Saves and the Files app

Not yet reconnected this session — see **Status** above (`TPSave`). Today,
each process (iOS app, Watch app) keeps whatever this fork's own NVS-shaped
`Preferences` shim persists locally; there is no Files-app export/import
flow yet.

---

## License

- **This port's own code** (the Swift/watchOS layer, scripts, docs):
  **[LICENSE](LICENSE)** — a short custom license, not a standard
  open-source one. Personal use and modification are free; publishing or
  handing out any build (including a reskinned one) needs the copyright
  holder's permission first. Read it — it's a few screens, not forty.
- **The `upstream/` submodule itself**: not ours to relicense — get it
  directly from [its own repository](https://github.com/DylanPDao/TamaPoke)
  under its own MIT terms (itself a fork of
  [socquique/TamaPoke](https://github.com/socquique/TamaPoke), also MIT).
- **Pokémon names, designs, and sprites**: © Nintendo / Game Freak / The
  Pokémon Company; sprite art from
  [PMD SpriteCollab](https://github.com/PMDCollab/SpriteCollab) (CC BY-NC
  4.0); trainer avatar art derived from the Pokémon Red/Blue disassembly,
  which upstream itself flags as unlicensed for redistribution. **None of
  this is distributed by this repository's own tracked files** — see
  [Sprites](#sprites) for how it's added locally after a build.

This is an unofficial fan project, not affiliated with or endorsed by
Nintendo. Full accounting of what is and isn't covered: [NOTICE](NOTICE).

---

## Credits

Original game design, engine, and hardware: **Quique Tortosa**
([socquique/TamaPoke](https://github.com/socquique/TamaPoke)). This fork's
battle engine, gym ladders, party/box, IVs, save export, and dex expansion:
**Dylan Dao** ([DylanPDao/TamaPoke](https://github.com/DylanPDao/TamaPoke)).
Sprites: [PMD SpriteCollab](https://github.com/PMDCollab/SpriteCollab). Base
stats and learnsets: [PokéAPI](https://pokeapi.co). Gym badges:
[SteGriff/pokemon-badges](https://github.com/SteGriff/pokemon-badges) (CC BY
3.0). Gym rosters verified against
[pret/pokecrystal](https://github.com/pret/pokecrystal),
[pret/pokeemerald](https://github.com/pret/pokeemerald), and pokeplatinum
data by upstream's own `tools/verify_rosters.py`. Pokémon is a trademark of
Nintendo / Game Freak / The Pokémon Company.

---

## Upstream

Submodule at `upstream/`, tracking `DylanPDao/TamaPoke` `main` (tag `v3.4` at
the time this port was started). To pull in upstream fixes:

```bash
git submodule update --remote upstream
```

Then rebuild — the bridge layer (`Sources/Core`) is the only coupling, so
most upstream changes cost nothing on this side. A change to `Pet`'s public
members, or to `i18n.h`'s `StrId` enum, is the one kind of upstream change
that can require touching `TPPet.mm`.
