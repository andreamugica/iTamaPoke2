#pragma once
#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

// Objective-C facade over the upstream C++ `Party` (party.h/party.cpp): the
// six-slot fighting party plus the 18-slot box, and the banked-stat formulas
// that mirror the live pet's.
//
// Deliberately thin, like TPPet and TPBattle -- it forwards to the real
// `Party` methods and the global `party` instance rather than reimplementing
// anything.

// A retired pet, as a value object Swift can read without touching the C++
// `PartyMon` struct directly. `dex == 0` means an empty slot, matching
// `PartyMon::empty()`.
@interface TPPartyMon : NSObject
@property (nonatomic, readonly) int16_t dex;
@property (nonatomic, readonly) uint16_t level;
@property (nonatomic, readonly) uint16_t medals;
@property (nonatomic, readonly) uint8_t ivAtk;
@property (nonatomic, readonly) uint8_t ivDef;
@property (nonatomic, readonly) uint8_t ivSpe;
@property (nonatomic, readonly) uint8_t ivHp;
@property (nonatomic, readonly) uint8_t trAtk;
@property (nonatomic, readonly) uint8_t trDef;
@property (nonatomic, readonly) uint8_t trSpe;
@property (nonatomic, readonly) BOOL shiny;
@property (nonatomic, readonly, copy) NSString *nickname;
// Move ids (MoveId / index into MOVE_TBL), 0 = empty slot. Always MOVE_SLOTS (4)
// entries, newest-learned order, same as upstream.
@property (nonatomic, readonly, copy) NSArray<NSNumber *> *moves;
@property (nonatomic, readonly) BOOL empty;
@end

@interface TPParty : NSObject

// A class property, not a `+shared` class method -- see TPPet.h for why: the
// latter imports into Swift as `TPParty.shared()`, silently binding a
// function value at every call site.
@property (class, nonatomic, readonly) TPParty *shared;

/// Loads the party and box from the store (NVS-equivalent). Call once.
- (void)begin;

// --- party ---------------------------------------------------------------
@property (nonatomic, readonly) NSUInteger count;
@property (nonatomic, readonly) BOOL isFull;
/// -1 if the party is full.
@property (nonatomic, readonly) NSInteger firstFreeSlot;
/// All PARTY_SLOTS (6) slots, in order; empty ones have `dex == 0`.
@property (nonatomic, readonly, copy) NSArray<TPPartyMon *> *partySlots;

/// Into the first free slot. Returns NO if the party is already full.
- (BOOL)addMon:(TPPartyMon *)mon;
- (void)replaceAtSlot:(NSUInteger)slot withMon:(TPPartyMon *)mon;
- (void)releaseAtSlot:(NSUInteger)slot;

// --- box -------------------------------------------------------------------
@property (nonatomic, readonly) NSUInteger boxCount;
/// -1 if the box is already full.
@property (nonatomic, readonly) NSInteger boxFirstFreeSlot;
/// All BOX_SLOTS (18) slots, in order; empty ones have `dex == 0`.
@property (nonatomic, readonly, copy) NSArray<TPPartyMon *> *boxSlots;

/// Into the first free box slot. Returns NO if the box is already full.
- (BOOL)boxAddMon:(TPPartyMon *)mon;
- (void)boxReleaseAtSlot:(NSUInteger)slot;

/// Swaps a party slot with a box slot -- either may be empty, so this is
/// deposit and withdraw as well as exchange. Mirrors `swapPartyBox()`.
- (void)swapPartySlot:(NSUInteger)partySlot withBoxSlot:(NSUInteger)boxSlot;

// --- combat stats ----------------------------------------------------------
// Same formula the live pet's stat accessors use. `inBox` selects the box
// array instead of the party array; an out-of-range or empty slot returns 0.
- (uint16_t)atkOfSlot:(NSUInteger)slot box:(BOOL)inBox;
- (uint16_t)defOfSlot:(NSUInteger)slot box:(BOOL)inBox;
- (uint16_t)speOfSlot:(NSUInteger)slot box:(BOOL)inBox;
- (uint16_t)vitOfSlot:(NSUInteger)slot box:(BOOL)inBox;
- (uint16_t)spaOfSlot:(NSUInteger)slot box:(BOOL)inBox;
- (uint16_t)spdOfSlot:(NSUInteger)slot box:(BOOL)inBox;

@end

NS_ASSUME_NONNULL_END
