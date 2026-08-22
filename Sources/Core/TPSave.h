#pragma once
#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// Domain for errors `TPSave` produces.
FOUNDATION_EXPORT NSErrorDomain const TPSaveErrorDomain;

typedef NS_ENUM(NSInteger, TPSaveError) {
  /// `saveExport()` could not fit the whole save in a buffer sized off
  /// `saveExportSize()`, even after growing it -- should not happen in
  /// practice; it means the store is unexpectedly large.
  TPSaveErrorExportTooLarge = 1,
  /// `saveImport()` rejected the blob: not ours (bad magic), a version this
  /// build does not understand, a corrupt/truncated blob, or a bad checksum.
  /// save.h validates the WHOLE blob before touching anything, so on this
  /// error nothing was changed.
  TPSaveErrorInvalidData = 2,
};

// Objective-C facade over save.h's whole-save binary backup (`saveExport`/
// `saveImport`/`saveExportSize`). Unlike the sibling iOS port's `TPSaveFile`
// (JSON over a hand-listed key set, ported from a different upstream fork
// whose `Pet::save()`/`load()` were JSON-shaped), THIS fork's save.h is a
// single length-prefixed binary blob keyed by `SAVE_FIELDS` -- every NVS key
// the firmware persists, walked through the same `Preferences` shim on device
// and in this port. `TPSave` is the natural place for a future
// `TPSaveFile`-equivalent to plug in: it hands back opaque `NSData`, so the
// Swift layer only has to decide WHERE that data goes (Files app export,
// iCloud, a share sheet) rather than how to serialise it.
@interface TPSave : NSObject

/// Serialises the whole live save (the creature, party, box, badges, dex
/// progress, streak, trainer name, settings -- everything `SAVE_FIELDS`
/// lists) into one binary blob. Safe to call at any time; it reads straight
/// out of the store, not out of any live C++ object, so it does not need the
/// caller to flush anything first.
///
/// Returns nil (and sets `*error`) only if the save unexpectedly does not fit
/// even after growing the buffer past `saveExportSize()`'s estimate.
+ (nullable NSData *)exportSaveWithError:(NSError **)error;

/// Restores a blob produced by `exportSaveWithError:`. VALIDATES THE WHOLE
/// BLOB before writing anything -- magic, version and checksum -- so a
/// rejected import leaves every existing key untouched, and a successful one
/// `clear()`s the store first, so it fully replaces rather than merges with
/// whatever was there.
///
/// The caller must reload the live game state afterwards (e.g. `[TPPet.shared
/// reload]`) -- this only touches the underlying store, exactly like the
/// firmware's console `IMPORT`, which requires a reboot to take effect.
+ (BOOL)importSave:(NSData *)data error:(NSError **)error;

@end

NS_ASSUME_NONNULL_END
