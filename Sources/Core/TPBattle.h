#pragma once
#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

// Objective-C facade over the upstream C++ battle engine (battle.h/battle.cpp).
//
// Deliberately thin, like TPPet: it forwards to the real turn-resolution
// functions rather than reimplementing any of them. No UI wiring yet -- this
// exists so Swift has something to call once a battle screen is built.
//
// A `TPCombatant` holds its own private C++ `Combatant` (see TPBattle.mm); it
// is a live, mutable creature-in-battle, not a value snapshot -- `hp`, status
// and stat stages change turn to turn exactly as they do upstream, and
// nothing here is ever written back to a Pet or a PartyMon.

@interface TPCombatant : NSObject

@property (nonatomic, readonly) int16_t dex;
@property (nonatomic, readonly) uint8_t level;
@property (nonatomic, readonly) uint16_t maxHp;
@property (nonatomic, readonly) uint16_t hp;
@property (nonatomic, readonly) BOOL fainted;
@property (nonatomic, readonly) BOOL shiny;
@property (nonatomic, readonly, copy) NSString *name;

// Base stats before stat stages, in SI_ATK/SI_DEF/SI_SPA/SI_SPD/SI_SPE order.
@property (nonatomic, readonly) uint16_t baseAtk;
@property (nonatomic, readonly) uint16_t baseDef;
@property (nonatomic, readonly) uint16_t baseSpa;
@property (nonatomic, readonly) uint16_t baseSpd;
@property (nonatomic, readonly) uint16_t baseSpe;

// Current stat stages, -6..+6.
@property (nonatomic, readonly) int8_t stageAtk;
@property (nonatomic, readonly) int8_t stageDef;
@property (nonatomic, readonly) int8_t stageSpa;
@property (nonatomic, readonly) int8_t stageSpd;
@property (nonatomic, readonly) int8_t stageSpe;

// Move ids (MoveId / index into MOVE_TBL), 0 = empty slot. Always MOVE_SLOTS (4)
// entries.
@property (nonatomic, readonly, copy) NSArray<NSNumber *> *moves;

// AIL_* from moves.h -- AIL_NONE (0) means healthy.
@property (nonatomic, readonly) uint8_t ailment;
@property (nonatomic, readonly) uint8_t ailTurns;
@property (nonatomic, readonly) uint8_t confuseTurns;
@property (nonatomic, readonly) BOOL recharge;
@property (nonatomic, readonly) uint8_t charging;

// Builds a combatant from a live party slot (0..PARTY_SLOTS-1) or a box slot
// (0..BOX_SLOTS-1), using the SAME `combatantFromParty()` upstream uses and
// the real global `party` instance -- so stats, moves and shininess are
// exactly what the party screen shows. Returns nil for an empty slot or an
// out-of-range index.
+ (nullable TPCombatant *)combatantFromPartySlot:(NSUInteger)slot;
+ (nullable TPCombatant *)combatantFromBoxSlot:(NSUInteger)slot;

// Builds a combatant from already-resolved stats, mirroring the private
// `fill()` helper `combatantFromPet()` uses internally in battle.cpp. This is
// the entry point for the LIVE pet: TPPet keeps its C++ `Pet` file-scope and
// private, so rather than reaching into it (or standing up a second `Pet`
// against the same NVS-equivalent store, which would be actively dangerous)
// the caller passes the stats TPPet already exposes as @objc properties.
// `moves` must have exactly 4 entries (pad with @0 for empty slots).
+ (TPCombatant *)combatantWithDex:(int16_t)dex
                             level:(uint8_t)level
                                hp:(uint16_t)hp
                               atk:(uint16_t)atk
                               def:(uint16_t)def
                               spa:(uint16_t)spa
                               spd:(uint16_t)spd
                               spe:(uint16_t)spe
                             moves:(NSArray<NSNumber *> *)moves
                             shiny:(BOOL)shiny
                              name:(NSString *)name;

// Builds a trainer's combatant exactly the way upstream's own headless gym
// simulator does it (tools/emu/tests/gym_test.cpp's `foeOf`): stand up a
// private `Pet` via `dbgHatchAs`, pin its four IVs to `iv` (pass
// `TPTrainers.hardIV`/`easyIV`), set `ageMinutes` from `level` so
// `Pet::level()` reports it back, call `relearnFromLevel()` so its moveset is
// whatever that level knows, then `combatantFromPet()`. This `Pet` is
// throwaway and never touches the store -- it is NOT the same object TPPet
// wraps. Returns nil for dex 0 or out-of-range.
+ (nullable TPCombatant *)combatantForTrainerDex:(int16_t)dex
                                             level:(uint8_t)level
                                                iv:(uint8_t)iv;

