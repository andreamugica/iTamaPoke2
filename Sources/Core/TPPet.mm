//
// Objective-C++ bridge over DylanPDao/TamaPoke's `Pet` (upstream/pet.h).
//
// Public surface of TPPet.h is kept IDENTICAL to the sibling iTamaPoke
// project's TPPet.h so Sources/Shared/*.swift compiles unmodified against a
// very different underlying engine (493 species, IVs, moves, battle/party/
// gyms, vs. the original's flat 151). Most members map straight onto this
// fork's real Pet fields/methods -- see the per-section comments below.
//
// One whole section does NOT: TPPet.h's "personality / daily / box" surface
// was itself a port from a THIRD fork (ShadowEnemyx/TamaPoke "Expanded") that
// this project's Pet class never had. DylanPDao/TamaPoke has no personality
// system and no daily-goal system at all, and its "box" is retired/banked
// party members (via Party, see TPParty.h) rather than wild-caught species --
// a different mechanic, not a rename. Rather than inventing data to fill
// those members (which the porting strategy explicitly forbids -- Swift only
// renders what the C++ actually computes) or hand-rewriting PetScreen.swift's
// ~1350 lines to delete a dozen call sites, these members return honest
// empty/zero values: no personality/daily/box UI is drawn with real content
// this session. See README "Status" -- box/party/battle UI is next-phase
// work against TPParty/TPBattle/TPTrainers, which DO have real backing.
//
// The presentation-string composition style (statusMessage, eggMessage,
// headerName, pokedexLine, decision prompts) follows the same approach the
// sibling project's TPPet.mm uses, translated against this fork's i18n.h.
//

#import "TPPet.h"
#include "pet.h"
#include "dex.h"
#include "types.h"
#include "i18n.h"

// The one live game state. Upstream keeps a file-scope `Pet pet;` in the
// .ino; mirroring that here (this fork has no such global -- pet.h leaves
// ownership to the sketch) keeps the port honest.
static Pet gPet;

// Upstream's REGIONS[0] (Kanto) starter trio -- see dex.h. This session keeps
// the original iTamaPoke's single-region starter screen; the region chooser
// this fork added is out of this session's scope (see README "Status").
static const int16_t kStarterDex[3] = { 1, 4, 7 };  // Bulbasaur / Charmander / Squirtle

extern "C" void TPSetSfxHook(void (*hook)(uint8_t));
static void (^gSfxBlock)(uint8_t) = nil;
static void TPSfxTrampoline(uint8_t id) { if (gSfxBlock) gSfxBlock(id); }

static uint32_t TPNowEpoch(void) {
  return (uint32_t)[[NSDate date] timeIntervalSince1970];
}

// Defined with the static tables below, but the card's presentation strings
// need it from inside the class body.
static const DexEntry *TPDexEntry(int16_t dex);

@implementation TPPet

+ (instancetype)shared {
  static TPPet *shared;
  static dispatch_once_t once;
  dispatch_once(&once, ^{ shared = [[TPPet alloc] init]; });
  return shared;
}

- (void)begin {
  loadLang();
  gPet.begin();
  // The firmware reads its RTC here. On iOS the system clock plays that role,
  // which is what makes offline progression work identically.
  gPet.syncClock(TPNowEpoch());
}

// `Pet::begin` re-reads the store when its "init" key is already set, which is
// exactly the reload path — no separate entry point needed on the C++ side.
- (void)reload {
  gPet.begin();
  gPet.syncClock(TPNowEpoch());
}

- (void)update      { gPet.update(millis()); }
- (void)syncClock   { gPet.syncClock(TPNowEpoch()); }
- (void)flushSave   { gPet.flushSave(); }

// --- needs -------------------------------------------------------------
- (uint8_t)fullness { return gPet.fullness; }
- (uint8_t)joy      { return gPet.joy; }
- (uint8_t)energy   { return gPet.energy; }
- (uint8_t)hygiene  { return gPet.hygiene; }
- (uint8_t)poops    { return gPet.poops; }
- (uint8_t)weight   { return gPet.weight; }

