#import "TPTrainers.h"
#include "trainers.h"
#include "badges.h"

#pragma mark - TPTrainerMon

@interface TPTrainerMon ()
- (instancetype)initWithMon:(const TrainerMon &)m;
@end

@implementation TPTrainerMon {
  TrainerMon _m;
}
- (instancetype)initWithMon:(const TrainerMon &)m {
  if ((self = [super init])) _m = m;
  return self;
}
- (uint16_t)dex   { return _m.dex; }
- (uint8_t)level  { return _m.level; }
@end

#pragma mark - TPTrainer

@interface TPTrainer ()
- (instancetype)initWithTrainer:(const Trainer &)t;
@end

@implementation TPTrainer
- (instancetype)initWithTrainer:(const Trainer &)t {
  if ((self = [super init])) {
    _name = [NSString stringWithUTF8String:t.name];
    _place = [NSString stringWithUTF8String:t.place];
    _type = t.type;
    NSMutableArray<TPTrainerMon *> *team = [NSMutableArray arrayWithCapacity:t.count];
    for (uint8_t i = 0; i < t.count && i < TRAINER_TEAM_MAX; i++)
      [team addObject:[[TPTrainerMon alloc] initWithMon:t.team[i]]];
    _team = team;
  }
  return self;
}
@end

#pragma mark - TPTrainers

@implementation TPTrainers

+ (NSUInteger)regionCount           { return GYM_REGIONS; }
+ (NSUInteger)trainerCountPerRegion { return TRAINER_COUNT; }
+ (NSUInteger)gymCount              { return TRAINER_GYMS; }
+ (NSUInteger)elite4Count           { return TRAINER_ELITE4; }
+ (uint8_t)hardIV                   { return HARD_IV; }
+ (uint8_t)easyIV                   { return EASY_IV; }

+ (NSString *)regionNameAtIndex:(NSUInteger)region {
  if (region >= GYM_REGIONS) return @"";
  return [NSString stringWithUTF8String:TRAINER_SETS[region].region];
}

+ (nullable TPTrainer *)trainerAtIndex:(NSUInteger)index inRegion:(NSUInteger)region {
  if (region >= GYM_REGIONS || index >= TRAINER_COUNT) return nil;
  return [[TPTrainer alloc] initWithTrainer:TRAINER_SETS[region].list[index]];
}

// --- badges ----------------------------------------------------------------
+ (NSUInteger)badgeRegionCount { return BADGE_REGIONS; }
+ (NSUInteger)badgePixelSize   { return BADGE_PX; }

+ (nullable NSData *)badgeIndexBitmapForRegion:(NSUInteger)region badge:(NSUInteger)badge {
  if (region >= BADGE_REGIONS || badge >= 8) return nil;
  const BadgeArt &art = BADGES_ART[region][badge];
  return [NSData dataWithBytes:art.idx length:(size_t)BADGE_PX * BADGE_PX];
}

+ (nullable NSArray<NSNumber *> *)badgePaletteForRegion:(NSUInteger)region badge:(NSUInteger)badge {
  if (region >= BADGE_REGIONS || badge >= 8) return nil;
  const BadgeArt &art = BADGES_ART[region][badge];
  NSMutableArray<NSNumber *> *pal = [NSMutableArray arrayWithCapacity:15];
  for (int i = 0; i < 15; i++) [pal addObject:@(art.pal[i])];
  return pal;
}

@end
