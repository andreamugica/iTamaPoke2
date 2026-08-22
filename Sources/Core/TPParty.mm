#import "TPParty.h"
#include "party.h"

#pragma mark - TPPartyMon

@interface TPPartyMon ()
- (instancetype)initWithMon:(const PartyMon &)m;
@end

@implementation TPPartyMon {
  PartyMon _m;
}

- (instancetype)initWithMon:(const PartyMon &)m {
  if ((self = [super init])) _m = m;
  return self;
}

- (int16_t)dex        { return _m.dex; }
- (uint16_t)level     { return _m.level; }
- (uint16_t)medals    { return _m.medals; }
- (uint8_t)ivAtk      { return _m.ivAtk; }
- (uint8_t)ivDef      { return _m.ivDef; }
- (uint8_t)ivSpe      { return _m.ivSpe; }
- (uint8_t)ivHp       { return _m.ivHp; }
- (uint8_t)trAtk      { return _m.trAtk; }
- (uint8_t)trDef      { return _m.trDef; }
- (uint8_t)trSpe      { return _m.trSpe; }
- (BOOL)shiny         { return _m.shiny != 0; }
- (BOOL)empty         { return _m.empty(); }
- (NSString *)nickname { return [NSString stringWithUTF8String:_m.nick]; }

- (NSArray<NSNumber *> *)moves {
  NSMutableArray<NSNumber *> *out = [NSMutableArray arrayWithCapacity:MOVE_SLOTS];
  for (int i = 0; i < MOVE_SLOTS; i++) [out addObject:@(_m.moves[i])];
  return out;
}

@end

// Builds the C++ struct a TPPartyMon carries, from what Swift hands in.
static PartyMon TPMonFrom(TPPartyMon *mon) {
  PartyMon m;
  m.dex = mon.dex;
  m.level = mon.level;
  m.medals = mon.medals;
  m.ivAtk = mon.ivAtk; m.ivDef = mon.ivDef; m.ivSpe = mon.ivSpe; m.ivHp = mon.ivHp;
  m.trAtk = mon.trAtk; m.trDef = mon.trDef; m.trSpe = mon.trSpe;
  m.shiny = mon.shiny ? 1 : 0;
  snprintf(m.nick, sizeof(m.nick), "%s", mon.nickname.UTF8String ?: "");
  NSArray<NSNumber *> *moves = mon.moves;
  for (int i = 0; i < MOVE_SLOTS; i++)
    m.moves[i] = (i < (int)moves.count) ? (uint8_t)moves[i].unsignedCharValue : 0;
  return m;
}

#pragma mark - TPParty

@implementation TPParty

+ (instancetype)shared {
  static TPParty *shared;
  static dispatch_once_t once;
  dispatch_once(&once, ^{ shared = [[TPParty alloc] init]; });
  return shared;
}

- (void)begin { party.begin(); }

// --- party -----------------------------------------------------------------
- (NSUInteger)count       { return party.count(); }
- (BOOL)isFull            { return party.isFull(); }
- (NSInteger)firstFreeSlot { return party.firstFree(); }

- (NSArray<TPPartyMon *> *)partySlots {
  NSMutableArray<TPPartyMon *> *out = [NSMutableArray arrayWithCapacity:PARTY_SLOTS];
  for (int i = 0; i < PARTY_SLOTS; i++)
    [out addObject:[[TPPartyMon alloc] initWithMon:party.slots[i]]];
  return out;
}

- (BOOL)addMon:(TPPartyMon *)mon { return party.add(TPMonFrom(mon)); }

- (void)replaceAtSlot:(NSUInteger)slot withMon:(TPPartyMon *)mon {
  if (slot >= PARTY_SLOTS) return;
  party.replaceAt((uint8_t)slot, TPMonFrom(mon));
}

- (void)releaseAtSlot:(NSUInteger)slot {
  if (slot >= PARTY_SLOTS) return;
  party.releaseAt((uint8_t)slot);
}

// --- box ---------------------------------------------------------------
- (NSUInteger)boxCount        { return party.boxCount(); }
- (NSInteger)boxFirstFreeSlot { return party.boxFirstFree(); }

- (NSArray<TPPartyMon *> *)boxSlots {
  NSMutableArray<TPPartyMon *> *out = [NSMutableArray arrayWithCapacity:BOX_SLOTS];
  for (int i = 0; i < BOX_SLOTS; i++)
    [out addObject:[[TPPartyMon alloc] initWithMon:party.box[i]]];
  return out;
}

- (BOOL)boxAddMon:(TPPartyMon *)mon { return party.boxAdd(TPMonFrom(mon)); }

- (void)boxReleaseAtSlot:(NSUInteger)slot {
  if (slot >= BOX_SLOTS) return;
  party.boxReleaseAt((uint8_t)slot);
}

- (void)swapPartySlot:(NSUInteger)partySlot withBoxSlot:(NSUInteger)boxSlot {
  if (partySlot >= PARTY_SLOTS || boxSlot >= BOX_SLOTS) return;
  party.swapPartyBox((uint8_t)partySlot, (uint8_t)boxSlot);
}

// --- combat stats ------------------------------------------------------
- (uint16_t)atkOfSlot:(NSUInteger)slot box:(BOOL)inBox {
  if (inBox) return slot < BOX_SLOTS ? party.atkOf(party.box[slot]) : 0;
  return slot < PARTY_SLOTS ? party.atkOf(party.slots[slot]) : 0;
}
- (uint16_t)defOfSlot:(NSUInteger)slot box:(BOOL)inBox {
  if (inBox) return slot < BOX_SLOTS ? party.defOf(party.box[slot]) : 0;
  return slot < PARTY_SLOTS ? party.defOf(party.slots[slot]) : 0;
}
- (uint16_t)speOfSlot:(NSUInteger)slot box:(BOOL)inBox {
  if (inBox) return slot < BOX_SLOTS ? party.speOf(party.box[slot]) : 0;
  return slot < PARTY_SLOTS ? party.speOf(party.slots[slot]) : 0;
}
- (uint16_t)vitOfSlot:(NSUInteger)slot box:(BOOL)inBox {
  if (inBox) return slot < BOX_SLOTS ? party.vitOf(party.box[slot]) : 0;
  return slot < PARTY_SLOTS ? party.vitOf(party.slots[slot]) : 0;
}
- (uint16_t)spaOfSlot:(NSUInteger)slot box:(BOOL)inBox {
  if (inBox) return slot < BOX_SLOTS ? party.spaOf(party.box[slot]) : 0;
  return slot < PARTY_SLOTS ? party.spaOf(party.slots[slot]) : 0;
}
- (uint16_t)spdOfSlot:(NSUInteger)slot box:(BOOL)inBox {
  if (inBox) return slot < BOX_SLOTS ? party.spdOf(party.box[slot]) : 0;
  return slot < PARTY_SLOTS ? party.spdOf(party.slots[slot]) : 0;
}

@end
