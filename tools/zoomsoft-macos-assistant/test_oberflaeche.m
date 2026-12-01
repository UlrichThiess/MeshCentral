// Copyright 2026 ZOOMsoft GmbH. Licensed under Apache-2.0.
// Test the production Cocoa UI without requesting permissions or starting agents.
#define main zs_application_main
#import "Assistant.m"
#undef main

@interface TestAssistant : Assistant
@property(nonatomic, assign) BOOL screenAllowed;
@property(nonatomic, assign) BOOL inputAllowed;
@property(nonatomic, assign) NSUInteger screenRequests;
@property(nonatomic, assign) NSUInteger inputRequests;
@property(nonatomic, assign) BOOL settingsUnavailable;
@property(nonatomic, strong) NSMutableArray<NSURL *> *openedURLs;
@end

@implementation TestAssistant
- (BOOL)screenPermission { return self.screenAllowed; }
- (BOOL)inputPermission { return self.inputAllowed; }
- (void)requestScreenPermission { ++self.screenRequests; }
- (void)requestInputPermission { ++self.inputRequests; }
- (void)checkFiles { /* File-system access is tested separately with fixtures. */ }
- (void)rememberFileCheck { self.fileCheckRequested = YES; }
- (BOOL)openSettingsURL:(NSURL *)url {
    [self.openedURLs addObject:url];
    return !self.settingsUnavailable;
}
@end

static NSUInteger checks = 0;
static void check(BOOL condition, NSString *message) {
    if (!condition) { fprintf(stderr, "FAILED: %s\n", message.UTF8String); exit(1); }
    ++checks;
}

