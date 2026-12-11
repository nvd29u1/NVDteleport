#import "RLIntegrityGuard.h"
#import <CommonCrypto/CommonDigest.h>
#import <CommonCrypto/CommonHMAC.h>
#import <TargetConditionals.h>
#import <dlfcn.h>
#import <libkern/OSByteOrder.h>
#import <mach-o/dyld.h>
#import <mach-o/getsect.h>
#import <mach-o/loader.h>
#import <stdatomic.h>
#import <stdlib.h>
#import <string.h>

#if __has_include("RLMFiVaultData.h")
#include "RLMFiVaultData.h"
#else
#define RL_BRAND_VAULT_PRESENT 0
#endif

typedef struct __attribute__((packed)) {
    uint8_t magic[8];
    uint32_t enabled;
    uint32_t textSectionSize;
    uint8_t textSha256[32];
    uint8_t sealMac[32];
} RLBinarySeal;

// Placed in __DATA,__rl_seal so post-link sealing patches this struct without
// altering __TEXT,__text bytes.
__attribute__((used, section("__DATA,__rl_seal")))
static volatile RLBinarySeal gRLBinarySeal = {
    .magic = {'R', 'L', 'S', 'E', 'A', 'L', '0', '1'},
    .enabled = 0,
    .textSectionSize = 0,
    .textSha256 = {0},
    .sealMac = {0},
};

static atomic_int gRLUpdateAttested = 0;
static atomic_int gRLAboutAttested = 0;
static atomic_uint gRLStickyViolations = 0;
static NSTimeInterval gRLBootUptime = 0;

__attribute__((constructor))
static void RLIntegrityBootstrap(void) {
    gRLBootUptime = NSProcessInfo.processInfo.systemUptime;
}

static inline void RLGuardSecureZero(void *ptr, size_t len) {
    if (ptr && len > 0) {
        (void)memset_s(ptr, len, 0, len);
    }
}

typedef NS_ENUM(NSUInteger, RLBrandIndex) {
    RLBrandIndexWebsiteURL = 0,
    RLBrandIndexWebsiteDisplay = 1,
    RLBrandIndexUpdateHost = 2,
    RLBrandIndexUpdatePath = 3,
    RLBrandIndexGitHubOwner = 4,
    RLBrandIndexGitHubRepo = 5,
};

__attribute__((visibility("hidden")))
static NSString * _Nullable RLDecodeBrandItem(RLBrandIndex targetIndex) {
#if RL_BRAND_VAULT_PRESENT
    uint8_t buf[RL_BRAND_BUF_LEN];
    memset(buf, 0, sizeof(buf));
    for (size_t i = 0; i < RL_BRAND_BUF_LEN; i++) {
        uint8_t idx = kRLBPerm[i];
        if (idx >= RL_BRAND_BUF_LEN) {
            RLGuardSecureZero(buf, sizeof(buf));
            return nil;
        }
        buf[idx] = (uint8_t)(((uint8_t)(kRLBSeg0[i] - kRLBSeg2[i])) ^ kRLBSeg1[i]);
    }

    size_t pos = 0;
    NSString *result = nil;
    for (NSUInteger item = 0; item < RL_BRAND_ITEM_COUNT; item++) {
        if (pos >= RL_BRAND_BUF_LEN) {
            result = nil;
            break;
        }
        uint8_t len = buf[pos++];
        if (pos + len > RL_BRAND_BUF_LEN) {
            result = nil;
            break;
        }
        if (item == (NSUInteger)targetIndex) {
            result = [[NSString alloc] initWithBytes:(buf + pos)
                                              length:len
                                            encoding:NSUTF8StringEncoding];
            break;
        }
        pos += len;
    }

    RLGuardSecureZero(buf, sizeof(buf));
    return result;
#else
    // Fallback only if pre-build vault script was not executed.
    switch (targetIndex) {
        case RLBrandIndexWebsiteURL: return @"https://ireloc.com";
        case RLBrandIndexWebsiteDisplay: return @"iReloc.com";
        case RLBrandIndexUpdateHost: return @"ireloc.com";
        case RLBrandIndexUpdatePath: return @"/api/version";
        case RLBrandIndexGitHubOwner: return @"copymuse";
        case RLBrandIndexGitHubRepo: return @"iReloc";
    }
    return nil;
#endif
}

