// SPDX-License-Identifier: GPL-3.0-only
#import <Metal/Metal.h>
#import <objc/runtime.h>
#include <crt_externs.h>
#include <dlfcn.h>

static BOOL launchingGame(void) {
    const char *install = getenv("STEAM_COMPAT_INSTALL_PATH");
    if (!install || *install != '/') return NO;
    NSString *root = [@(install).stringByResolvingSymlinksInPath stringByAppendingString:@"/"];
    for (char **arg = *_NSGetArgv(); *arg; ++arg) {
        NSString *path = [@(*arg) stringByReplacingOccurrencesOfString:@"\\" withString:@"/"];
        if (![path.pathExtension.lowercaseString isEqual:@"exe"]) continue;
        if (path.length > 3 && [path characterAtIndex:1] == ':') {
            const char *prefix = getenv("WINEPREFIX");
            if (!prefix) continue;
            NSString *drive = [path substringToIndex:2].lowercaseString;
            path = [NSString stringWithFormat:@"%s/dosdevices/%@/%@", prefix, drive, [path substringFromIndex:3]];
        }
        if ([path.stringByResolvingSymlinksInPath.lowercaseString hasPrefix:root.lowercaseString]) return YES;
    }
    return NO;
}

static void setLatency(void) {
    const char *queue = getenv("ALLOY_QUEUE") ?: "";
    if (strcmp(queue, "1") && strcmp(queue, "2")) return;
    NSString *current = @(getenv("DXMT_CONFIG") ?: "");
    NSMutableArray *options = [NSMutableArray array];
    for (NSString *entry in [current componentsSeparatedByString:@";"]) {
        NSString *key = [entry componentsSeparatedByString:@"="].firstObject;
        if (entry.length && ![[key stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet]
                              isEqual:@"dxgi.maxFrameLatency"]) [options addObject:entry];
    }
    [options addObject:[NSString stringWithFormat:@"dxgi.maxFrameLatency=%s", queue]];
    setenv("DXMT_CONFIG", [options componentsJoinedByString:@";"].UTF8String, 1);
}

static void startFrameGen(void) {
    Class buffer = objc_getClass("_MTLCommandBuffer");
    const char *metal = buffer ? class_getImageName(buffer) : NULL;
    if (!metal) return;
    void *core = dlopen("/Applications/Alloy.app/Contents/Frameworks/libAlloyFrameGenCore.dylib",
                        RTLD_NOW | RTLD_LOCAL);
    void (*install)(const char *) = core ? dlsym(core, "AlloyFG_Install") : NULL;
    if (!install) {
        fprintf(stderr, "[Toolkit] Frame generation unavailable: %s\n", dlerror());
        return;
    }
    // NotProton's overlay can redirect Alloy's automatic Metal lookup to the shim.
    Dl_info source = {0};
    dladdr(MTLCreateSystemDefaultDevice, &source);
    install(source.dli_fname && !strcmp(source.dli_fname, metal) ? NULL : metal);
}

__attribute__((constructor)) static void startToolkit(void) {
    @autoreleasepool {
        setLatency();
        if (!launchingGame()) return;
        fprintf(stderr, "[Toolkit] DXMT_CONFIG=%s\n", getenv("DXMT_CONFIG") ?: "");
        if (!strcmp(getenv("ALLOY_FRAMEGEN") ?: "", "1")) startFrameGen();
    }
}
