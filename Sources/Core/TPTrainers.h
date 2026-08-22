#pragma once
#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

// Read-only Objective-C facade over trainers.h (the gym/Elite 4/Champion
// rosters, TRAINER_SETS[GYM_REGIONS]) and badges.h (BADGES_ART, the gym
// badge pixel art). Nothing here is ever written to -- both are `static
// const` tables upstream, so there is no `begin()`/save() half of this class.

// One team member: a Pokedex number plus the level it is fought at.
@interface TPTrainerMon : NSObject
@property (nonatomic, readonly) uint16_t dex;
@property (nonatomic, readonly) uint8_t level;
@end

// One gym leader / Elite 4 member / Champion.
@interface TPTrainer : NSObject
@property (nonatomic, readonly, copy) NSString *name;
@property (nonatomic, readonly, copy) NSString *place;   ///< gym town, or the Elite 4 room
@property (nonatomic, readonly) uint8_t type;             ///< PkType (types.h) they specialise in
@property (nonatomic, readonly, copy) NSArray<TPTrainerMon *> *team;
@end

@interface TPTrainers : NSObject

// --- rosters -------------------------------------------------------------
/// GYM_REGIONS -- how many regional ladders exist (Kanto/Johto/Hoenn/Sinnoh).
@property (class, nonatomic, readonly) NSUInteger regionCount;
/// TRAINER_COUNT -- every ladder is this long: 8 gyms + 4 Elite 4 + 1 Champion.
@property (class, nonatomic, readonly) NSUInteger trainerCountPerRegion;
/// TRAINER_GYMS -- index 0..<gymCount are the gym leaders.
@property (class, nonatomic, readonly) NSUInteger gymCount;
/// TRAINER_ELITE4 -- how many of the trailing slots are the Elite 4 (the one
/// after that is the Champion).
@property (class, nonatomic, readonly) NSUInteger elite4Count;
/// HARD_IV / EASY_IV -- what a trainer's team rolls for individual values on
/// each difficulty, matching `dex.h`'s IV range.
@property (class, nonatomic, readonly) uint8_t hardIV;
@property (class, nonatomic, readonly) uint8_t easyIV;

+ (NSString *)regionNameAtIndex:(NSUInteger)region;         ///< e.g. "KANTO"
/// nil if either index is out of range.
+ (nullable TPTrainer *)trainerAtIndex:(NSUInteger)index inRegion:(NSUInteger)region;

// --- badges ----------------------------------------------------------------
/// BADGE_REGIONS -- regions with badge art (today, same count as gym regions).
@property (class, nonatomic, readonly) NSUInteger badgeRegionCount;
/// BADGE_PX -- badges are square; this is both width and height.
@property (class, nonatomic, readonly) NSUInteger badgePixelSize;

/// The badge's index bitmap: badgePixelSize*badgePixelSize bytes, one per
/// pixel, each an index into the palette below or 255 for "transparent".
/// nil if either index is out of range.
+ (nullable NSData *)badgeIndexBitmapForRegion:(NSUInteger)region badge:(NSUInteger)badge;
/// The badge's 15-colour palette, each entry an RGB565 value (matching
/// TYPE_COL and every other on-panel colour upstream). nil if either index is
/// out of range.
+ (nullable NSArray<NSNumber *> *)badgePaletteForRegion:(NSUInteger)region badge:(NSUInteger)badge;

@end

NS_ASSUME_NONNULL_END
