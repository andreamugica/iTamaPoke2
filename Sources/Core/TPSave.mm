#import "TPSave.h"
#include "save.h"
#include <vector>

NSErrorDomain const TPSaveErrorDomain = @"TPSaveErrorDomain";

@implementation TPSave

+ (nullable NSData *)exportSaveWithError:(NSError **)error {
  // saveExportSize() is documented as "roughly what saveExport needs" -- not
  // a hard guarantee -- so this grows the buffer and retries rather than
  // trusting the estimate blindly. saveExport() itself returns 0 (rather than
  // writing a truncated blob) whenever the buffer is too small, so a short
  // buffer is always detected, never silently corrupted.
  size_t cap = saveExportSize();
  for (int attempt = 0; attempt < 4; attempt++) {
    std::vector<uint8_t> buf(cap);
    size_t n = saveExport(buf.data(), buf.size());
    if (n > 0) return [NSData dataWithBytes:buf.data() length:n];
    cap *= 2;
  }
  if (error) {
    *error = [NSError errorWithDomain:TPSaveErrorDomain
                                  code:TPSaveErrorExportTooLarge
                              userInfo:@{ NSLocalizedDescriptionKey:
                                            @"The save is larger than expected and did not fit." }];
  }
  return nil;
}

+ (BOOL)importSave:(NSData *)data error:(NSError **)error {
  bool ok = saveImport(static_cast<const uint8_t *>(data.bytes), (size_t)data.length);
  if (!ok && error) {
    *error = [NSError errorWithDomain:TPSaveErrorDomain
                                  code:TPSaveErrorInvalidData
                              userInfo:@{ NSLocalizedDescriptionKey:
                                            @"This is not a valid TamaPoke save, or it is corrupted." }];
  }
  return ok;
}

@end