@end

// --- move / type metadata --------------------------------------------------
// Read-only lookups into moves.h's MOVE_TBL and types.h's TYPE_NAME/TYPE_COL,
// for the battle screen's move menu and type badges. Nothing here mutates
// anything -- both tables are `static const` upstream.
@interface TPMoveInfo : NSObject
+ (NSString *)nameForMove:(uint8_t)move;
+ (uint8_t)typeForMove:(uint8_t)move;
+ (uint8_t)powerForMove:(uint8_t)move;
+ (uint8_t)accuracyForMove:(uint8_t)move;
+ (uint8_t)ailmentForMove:(uint8_t)move;
+ (NSString *)nameForType:(uint8_t)type;
+ (uint16_t)colorForType:(uint8_t)type;
@end

// What one action did -- a direct mirror of `TurnLog`, so the UI can narrate
// a turn without recomputing anything.
@interface TPBattleTurnResult : NSObject
@property (nonatomic, readonly) uint8_t move;
@property (nonatomic, readonly) uint16_t damage;
@property (nonatomic, readonly) uint16_t effPct;    ///< type effectiveness, percent
@property (nonatomic, readonly) uint8_t hits;       ///< >1 for a multi-hit move
@property (nonatomic, readonly) uint8_t inflicted;  ///< AIL_* just inflicted, AIL_NONE if none
@property (nonatomic, readonly) int8_t stageDelta;
@property (nonatomic, readonly) uint8_t stageMask;  ///< ST_* bits
@property (nonatomic, readonly) BOOL missed;
@property (nonatomic, readonly) BOOL crit;
@property (nonatomic, readonly) BOOL immune;
@property (nonatomic, readonly) BOOL skipped;       ///< asleep/frozen/paralysed/recharging
@property (nonatomic, readonly) BOOL hurtSelf;      ///< confusion
@property (nonatomic, readonly) BOOL charged;       ///< spent the turn winding up
@property (nonatomic, readonly) BOOL healed;
@property (nonatomic, readonly) BOOL targetFainted;
@end

@interface TPBattle : NSObject

// Effective value of a base stat at a given stage, -6..+6. Mirrors
// `stagedStat()` exactly (the series' fraction table: +6 = 4x, -6 = 1/4).
+ (uint16_t)stagedStat:(uint16_t)base stage:(int8_t)stage;

// Raw damage a move would do, for a pinned crit/roll -- mostly useful for
// tests and for the AI-preview maths the UI might want later. `roll` is
// 217..255, the series' damage spread.
+ (uint16_t)damageFromAttacker:(TPCombatant *)attacker
                       defender:(TPCombatant *)defender
                           move:(uint8_t)move
                           crit:(BOOL)crit
                           roll:(uint8_t)roll;

// True if `a` using `moveA` acts before `b` using `moveB` this turn.
+ (BOOL)combatant:(TPCombatant *)a movesFirstWithMove:(uint8_t)moveA
          against:(TPCombatant *)b move:(uint8_t)moveB;

// Resolves one attacker's action against a defender: applies damage, ailments,
// stat stages and recoil to the two combatants in place, and returns what
// happened. Mirrors `battleAct()`.
+ (TPBattleTurnResult *)actWithAttacker:(TPCombatant *)attacker
                                defender:(TPCombatant *)defender
                                    move:(uint8_t)move;

// Burn/poison chip damage applied to one combatant after both have acted.
// Mirrors `battleEndTurn()`.
+ (TPBattleTurnResult *)endTurnForCombatant:(TPCombatant *)combatant;

// Picks `self`'s move against `foe`. `smart` is what separates hard mode's AI
// from easy's uniform random pick. Returns 0 if `self` knows no legal move.
+ (uint8_t)aiChooseMoveForCombatant:(TPCombatant *)selfCombatant
                                 foe:(TPCombatant *)foe
                               smart:(BOOL)smart;

@end

NS_ASSUME_NONNULL_END
