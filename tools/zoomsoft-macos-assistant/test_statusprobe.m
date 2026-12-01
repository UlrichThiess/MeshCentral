// Copyright 2026 ZOOMsoft GmbH. Licensed under Apache-2.0.
// Test fresh subprocess results without touching real protected data or grants.
#define main zs_application_main
#import "Assistant.m"
#undef main

@interface ProbeAssistant : Assistant
@property(nonatomic, copy) NSString *fixturePath;
@property(nonatomic, assign) BOOL failProbe;
@property(nonatomic, assign) BOOL delayProbe;
@property(nonatomic, assign) NSUInteger launches;
@end

@implementation ProbeAssistant
- (NSTask *)makeScreenProbeTask {
    NSTask *task = [[NSTask alloc] init];
    ++self.launches;
    if (self.failProbe) {
        task.executableURL = [NSURL fileURLWithPath:@"/usr/bin/false"];
    } else if (self.delayProbe) {
        task.executableURL = [NSURL fileURLWithPath:@"/bin/sleep"];
        task.arguments = @[@"10"];
    } else {
        task.executableURL = [NSURL fileURLWithPath:@"/bin/cat"];
        task.arguments = @[self.fixturePath];
    }
    return task;
}
@end

static NSUInteger checks = 0;
static void check(BOOL condition, NSString *message) {
    if (!condition) { fprintf(stderr, "FAILED: %s\n", message.UTF8String); exit(1); }
    ++checks;
}

static void waitUntil(BOOL (^condition)(void), NSTimeInterval timeout) {
    NSDate *deadline = [NSDate dateWithTimeIntervalSinceNow:timeout];
    while (!condition() && deadline.timeIntervalSinceNow > 0) {
        [[NSRunLoop currentRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.01]];
    }
    check(condition(), @"Probe completes without blocking the GUI");
}

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        if (argc != 2) { return 64; }
        [NSApplication sharedApplication];
        NSString *directory = [NSTemporaryDirectory() stringByAppendingPathComponent:NSUUID.UUID.UUIDString];
        NSFileManager *manager = NSFileManager.defaultManager;
        check([manager createDirectoryAtPath:directory withIntermediateDirectories:YES attributes:nil error:NULL], @"Temporary probe directory created");
        NSString *path = [directory stringByAppendingPathComponent:@"status"];
        ProbeAssistant *app = [[ProbeAssistant alloc] init];
        app.fixturePath = path;
        check(![app screenPermissionKnown], @"Initial probe state is unknown");
        check([@"ZOOMSOFT:SCREEN=1\n" writeToFile:path atomically:YES encoding:NSUTF8StringEncoding error:NULL], @"Allowed fixture written");
        [app refreshScreenPermission];
        [app refreshScreenPermission];
        check(app.launches == 1, @"Concurrent refresh requests share one running probe");
        waitUntil(^BOOL{ return app.screenProbe == nil; }, 5);
        check([app screenPermissionKnown] && [app screenPermission], @"Allowed state comes from the child result");

        check([@"ZOOMSOFT:SCREEN=0\n" writeToFile:path atomically:YES encoding:NSUTF8StringEncoding error:NULL], @"Revoked fixture written");
        check([app screenPermission], @"The old parent snapshot still contains the prior grant");
        [app refreshScreenPermission];
        waitUntil(^BOOL{ return app.screenProbe == nil; }, 5);
        check([app screenPermissionKnown] && ![app screenPermission] && app.launches == 2, @"New child observes revocation despite the prior parent snapshot");

        check([@"ZOOMSOFT:SCREEN=1\n" writeToFile:path atomically:YES encoding:NSUTF8StringEncoding error:NULL], @"Grant restored in fixture");
        [app refreshScreenPermission];
        waitUntil(^BOOL{ return app.screenProbe == nil; }, 5);
        check([app screenPermission], @"A later grant is observed too");

        check([@"invalid result\n" writeToFile:path atomically:YES encoding:NSUTF8StringEncoding error:NULL], @"Invalid fixture written");
        [app refreshScreenPermission];
        waitUntil(^BOOL{ return app.screenProbe == nil; }, 5);
        check(![app screenPermissionKnown], @"Invalid IPC data never becomes a false off state");
        app.failProbe = YES;
        [app refreshScreenPermission];
        waitUntil(^BOOL{ return app.screenProbe == nil; }, 5);
        check(![app screenPermissionKnown], @"Unsuccessful child never reports a permission");
        app.failProbe = NO;
        app.delayProbe = YES;
        [app refreshScreenPermission];
        NSTask *slow = app.screenProbe;
        waitUntil(^BOOL{ return app.screenProbe == nil && !slow.running; }, 6);
        check(![app screenPermissionKnown], @"Timeout replaces stale results with unknown");
        [app refreshScreenPermission];
        NSTask *stopped = app.screenProbe;
        app.quitting = YES;
        [app stopScreenProbe];
        waitUntil(^BOOL{ return !stopped.running; }, 3);
        NSUInteger launches = app.launches;
        [app refreshScreenPermission];
        check(app.launches == launches, @"Terminating app never starts another probe");

        // Smoke-test the real public preflight branch in the product executable.
        // The helper must exit without creating the application or its agent.
        NSTask *native = [[NSTask alloc] init];
        native.executableURL = [NSURL fileURLWithPath:[NSString stringWithUTF8String:argv[1]]];
        native.arguments = @[@"--screen-permission-status"];
        NSPipe *output = [NSPipe pipe];
        native.standardOutput = output;
        check([native launchAndReturnError:NULL], @"Real read-only helper launched");
        waitUntil(^BOOL{ return !native.running; }, 5);
        NSString *value = [[NSString alloc] initWithData:[output.fileHandleForReading readDataToEndOfFile] encoding:NSUTF8StringEncoding];
        check(native.terminationStatus == 0 &&
              ([value isEqualToString:@"ZOOMSOFT:SCREEN=0\n"] || [value isEqualToString:@"ZOOMSOFT:SCREEN=1\n"]),
              @"Real helper returns only the documented read-only result");
        check([manager removeItemAtPath:directory error:NULL], @"Probe fixtures removed");
        printf("%lu screen status probe checks passed.\n", (unsigned long)checks);
    }
    return 0;
}