// --- identity ----------------------------------------------------------
- (int16_t)speciesId     { return gPet.speciesId; }
- (int16_t)prevSpeciesId { return gPet.prevSpeciesId; }
- (BOOL)shiny            { return gPet.shiny; }
- (BOOL)isEgg            { return gPet.isEgg(); }
- (uint8_t)level         { return gPet.level(); }
- (uint32_t)ageMinutes   { return gPet.ageMinutes; }
- (uint32_t)lastSeenEpoch { return gPet.lastSeenEpoch; }

- (NSString *)nick {
  return gPet.nick[0] ? [NSString stringWithUTF8String:gPet.nick] : @"";
}

// --- state -------------------------------------------------------------
- (BOOL)sleeping        { return gPet.sleeping; }
- (TPMood)mood          { return (TPMood)gPet.mood(); }
- (BOOL)eating          { return gPet.eating(); }
- (BOOL)showHeart       { return gPet.showHeart(); }
- (BOOL)evolvingNow     { return gPet.evolving(); }
- (float)evolveProgress { return gPet.evolveT(); }
- (TPCeremony)ceremony  { return (TPCeremony)gPet.ceremony; }
- (float)ceremonyProgress { return gPet.ceremonyT(); }
- (BOOL)savePending     { return gPet.savePending(); }

// --- egg / dex ---------------------------------------------------------
- (uint8_t)eggCracks        { return gPet.eggCracks(); }
- (uint8_t)eggRarity        { return gPet.eggRarity(); }
- (uint16_t)registeredCount { return gPet.registeredCount(); }
- (BOOL)awaitingStarter     { return gPet.awaitingStarter(); }

// --- retention ---------------------------------------------------------
- (uint16_t)streak { return gPet.streak; }
- (uint8_t)bond    { return gPet.bond; }
- (uint16_t)medals { return gPet.medals; }

// --- decision gates ----------------------------------------------------
- (BOOL)wantsEvolveButton   { return gPet.wantEvolveButton(); }
- (BOOL)wantsFarewellButton { return gPet.wantFarewellButton(); }
- (BOOL)canRunawayNow       { return gPet.canRunawayNow(); }

// --- actions -----------------------------------------------------------
- (void)feedBerry:(uint8_t)color { gPet.feedBerry(color); }
- (void)feedCandy   { gPet.feedCandy(); }
- (void)playWithPet { gPet.play(); }
- (void)toggleLight { gPet.toggleLight(); }
- (void)clean       { gPet.clean(); }
- (void)caress      { gPet.caress(); }
- (void)eggTap      { gPet.eggTap(); }
- (BOOL)lovesBerry:(uint8_t)color { return gPet.lovesBerry(color); }
- (void)playResult:(uint8_t)score { gPet.playResult(score); }
- (uint8_t)trainStrength:(uint16_t)hits { return gPet.trainStrength(hits); }

- (void)chooseStarter:(int16_t)dex { gPet.chooseStarter(dex); }
- (void)evolve          { gPet.evolve(); }
- (void)declineEvolve   { gPet.declineEvolve(); }
- (void)startFarewell   { gPet.startFarewell(); }
- (void)declineFarewell { gPet.declineFarewell(); }
- (void)startRunaway    { gPet.startRunaway(); }
- (void)releasePet      { gPet.release(); }
- (void)factoryReset    { gPet.factoryReset(); }

- (void)renamePet:(NSString *)name {
  gPet.rename(name.length ? name.UTF8String : "");
}

- (BOOL)isRegistered:(int16_t)dex      { return gPet.isRegistered(dex); }
- (BOOL)isShinyRegistered:(int16_t)dex { return gPet.isShinyRegistered(dex); }

// --- badges --------------------------------------------------------------
- (BOOL)hasBadgeInRegion:(NSUInteger)region trainer:(NSUInteger)trainer hard:(BOOL)hard {
  return gPet.hasBadge((uint8_t)region, (uint8_t)trainer, hard);
}
- (void)winBadgeInRegion:(NSUInteger)region trainer:(NSUInteger)trainer hard:(BOOL)hard {
  gPet.winBadge((uint8_t)region, (uint8_t)trainer, hard);
}
- (NSUInteger)badgeCountInRegion:(NSUInteger)region hard:(BOOL)hard {
  return gPet.badgeCountIn((uint8_t)region, hard);
}
- (NSUInteger)totalBadgeCountHard:(BOOL)hard {
  return gPet.badgeCount(hard);
}