#if !defined(DEBUG) && !TARGET_OS_SIMULATOR
__attribute__((visibility("hidden")))
static BOOL RLIsAllowedImagePath(const char *path) {
    if (!path || path[0] == '\0') return YES;

    // System & Apple runtime frameworks / dyld shared cache / cryptexes
    static const char * const kAllowedPrefixes[] = {
        "/System/Library/",
        "/System/Cryptexes/",
        "/usr/lib/",
        "/private/preboot/",
        "/System/Developer/",
        "/Developer/",
        "/Library/Developer/",
        "/Applications/Xcode",
    };
    for (size_t i = 0; i < sizeof(kAllowedPrefixes) / sizeof(kAllowedPrefixes[0]); i++) {
        if (strncmp(path, kAllowedPrefixes[i], strlen(kAllowedPrefixes[i])) == 0) {
            return YES;
        }
    }

    // Legitimate LiveContainer guest runtime & Xcode instrumentation dylibs
    static const char * const kAllowedSubstrings[] = {
        "/LiveContainer.app/",
        "LiveContainer.dylib",
        "LiveContainerShared",
        "libMainThreadChecker.dylib",
        "libViewDebuggerSupport.dylib",
        "libBacktraceRecording.dylib",
        "libRPAC.dylib",
        "PreviewsInjection",
        "libLogRedirect.dylib",
        "libXCTTargetBootstrapInject.dylib",
    };
    for (size_t i = 0; i < sizeof(kAllowedSubstrings) / sizeof(kAllowedSubstrings[0]); i++) {
        if (strstr(path, kAllowedSubstrings[i]) != NULL) {
            return YES;
        }
    }

    return NO;
}
#endif

