#import "TPBattle.h"
#include "battle.h"
#include "party.h"
#include "moves.h"
#include "dex.h"
#include "pet.h"
#include "types.h"

// party.h declares `extern Party party;` -- the same global instance
// TPParty.mm wraps -- so combatantFromPartySlot:/combatantFromBoxSlot: read
// exactly what the party screen shows, using the real combatantFromParty().

#pragma mark - TPCombatant

@interface TPCombatant () {
  @public
  Combatant _c;
}
@end

@implementation TPCombatant

- (int16_t)dex      { return _c.dex; }
- (uint8_t)level    { return _c.level; }
- (uint16_t)maxHp   { return _c.maxHp; }
- (uint16_t)hp      { return _c.hp; }
- (BOOL)fainted     { return _c.fainted(); }
- (BOOL)shiny       { return _c.shiny; }
- (NSString *)name  { return [NSString stringWithUTF8String:_c.name]; }

- (uint16_t)baseAtk { return _c.base[SI_ATK]; }
- (uint16_t)baseDef { return _c.base[SI_DEF]; }
- (uint16_t)baseSpa { return _c.base[SI_SPA]; }
- (uint16_t)baseSpd { return _c.base[SI_SPD]; }
- (uint16_t)baseSpe { return _c.base[SI_SPE]; }

- (int8_t)stageAtk { return _c.stage[SI_ATK]; }
- (int8_t)stageDef { return _c.stage[SI_DEF]; }
- (int8_t)stageSpa { return _c.stage[SI_SPA]; }
- (int8_t)stageSpd { return _c.stage[SI_SPD]; }
- (int8_t)stageSpe { return _c.stage[SI_SPE]; }

- (NSArray<NSNumber *> *)moves {
  NSMutableArray<NSNumber *> *out = [NSMutableArray arrayWithCapacity:MOVE_SLOTS];
  for (int i = 0; i < MOVE_SLOTS; i++) [out addObject:@(_c.moves[i])];
  return out;
}

- (uint8_t)ailment      { return _c.ailment; }
- (uint8_t)ailTurns     { return _c.ailTurns; }
- (uint8_t)confuseTurns { return _c.confuseTurns; }
- (BOOL)recharge        { return _c.recharge; }
- (uint8_t)charging     { return _c.charging; }

+ (nullable TPCombatant *)combatantFromPartySlot:(NSUInteger)slot {
  if (slot >= PARTY_SLOTS) return nil;
  const PartyMon &m = party.slots[slot];
  if (m.empty()) return nil;
  TPCombatant *tc = [TPCombatant new];
  combatantFromParty(tc->_c, m);
  return tc;
}

+ (nullable TPCombatant *)combatantFromBoxSlot:(NSUInteger)slot {
  if (slot >= BOX_SLOTS) return nil;
  const PartyMon &m = party.box[slot];
  if (m.empty()) return nil;
  TPCombatant *tc = [TPCombatant new];
  combatantFromParty(tc->_c, m);
  return tc;
}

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
                              name:(NSString *)name {
  TPCombatant *tc = [TPCombatant new];
  Combatant &c = tc->_c;
  c = Combatant();
  c.dex = dex;
  c.level = level;
  c.maxHp = hp ? hp : 1;
  c.hp = c.maxHp;
  c.base[SI_ATK] = atk; c.base[SI_DEF] = def;
  c.base[SI_SPA] = spa; c.base[SI_SPD] = spd; c.base[SI_SPE] = spe;
  for (int i = 0; i < MOVE_SLOTS; i++)
    c.moves[i] = (i < (int)moves.count) ? (uint8_t)moves[i].unsignedCharValue : 0;
  c.shiny = shiny;
  snprintf(c.name, sizeof(c.name), "%s", name.UTF8String ?: "");
  return tc;
}

+ (nullable TPCombatant *)combatantForTrainerDex:(int16_t)dex
                                             level:(uint8_t)level
                                                iv:(uint8_t)iv {
  if (dex <= 0 || dex > DEX_COUNT) return nil;
  // Mirrors gym_test.cpp's `foeOf` exactly -- a throwaway headless Pet, never
  // touching the store, just used to compute stats/moves at this level.
  Pet f;
  f.dbgHatchAs(dex, false);
  f.ivAtk = f.ivDef = f.ivSpe = f.ivHp = iv;
  f.ageMinutes = (uint32_t)(level ? level - 1 : 0) * MINUTES_PER_LEVEL;
  f.relearnFromLevel();
  TPCombatant *tc = [TPCombatant new];
  combatantFromPet(tc->_c, f);
  return tc;
}