// --- presentation strings ----------------------------------------------
// Ports of statusMsg()/eggMsg()-equivalent branches and the header/format
// call sites, against this fork's (larger, but same-shaped) i18n.h StrId set.

- (NSString *)statusMessage {
  StrId id;
  if (gPet.evolving())            id = S_EVOLVING;
  else if (gPet.sleeping)         return @"Zzz...";
  else if (gPet.eating())         id = S_EATING;
  else if (gPet.showHeart())      id = S_LIKES;
  else if (gPet.fullness < 25)    id = S_HUNGRY;
  else if (gPet.hygiene < 25)     id = S_NEEDS_BATH;
  else if (gPet.energy < 25)      id = S_EXHAUSTED;
  else if (gPet.joy < 25)         id = S_SAD;
  else if (gPet.weight > 60)      id = S_CHUBBY;
  else if (gPet.shiny && gPet.ageMinutes < 15) id = S_IS_SHINY;
  else                            id = S_HAPPY;
  return [NSString stringWithUTF8String:T(id)];
}

- (NSString *)eggMessage {
  StrId id = gPet.eggCracks() == 0 ? S_EGG_TOUCH
           : gPet.eggCracks() == 1 ? S_EGG_MOVES
                                   : S_EGG_ALMOST;
  return [NSString stringWithUTF8String:T(id)];
}

- (NSString *)headerName {
  if (gPet.isEgg()) return [NSString stringWithUTF8String:T(S_EGG_HDR)];
  const char *base = gPet.nick[0] ? gPet.nick : DEX_TBL[gPet.speciesId].name;
  char out[40];
  snprintf(out, sizeof(out), T(S_NAME_FMT), gPet.shiny ? "*" : "", base, gPet.level());
  return [NSString stringWithUTF8String:out];
}

// Unlike the original fork, this one's S_POKEDEX_FMT already takes TWO
// arguments ("POKEDEX %u/%u", not a species count baked into the string) --
// see i18n.cpp. Passing DEX_COUNT here is what keeps this line correct at
// 493 species without touching the translation table.
- (NSString *)pokedexLine {
  char out[32];
  snprintf(out, sizeof(out), T(S_POKEDEX_FMT), gPet.registeredCount(), (unsigned)DEX_COUNT);
  return [NSString stringWithUTF8String:out];
}

- (NSString *)eggRarityLabel {
  uint8_t r = gPet.eggRarity();
  if (r < R_RARO) return nil;
  return [NSString stringWithUTF8String:T(r == R_LEGENDARIO ? S_EGG_LEGEND : S_EGG_RARE)];
}

- (NSString *)ceremonyMessage {
  StrId id = gPet.ceremony == CER_FAREWELL ? S_FAREWELL
           : gPet.ceremony == CER_RUNAWAY  ? S_RUNAWAY
                                           : S_GOODBYE;
  return [NSString stringWithUTF8String:T(id)];
}

// --- decision prompts --------------------------------------------------
static NSString *TPNamedPrompt(StrId id) {
  const char *nm = gPet.nick[0] ? gPet.nick : DEX_TBL[gPet.speciesId].name;
  char out[64];
  snprintf(out, sizeof(out), T(id), nm);
  return [NSString stringWithUTF8String:out];
}

- (NSString *)evolveButtonText   { return [NSString stringWithUTF8String:T(S_EVO_TAP)]; }
- (NSString *)farewellButtonText { return TPNamedPrompt(S_FAREWELL_BTN); }
- (NSString *)runawayButtonText  { return TPNamedPrompt(S_RUNAWAY_BTN); }
- (NSString *)evolveQuestion     { return [NSString stringWithUTF8String:T(S_EVO_Q)]; }
- (NSString *)evolveKeepText     { return [NSString stringWithUTF8String:T(S_EVO_KEEP)]; }
- (NSString *)farewellQuestion   { return [NSString stringWithUTF8String:T(S_FAR_Q)]; }
- (NSString *)farewellGoText     { return [NSString stringWithUTF8String:T(S_FAR_GO)]; }
- (NSString *)farewellStayText   { return [NSString stringWithUTF8String:T(S_FAR_STAY)]; }
- (NSString *)galleryBackText    { return [NSString stringWithUTF8String:T(S_DETAIL_BACK)]; }