__attribute__((visibility("hidden")))
static BOOL RLDetectInjectedDylibs(void) {
#if defined(DEBUG) || TARGET_OS_SIMULATOR
    // Xcode Debug builds load *.debug.dylib, __preview.dylib, and debugger instrumentation dylibs.
    return NO;
#else
    // 1. Check DYLD_INSERT_LIBRARIES environment variable
    const char *envInsert = getenv("DYLD_INSERT_LIBRARIES");
    if (envInsert && envInsert[0] != '\0') {
        NSString *envStr = [NSString stringWithUTF8String:envInsert];
        NSArray<NSString *> *parts = [envStr componentsSeparatedByString:@":"];
        for (NSString *entry in parts) {
            NSString *trimmed = [entry stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
            if (trimmed.length == 0) continue;
            if (!RLIsAllowedImagePath(trimmed.UTF8String)) {
                return YES;
            }
        }
    }

    // 2. Identify our own Mach-O image path via dladdr so LiveContainer and standalone both work
    Dl_info selfInfo;
    const char *selfPath = NULL;
    if (dladdr((const void *)&gRLBinarySeal, &selfInfo) != 0 && selfInfo.dli_fname) {
        selfPath = selfInfo.dli_fname;
    }

    uint32_t count = _dyld_image_count();
    for (uint32_t i = 0; i < count; i++) {
        const char *name = _dyld_get_image_name(i);
        if (!name || name[0] == '\0') continue;
        if (i == 0) continue; // Main executable
        if (selfPath && strcmp(name, selfPath) == 0) continue; // Self binary (e.g., under LiveContainer)
        if (!RLIsAllowedImagePath(name)) {
            return YES;
        }
    }

    return NO;
#endif
}

__attribute__((visibility("hidden")))
static BOOL RLVerifyTextSegmentSeal(const uint8_t brandDigest[CC_SHA256_DIGEST_LENGTH]) {
    RLBinarySeal sealCopy;
    memcpy(&sealCopy, (const void *)&gRLBinarySeal, sizeof(RLBinarySeal));

    static const uint8_t kExpectedMagic[8] = {'R', 'L', 'S', 'E', 'A', 'L', '0', '1'};
    if (timingsafe_bcmp(sealCopy.magic, kExpectedMagic, 8) != 0) {
        return NO;
    }

    if (sealCopy.enabled == 0) {
#if defined(DEBUG) || TARGET_OS_SIMULATOR
        return YES;
#else
        return NO;
#endif
    }

    if (sealCopy.enabled != 1 || sealCopy.textSectionSize == 0) {
        return NO;
    }

    // Locate our own 64-bit Mach-O header via dladdr (works standalone and under LiveContainer)
    Dl_info selfInfo;
    if (dladdr((const void *)&gRLBinarySeal, &selfInfo) == 0 || !selfInfo.dli_fbase) {
        return NO;
    }

    const struct mach_header_64 *header = (const struct mach_header_64 *)selfInfo.dli_fbase;
    if (header->magic != MH_MAGIC_64) {
        return NO;
    }

    unsigned long textSize = 0;
    const uint8_t *textPtr = getsectiondata(header, "__TEXT", "__text", &textSize);
    if (!textPtr || textSize == 0 || textSize != (unsigned long)sealCopy.textSectionSize) {
        return NO;
    }

    // Hash __TEXT,__text in chunks
    uint8_t computedTextHash[CC_SHA256_DIGEST_LENGTH];
    CC_SHA256_CTX shaCtx;
    CC_SHA256_Init(&shaCtx);
    size_t remaining = (size_t)textSize;
    const uint8_t *cursor = textPtr;
    while (remaining > 0) {
        CC_LONG chunk = (remaining > (size_t)0x40000000u) ? (CC_LONG)0x40000000u : (CC_LONG)remaining;
        CC_SHA256_Update(&shaCtx, cursor, chunk);
        cursor += chunk;
        remaining -= (size_t)chunk;
    }
    CC_SHA256_Final(computedTextHash, &shaCtx);

    int textDiff = timingsafe_bcmp(computedTextHash, sealCopy.textSha256, CC_SHA256_DIGEST_LENGTH);
    RLGuardSecureZero(computedTextHash, sizeof(computedTextHash));
    if (textDiff != 0) {
        return NO;
    }

    // Verify sealMac = HMAC-SHA256(brandDigest, enabled_le(4) || textSectionSize_le(4) || textSha256(32))
    uint8_t macInput[4 + 4 + CC_SHA256_DIGEST_LENGTH];
    uint32_t enabledLE = OSSwapHostToLittleInt32(sealCopy.enabled);
    uint32_t sizeLE = OSSwapHostToLittleInt32(sealCopy.textSectionSize);
    memcpy(macInput, &enabledLE, 4);
    memcpy(macInput + 4, &sizeLE, 4);
    memcpy(macInput + 8, sealCopy.textSha256, CC_SHA256_DIGEST_LENGTH);

    uint8_t computedMac[CC_SHA256_DIGEST_LENGTH];
    CCHmac(kCCHmacAlgSHA256, brandDigest, CC_SHA256_DIGEST_LENGTH, macInput, sizeof(macInput), computedMac);
    int macDiff = timingsafe_bcmp(computedMac, sealCopy.sealMac, CC_SHA256_DIGEST_LENGTH);
    RLGuardSecureZero(computedMac, sizeof(computedMac));
    RLGuardSecureZero(macInput, sizeof(macInput));

    return macDiff == 0;
}

@implementation RLIntegrityGuard

+ (NSString *)officialWebsiteURLString {
    return RLDecodeBrandItem(RLBrandIndexWebsiteURL) ?: @"";
}

+ (nullable NSURL *)officialWebsiteURL {
    NSString *str = [self officialWebsiteURLString];
    if (str.length == 0) return nil;
    return [NSURL URLWithString:str];
}

+ (NSString *)officialWebsiteDisplay {
    return RLDecodeBrandItem(RLBrandIndexWebsiteDisplay) ?: @"";
}

+ (NSString *)officialUpdateHost {
    return RLDecodeBrandItem(RLBrandIndexUpdateHost) ?: @"";
}

+ (NSString *)officialUpdatePath {
    return RLDecodeBrandItem(RLBrandIndexUpdatePath) ?: @"";
}

+ (NSString *)officialGitHubOwner {
    return RLDecodeBrandItem(RLBrandIndexGitHubOwner) ?: @"";
}

+ (NSString *)officialGitHubRepo {
    return RLDecodeBrandItem(RLBrandIndexGitHubRepo) ?: @"";
}

+ (BOOL)deriveBrandContextDigest:(uint8_t *)outDigest32 {
    if (!outDigest32) return NO;
    NSString *urlStr = RLDecodeBrandItem(RLBrandIndexWebsiteURL);
    NSString *displayStr = RLDecodeBrandItem(RLBrandIndexWebsiteDisplay);
    NSString *updateHost = RLDecodeBrandItem(RLBrandIndexUpdateHost);
    NSString *updatePath = RLDecodeBrandItem(RLBrandIndexUpdatePath);
    if (urlStr.length == 0 || displayStr.length == 0 || updateHost.length == 0 || updatePath.length == 0) {
        return NO;
    }

    NSString *combined = [NSString stringWithFormat:@"%@|%@|%@%@", urlStr, displayStr, updateHost, updatePath];
    NSData *utf8 = [combined dataUsingEncoding:NSUTF8StringEncoding];
    if (utf8.length == 0) return NO;

    CC_SHA256(utf8.bytes, (CC_LONG)utf8.length, outDigest32);
    return YES;
}

+ (void)attestUpdateCheckerWithManifestURL:(nullable NSURL *)manifestURL {
    NSString *expectedHost = [self officialUpdateHost];
    NSString *expectedPath = [self officialUpdatePath];
    BOOL hostOK = (manifestURL.host.length > 0 &&
                   expectedHost.length > 0 &&
                   [manifestURL.host caseInsensitiveCompare:expectedHost] == NSOrderedSame);
    BOOL pathOK = (manifestURL.path.length > 0 &&
                   expectedPath.length > 0 &&
                   [manifestURL.path isEqualToString:expectedPath]);
    if (hostOK && pathOK) {
        atomic_store(&gRLUpdateAttested, 1);
    } else {
        atomic_fetch_or(&gRLStickyViolations, (unsigned int)RLIntegrityViolationUpdateBypassed);
    }
}

+ (void)attestAboutViewRenderedWithWebsiteURL:(nullable NSURL *)websiteURL
                                displayDomain:(nullable NSString *)displayDomain {
    NSString *expectedURL = [self officialWebsiteURLString];
    NSString *expectedDisplay = [self officialWebsiteDisplay];
    BOOL urlOK = (websiteURL.absoluteString.length > 0 &&
                  expectedURL.length > 0 &&
                  [websiteURL.absoluteString caseInsensitiveCompare:expectedURL] == NSOrderedSame);
    BOOL displayOK = (displayDomain.length > 0 &&
                      expectedDisplay.length > 0 &&
                      [displayDomain isEqualToString:expectedDisplay]);
    if (urlOK && displayOK) {
        atomic_store(&gRLAboutAttested, 1);
    } else {
        atomic_fetch_or(&gRLStickyViolations, (unsigned int)RLIntegrityViolationBrandTampered);
    }
}

+ (RLIntegrityViolation)verifyAllIncludingLaunchHooks:(BOOL)requireUpdateAttestation {
    RLIntegrityViolation violations = (RLIntegrityViolation)atomic_load(&gRLStickyViolations);

    uint8_t brandDigest[CC_SHA256_DIGEST_LENGTH];
    BOOL brandOK = [self deriveBrandContextDigest:brandDigest];
    if (!brandOK) {
        violations |= RLIntegrityViolationBrandTampered;
    }

    if (RLDetectInjectedDylibs()) {
        violations |= RLIntegrityViolationDylibInjected;
    }

    if (brandOK && !RLVerifyTextSegmentSeal(brandDigest)) {
        violations |= RLIntegrityViolationTextTampered;
    }

    RLGuardSecureZero(brandDigest, sizeof(brandDigest));

    if (requireUpdateAttestation) {
        NSTimeInterval elapsed = NSProcessInfo.processInfo.systemUptime - gRLBootUptime;
        if (elapsed > 4.0 && atomic_load(&gRLUpdateAttested) == 0) {
            violations |= RLIntegrityViolationUpdateBypassed;
        }
    }

    if (violations != RLIntegrityViolationNone) {
        atomic_fetch_or(&gRLStickyViolations, (unsigned int)violations);
    }
    return violations;
}

+ (BOOL)isIntegrityValid {
    return [self verifyAllIncludingLaunchHooks:NO] == RLIntegrityViolationNone;
}

@end