@end

#pragma mark - TPMoveInfo

@implementation TPMoveInfo

+ (NSString *)nameForMove:(uint8_t)move {
  if (move == 0 || move >= MOVE_COUNT) return @"-";
  return [NSString stringWithUTF8String:MOVE_TBL[move].name];
}
+ (uint8_t)typeForMove:(uint8_t)move {
  return (move > 0 && move < MOVE_COUNT) ? MOVE_TBL[move].type : 0;
}
+ (uint8_t)powerForMove:(uint8_t)move {
  return (move > 0 && move < MOVE_COUNT) ? MOVE_TBL[move].power : 0;
}
+ (uint8_t)accuracyForMove:(uint8_t)move {
  return (move > 0 && move < MOVE_COUNT) ? MOVE_TBL[move].acc : 0;
}
+ (uint8_t)ailmentForMove:(uint8_t)move {
  return (move > 0 && move < MOVE_COUNT) ? MOVE_TBL[move].ailment : 0;
}
+ (NSString *)nameForType:(uint8_t)type {
  return [NSString stringWithUTF8String:typeName(type)];
}
+ (uint16_t)colorForType:(uint8_t)type {
  return typeColor(type);
}

@end

#pragma mark - TPBattleTurnResult

@interface TPBattleTurnResult ()
- (instancetype)initWithLog:(const TurnLog &)log;
@end

@implementation TPBattleTurnResult {
  TurnLog _log;
}

- (instancetype)initWithLog:(const TurnLog &)log {
  if ((self = [super init])) _log = log;
  return self;
}

- (uint8_t)move           { return _log.move; }
- (uint16_t)damage        { return _log.damage; }
- (uint16_t)effPct        { return _log.effPct; }
- (uint8_t)hits           { return _log.hits; }
- (uint8_t)inflicted      { return _log.inflicted; }
- (int8_t)stageDelta      { return _log.stageDelta; }
- (uint8_t)stageMask      { return _log.stageMask; }
- (BOOL)missed            { return _log.missed; }
- (BOOL)crit              { return _log.crit; }
- (BOOL)immune            { return _log.immune; }
- (BOOL)skipped           { return _log.skipped; }
- (BOOL)hurtSelf          { return _log.hurtSelf; }
- (BOOL)charged           { return _log.charged; }
- (BOOL)healed            { return _log.healed; }
- (BOOL)targetFainted     { return _log.targetFainted; }

@end

#pragma mark - TPBattle

@implementation TPBattle

+ (uint16_t)stagedStat:(uint16_t)base stage:(int8_t)stage {
  return stagedStat(base, stage);
}

+ (uint16_t)damageFromAttacker:(TPCombatant *)attacker
                       defender:(TPCombatant *)defender
                           move:(uint8_t)move
                           crit:(BOOL)crit
                           roll:(uint8_t)roll {
  return battleDamage(attacker->_c, defender->_c, move, crit, roll);
}

+ (BOOL)combatant:(TPCombatant *)a movesFirstWithMove:(uint8_t)moveA
          against:(TPCombatant *)b move:(uint8_t)moveB {
  return battleMovesFirst(a->_c, moveA, b->_c, moveB);
}

+ (TPBattleTurnResult *)actWithAttacker:(TPCombatant *)attacker
                                defender:(TPCombatant *)defender
                                    move:(uint8_t)move {
  TurnLog log;
  battleAct(attacker->_c, defender->_c, move, log);
  return [[TPBattleTurnResult alloc] initWithLog:log];
}

+ (TPBattleTurnResult *)endTurnForCombatant:(TPCombatant *)combatant {
  TurnLog log;
  battleEndTurn(combatant->_c, log);
  return [[TPBattleTurnResult alloc] initWithLog:log];
}

+ (uint8_t)aiChooseMoveForCombatant:(TPCombatant *)selfCombatant
                                 foe:(TPCombatant *)foe
                               smart:(BOOL)smart {
  return aiChooseMove(selfCombatant->_c, foe->_c, smart);
}

@end