// --- stat card ---------------------------------------------------------
- (uint16_t)bestStreak       { return gPet.bestStreak; }
- (uint16_t)atkStat          { return gPet.atkStat(); }
- (uint16_t)defStat          { return gPet.defStat(); }
- (uint16_t)speStat          { return gPet.speStat(); }
- (uint16_t)vitStat          { return gPet.vitStat(); }
- (uint16_t)spaStat          { return gPet.spaStat(); }
- (uint16_t)spdStat          { return gPet.spdStat(); }
- (NSArray<NSNumber *> *)moves {
  NSMutableArray<NSNumber *> *out = [NSMutableArray arrayWithCapacity:MOVE_SLOTS];
  for (int i = 0; i < MOVE_SLOTS; i++) [out addObject:@(gPet.moves[i])];
  return out;
}
- (uint8_t)careMistakes      { return gPet.careMistakes; }
- (uint8_t)minutesIntoLevel  { return gPet.ageMinutes % MINUTES_PER_LEVEL; }
- (uint16_t)minutesPerLevel  { return MINUTES_PER_LEVEL; }
- (BOOL)showMedal            { return gPet.showMedal(); }
- (BOOL)showMilestone        { return gPet.showMilestone(); }
- (NSInteger)medalCount      { return MED_COUNT; }

- (BOOL)hasMedalAtIndex:(NSInteger)i {
  if (i < 0 || i >= MED_COUNT) return NO;
  return gPet.hasMedal(1 << i);
}

- (NSString *)medalDescriptionAtIndex:(NSInteger)i {
  if (i < 0 || i >= MED_COUNT) return @"";
  return [NSString stringWithUTF8String:medalDesc((int)i)];
}

- (NSString *)newMedalName {
  if (!gPet.showMedal()) return nil;
  for (int i = 0; i < MED_COUNT; i++)
    if (gPet.newMedal & (1 << i)) return [NSString stringWithUTF8String:medalName(i)];
  return nil;
}

- (NSString *)speciesName {
  return [NSString stringWithUTF8String:TPDexEntry(gPet.speciesId)->name];
}

- (NSString *)streakLine {
  char out[40];
  snprintf(out, sizeof(out), T(S_STREAK_FMT), gPet.streak, gPet.bestStreak);
  return [NSString stringWithUTF8String:out];
}

- (NSString *)infoLine {
  const char *berry = !gPet.berryKnown      ? T(S_BERRY_UNK)
                    : gPet.lovesBerry(0)    ? T(S_BERRY_RED)
                    : gPet.lovesBerry(1)    ? T(S_BERRY_BLUE)
                                            : T(S_BERRY_GREEN);
  char out[64];
  snprintf(out, sizeof(out), T(S_INFO_FMT), berry, (unsigned long)(gPet.ageMinutes / 1440));
  return [NSString stringWithUTF8String:out];
}

- (NSString *)renameHint     { return [NSString stringWithUTF8String:T(S_RENAME_HINT)]; }
- (NSString *)backHint       { return [NSString stringWithUTF8String:T(S_BACK)]; }
- (NSString *)bondLabel      { return [NSString stringWithUTF8String:T(S_VIN)]; }
- (NSString *)battleTitle    { return [NSString stringWithUTF8String:T(S_BATTLE)]; }
- (NSString *)progressTitle  { return [NSString stringWithUTF8String:T(S_PROGRESS)]; }
- (NSString *)trainButtonText{ return [NSString stringWithUTF8String:T(S_TRAIN_STR)]; }
- (NSString *)medalBannerTitle { return [NSString stringWithUTF8String:T(S_MEDAL_BANNER)]; }
- (NSString *)milestoneTitle { return [NSString stringWithUTF8String:T(S_GREAT)]; }

- (NSString *)milestoneLine {
  char out[32];
  snprintf(out, sizeof(out), T(S_STREAK_DAYS_FMT), gPet.streak);
  return [NSString stringWithUTF8String:out];
}

