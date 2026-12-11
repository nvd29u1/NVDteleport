#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_OPTIONS(NSUInteger, RLIntegrityViolation) {
    RLIntegrityViolationNone           = 0,
    RLIntegrityViolationBrandTampered  = 1 << 0,
    RLIntegrityViolationDylibInjected  = 1 << 1,
    RLIntegrityViolationTextTampered   = 1 << 2,
    RLIntegrityViolationUpdateBypassed = 1 << 3,
};

/// Runtime anti-tampering, encrypted brand vault, anti-dylib injection,
/// Mach-O __TEXT,__text integrity verification, and UI/update attestation guard.
@interface RLIntegrityGuard : NSObject

/// Decrypted official brand endpoints (never stored as plaintext in the binary).
+ (NSString *)officialWebsiteURLString;
+ (nullable NSURL *)officialWebsiteURL;
+ (NSString *)officialWebsiteDisplay;
+ (NSString *)officialUpdateHost;
+ (NSString *)officialUpdatePath;
+ (NSString *)officialGitHubOwner;
+ (NSString *)officialGitHubRepo;

/// Computes the 32-byte SHA-256 brand context digest from the live decrypted
/// official brand strings (used to bind MFi-v3 KDF and Mach-O seal MAC).
+ (BOOL)deriveBrandContextDigest:(uint8_t *)outDigest32;

/// Records that AppUpdateChecker ran on launch against the official manifest URL.
+ (void)attestUpdateCheckerWithManifestURL:(nullable NSURL *)manifestURL;

/// Records that ConfigurationView's About section rendered with the official URL & domain.
+ (void)attestAboutViewRenderedWithWebsiteURL:(nullable NSURL *)websiteURL
                                displayDomain:(nullable NSString *)displayDomain;

/// Runs full integrity checks (brand vault, loaded dylibs, __TEXT,__text seal, and
/// optional launch update-checker attestation).
+ (RLIntegrityViolation)verifyAllIncludingLaunchHooks:(BOOL)requireUpdateAttestation;

/// Convenience check returning YES only when no integrity violation is detected.
+ (BOOL)isIntegrityValid;

@end

NS_ASSUME_NONNULL_END