int main(int argc, const char *argv[]) {
    @autoreleasepool {
        if (argc != 3) { return 64; }
        NSApplication *application = [NSApplication sharedApplication];
        [application setActivationPolicy:NSApplicationActivationPolicyRegular];
        application.applicationIconImage = [[NSImage alloc] initWithContentsOfFile:[NSString stringWithUTF8String:argv[2]]];
        TestAssistant *app = [[TestAssistant alloc] init];
        app.fileCheckRequested = NO;
        app.openedURLs = [NSMutableArray array];
        [app menu];
        [app buildWindow];
        [app permissions];
        check([app.window.title isEqualToString:@"Fernwartung | ZOOMsoft GmbH"], @"Corrected window title");
        check(app.screenSwitch.state == NSControlStateValueOff && [app.screenStatus.stringValue isEqualToString:@"Aus"], @"Screen denied");
        check(app.inputSwitch.state == NSControlStateValueOff && [app.inputStatus.stringValue isEqualToString:@"Aus"], @"Input denied");
        check(app.fileSwitch.state == NSControlStateValueOff && [app.fileStatus.stringValue isEqualToString:@"Prüfen"], @"Unknown file access is not a grant");

        app.screenSwitch.state = NSControlStateValueOn;
        [app.screenSwitch sendAction:app.screenSwitch.action to:app.screenSwitch.target];
        check(app.screenRequests == 1, @"Screen permission requested on enable");
        check([app.openedURLs.lastObject.absoluteString hasSuffix:@"?Privacy_ScreenCapture"], @"Screen settings route");
        check(app.screenSwitch.state == NSControlStateValueOff, @"Denied screen grant stays off after click");
        app.screenAllowed = YES;
        [app permissions];
        check(app.screenSwitch.state == NSControlStateValueOn, @"Screen grant refresh");
        app.screenSwitch.state = NSControlStateValueOff;
        [app.screenSwitch sendAction:app.screenSwitch.action to:app.screenSwitch.target];
        check(app.screenRequests == 1 && app.screenSwitch.state == NSControlStateValueOn, @"Disabling opens settings without pretending to revoke screen access");

        app.inputSwitch.state = NSControlStateValueOn;
        [app.inputSwitch sendAction:app.inputSwitch.action to:app.inputSwitch.target];
        check(app.inputRequests == 1, @"Input permission requested on enable");
        check([app.openedURLs.lastObject.absoluteString hasSuffix:@"?Privacy_Accessibility"], @"Input settings route");
        check(app.inputSwitch.state == NSControlStateValueOff, @"Denied input grant stays off after click");
        app.inputAllowed = YES;
        [app permissions];
        app.inputSwitch.state = NSControlStateValueOff;
        [app.inputSwitch sendAction:app.inputSwitch.action to:app.inputSwitch.target];
        check(app.inputRequests == 1 && app.inputSwitch.state == NSControlStateValueOn, @"Disabling opens settings without pretending to revoke input access");

        app.fileSwitch.state = NSControlStateValueOn;
        [app.fileSwitch sendAction:app.fileSwitch.action to:app.fileSwitch.target];
        check(app.fileCheckRequested && app.waitingForFileSettings, @"File check follows deliberate user action");
        check([app.openedURLs.lastObject.absoluteString hasSuffix:@"?Privacy_AllFiles"], @"Full Disk Access settings route");
        check(app.fileSwitch.state == NSControlStateValueOff, @"Opening file settings alone is not a grant");
        app.fileAccess = ZS_DATEIEN_EIN;
        [app permissions];
        check(app.fileSwitch.state == NSControlStateValueOn && [app.fileStatus.stringValue isEqualToString:@"Ein"], @"Confirmed standard-folder access");
        app.fileAccess = ZS_DATEIEN_AUS;
        [app permissions];
        check(app.fileSwitch.state == NSControlStateValueOff && [app.fileStatus.stringValue isEqualToString:@"Aus"], @"Denied standard-folder access");

        app.settingsUnavailable = YES;
        NSUInteger before = app.openedURLs.count;
        [app dateien:app.fileSwitch];
        check(app.openedURLs.count == before + 2, @"Legacy settings URL fallback");
        check([app.permissionHint.stringValue containsString:@"Datenschutz & Sicherheit"], @"Visible manual fallback if Settings cannot open");
        check(!app.waitingForFileSettings, @"Failed settings launch does not suspend file checks");

        for (NSView *view in app.window.contentView.subviews) {
            check(NSContainsRect(app.window.contentView.bounds, view.frame), @"Control fits window");
        }
        app.screenAllowed = YES;
        app.inputAllowed = NO;
        app.fileAccess = ZS_DATEIEN_UNBEKANNT;
        app.permissionHint.stringValue = @"Freigaben in den Systemeinstellungen ein- oder ausschalten.\nNach einer Änderung kann ein Neustart der App nötig sein.";
        [app permissions];
        app.window.appearance = [NSAppearance appearanceNamed:NSAppearanceNameAqua];
        [app.window displayIfNeeded];
        NSView *view = app.window.contentView;
        [view layoutSubtreeIfNeeded];
        NSBitmapImageRep *bitmap = [view bitmapImageRepForCachingDisplayInRect:view.bounds];
        [view cacheDisplayInRect:view.bounds toBitmapImageRep:bitmap];
        // NSWindow paints its background separately from the content view.
        // Include it in the offscreen export so black labels stay visible.
        NSImage *preview = [NSImage imageWithSize:view.bounds.size flipped:NO drawingHandler:^BOOL(NSRect rect) {
            [[NSColor colorWithCalibratedWhite:0.95 alpha:1] setFill];
            NSRectFill(rect);
            [bitmap drawInRect:rect fromRect:NSZeroRect operation:NSCompositingOperationSourceOver
                fraction:1 respectFlipped:NO hints:nil];
            return YES;
        }];
        NSBitmapImageRep *opaque = [[NSBitmapImageRep alloc] initWithData:preview.TIFFRepresentation];
        NSData *png = [opaque representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
        check(png && [png writeToFile:[NSString stringWithUTF8String:argv[1]] atomically:YES], @"Window preview saved");
        printf("%lu Cocoa UI checks passed. No agent or permission dialog started.\n", (unsigned long)checks);
    }
    return 0;
}