- (NSString *)statLabel:(NSInteger)index {
  StrId ids[4] = { S_STAT_ATK, S_STAT_DEF, S_STAT_SPE, S_STAT_WGT };
  if (index < 0 || index > 3) return @"";
  return [NSString stringWithUTF8String:T(ids[index])];
}

- (NSString *)medalsLine {
  int got = 0;
  for (int i = 0; i < MED_COUNT; i++)
    if (gPet.hasMedal(1 << i)) got++;
  char out[32];
  snprintf(out, sizeof(out), T(S_MEDALS_FMT), got, MED_COUNT);
  return [NSString stringWithUTF8String:out];
}

- (NSString *)levelLine {
  char out[16];
  snprintf(out, sizeof(out), T(S_LVL_FMT), gPet.level());
  return [NSString stringWithUTF8String:out];
}

- (NSString *)nextLevelLine {
  uint8_t into = gPet.ageMinutes % MINUTES_PER_LEVEL;
  char out[40];
  snprintf(out, sizeof(out), T(S_NEXT_LVL_FMT), MINUTES_PER_LEVEL - into, gPet.level() + 1);
  return [NSString stringWithUTF8String:out];
}

- (NSString *)evolutionLabel { return [NSString stringWithUTF8String:T(S_EVO_LABEL)]; }

- (NSString *)evolutionStatus {
  const DexEntry *d = TPDexEntry(gPet.speciesId);
  if (d->evolvesTo == 0) return [NSString stringWithUTF8String:T(S_FINAL_FORM)];
  int needed = d->evolveLevel + gPet.careMistakes;
  if (gPet.level() >= needed) {
    return [NSString stringWithUTF8String:T(gPet.lowestStat() >= 40 ? S_EVO_READY : S_EVO_BLOCKED)];
  }
  char out[40];
  snprintf(out, sizeof(out), T(S_EVO_IN_FMT), needed - gPet.level());
  return [NSString stringWithUTF8String:out];
}

- (uint8_t)evolutionStatusKind {
  const DexEntry *d = TPDexEntry(gPet.speciesId);
  if (d->evolvesTo == 0) return 0;
  int needed = d->evolveLevel + gPet.careMistakes;
  if (gPet.level() < needed) return 0;
  return gPet.lowestStat() >= 40 ? 1 : 2;
}

- (NSString *)mistakesLine {
  char out[32];
  snprintf(out, sizeof(out), T(S_MISTAKES_FMT), gPet.careMistakes);
  return [NSString stringWithUTF8String:out];
}

// --- personality / daily / box: NO BACKING IN THIS FORK -----------------
// See the file-header comment. Honest empty/zero values, not invented data;
// nothing in Sources/Shared draws these as if they were real without also
// checking the corresponding count/gate, which all read as "nothing here" --
// e.g. dailyGoalCount == 0 means the daily page's loop simply draws nothing,
// medalCount above is unaffected (medals ARE real, see the stat-card section).

- (NSInteger)personalityKind { return 0; }
- (NSString *)personalityTitle { return @""; }
- (NSString *)personalityName { return @""; }
- (NSString *)personalityHint { return @""; }
- (NSString *)personalityAgeLine {
  char out[24];
  snprintf(out, sizeof(out), "%lu", (unsigned long)(gPet.ageMinutes / 1440));
  return [NSString stringWithUTF8String:out];
}
- (NSString *)recordsTitle      { return @""; }
- (NSString *)ballRecordLabel   { return @""; }
- (NSString *)catchRecordLabel  { return @""; }
- (NSString *)memoRecordLabel   { return @""; }
- (NSString *)cleanRecordLabel  { return @""; }
- (NSString *)typeRecordLabel   { return @""; }
- (uint16_t)catchHigh    { return 0; }
- (uint16_t)memoHigh     { return 0; }
- (uint16_t)cleanHigh    { return 0; }
- (uint16_t)typeHigh     { return 0; }
- (uint16_t)bestBattleStreak { return 0; }

- (NSString *)dailyTitle { return @""; }
- (NSString *)dayPhaseLabel {
  // Not from a "dayphase.h" (this fork has none) -- nothing draws this
  // without also checking dailyGoalCount == 0, so an empty string is safe.
  return @"";
}
- (NSInteger)dailyGoalCount { return 0; }
- (NSString *)doneText { return [NSString stringWithUTF8String:T(S_YES)]; }
- (NSString *)dailyRewardLine { return @""; }
- (void)ensureDailyGoals { /* no daily-goal system in this fork */ }
- (NSString *)dailyGoalLabelAtIndex:(NSInteger)i { return @""; }
- (NSUInteger)dailyGoalProgressAtIndex:(NSInteger)i { return 0; }
- (NSUInteger)dailyGoalTargetAtIndex:(NSInteger)i { return 0; }
- (BOOL)dailyGoalCompleteAtIndex:(NSInteger)i { return NO; }
- (NSInteger)dailyGoalKindAtIndex:(NSInteger)i { return 0; }

- (NSString *)boxTitle { return [NSString stringWithUTF8String:T(S_BOX_BTN)]; }
- (uint16_t)caughtCount    { return 0; }
- (uint16_t)knownDexCount  { return gPet.registeredCount(); }
- (uint8_t)nextDexGoal     { return 0; }
- (NSString *)caughtCountLine { return @""; }
- (NSString *)knownCountLine  { return [self pokedexLine]; }
- (NSString *)dexGoalLine     { return @""; }
- (NSString *)noCatchesText  { return @""; }
- (NSString *)raisedMarkText { return @""; }
- (NSString *)boxSortLabel { return @""; }
- (void)cycleBoxSort { /* box is Party-backed now; see TPParty, next-phase UI */ }
- (NSString *)pageLineForPage:(NSInteger)page count:(NSInteger)count { return @""; }
// Was declared in TPPet.h but never implemented -- PetScreen.swift's box page
// (stat card page 3) calls this on every render, so its absence crashed the
// app (unrecognized selector) the moment that page came on screen, taking
// the swipe path to every later page (battle stats, medals, progress) down
// with it. Honest zero, like the rest of this stubbed "Expanded" section:
// this fork's box is Party-backed (see TPParty), not the wild-catch box this
// getter was written for.
- (NSInteger)boxPageCountWithRowsPerPage:(NSInteger)rows { return 0; }
- (int16_t)boxDexAtIndex:(NSInteger)index { return -1; }
- (BOOL)isCaught:(int16_t)dex { return NO; }

- (NSString *)raisedCaughtLine {
  char out[24];
  snprintf(out, sizeof(out), "R:%u", gPet.registeredCount());
  return [NSString stringWithUTF8String:out];
}
- (NSString *)filterAllText    { return @""; }
- (NSString *)filterCaughtText { return @""; }

// --- type (Box rows + Pokedex detail) -----------------------------------
// This fork exposes typeName()/typeColor() natively (types.h) -- used
// directly here rather than the hardcoded name/colour tables the original
// fork's TPPet.mm carried, since there is no need to duplicate them.
- (NSString *)typeTextForDex:(int16_t)dex {
  const DexEntry *d = TPDexEntry(dex);
  if (d->type1 >= TYPE_COUNT) return @"";
  if (d->type2 == T_NONE || d->type2 >= TYPE_COUNT)
    return [NSString stringWithUTF8String:typeName(d->type1)];
  char out[24];
  snprintf(out, sizeof(out), "%s %s", typeName(d->type1), typeName(d->type2));
  return [NSString stringWithUTF8String:out];
}
- (uint16_t)typeColorForDex:(int16_t)dex {
  const DexEntry *d = TPDexEntry(dex);
  return typeColor(d->type1);
}

// --- minigame / training ------------------------------------------------
- (uint16_t)gameHigh      { return gPet.gameHi; }
- (uint16_t)strengthHigh  { return gPet.strHi; }
- (NSString *)newRecordText { return [NSString stringWithUTF8String:T(S_NEW_RECORD)]; }
- (NSString *)hitFastText   { return [NSString stringWithUTF8String:T(S_HIT_FAST)]; }

static NSString *TPFormatted(StrId id, unsigned v) {
  char out[40];
  snprintf(out, sizeof(out), T(id), v);
  return [NSString stringWithUTF8String:out];
}

- (NSString *)scoreLine:(uint16_t)score        { return TPFormatted(S_SCORE_FMT, score); }
- (NSString *)recordLine:(uint16_t)record      { return TPFormatted(S_RECORD_FMT, record); }
- (NSString *)shortRecordLine:(uint16_t)record { return TPFormatted(S_REC_FMT, record); }
- (NSString *)hitsLine:(uint16_t)hits          { return TPFormatted(S_HITS_FMT, hits); }
- (NSString *)strengthGainLine:(uint8_t)gain   { return TPFormatted(S_STR_GAIN_FMT, gain); }

- (NSString *)playResultMessage:(uint16_t)score {
  return [NSString stringWithUTF8String:T(score >= 10 ? S_GREAT_JOY : S_PLUS_JOY)];
}

// --- release dialog -----------------------------------------------------
- (NSString *)releaseQuestion {
  char out[48];
  snprintf(out, sizeof(out), T(S_RELEASE_FMT), TPDexEntry(gPet.speciesId)->name);
  return [NSString stringWithUTF8String:out];
}

- (NSString *)yesText   { return [NSString stringWithUTF8String:T(S_YES)]; }
- (NSString *)noText    { return [NSString stringWithUTF8String:T(S_NO)]; }
- (NSString *)nameLabel     { return [NSString stringWithUTF8String:T(S_NAME)]; }
- (NSString *)settingsTitle { return [NSString stringWithUTF8String:T(S_SET_TIME)]; }
// This fork kept the base's binary on/off strings (S_SND_ON/S_SND_OFF) rather
// than the "Expanded" fork's multi-level SoundMode -- a direct match, unlike
// the original iTamaPoke which had to substitute S_SND_FULL for S_SND_ON.
- (NSString *)soundOnText   { return [NSString stringWithUTF8String:T(S_SND_ON)]; }
- (NSString *)soundOffText  { return [NSString stringWithUTF8String:T(S_SND_OFF)]; }

@end

// --- static tables -----------------------------------------------------
static const DexEntry *TPDexEntry(int16_t dex) {
  if (dex < 0 || dex > DEX_COUNT) dex = 0;
  return &DEX_TBL[dex];
}

NSString *TPDexName(int16_t dex) {
  return [NSString stringWithUTF8String:TPDexEntry(dex)->name];
}

uint16_t TPDexAccent(int16_t dex) { return TPDexEntry(dex)->accent; }
uint8_t  TPDexBiome(int16_t dex)  { return TPDexEntry(dex)->biome; }

int16_t TPStarterDex(NSInteger slot) {
  return (slot >= 0 && slot < 3) ? kStarterDex[slot] : kStarterDex[0];
}

int16_t TPDexCount(void) { return DEX_COUNT; }

NSString *TPString(uint8_t strId) {
  if (strId >= STR_COUNT) return @"";
  return [NSString stringWithUTF8String:T((StrId)strId)];
}

void TPSetLanguage(uint8_t lang) {
  if (lang < LANG_COUNT) setLang((Lang)lang);
}

uint8_t TPLanguage(void) { return (uint8_t)gLang; }

void TPSetSfxHandler(void (^handler)(uint8_t)) {
  gSfxBlock = [handler copy];
  TPSetSfxHook(handler ? TPSfxTrampoline : NULL);
}

NSString *TPBarLabel(NSInteger index) {
  StrId id;
  switch (index) {
    case 0:  id = S_BAR_FOOD; break;
    case 1:  id = S_BAR_JOY;  break;
    case 2:  id = S_BAR_ENE;  break;
    default: id = S_BAR_HYG;  break;
  }
  return [NSString stringWithUTF8String:T(id)];
}

NSString *TPChooseStarterTitle(void) {
  return [NSString stringWithUTF8String:T(S_CHOOSE_STARTER)];
}

NSArray<NSString *> *TPNoSpritesLines(void) {
  return @[ [NSString stringWithUTF8String:T(S_NO_SPRITES)],
            [NSString stringWithUTF8String:T(S_LOAD_SPRITES)] ];
}
