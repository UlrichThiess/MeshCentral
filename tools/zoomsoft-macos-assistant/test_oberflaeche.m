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
@property(nonatomic, assign) NSUInteger fileChecks;
@property(nonatomic, assign) NSUInteger dialogs;
@end

@implementation TestAssistant
- (BOOL)screenPermission { return self.screenAllowed; }
- (BOOL)inputPermission { return self.inputAllowed; }
- (void)requestScreenPermission { ++self.screenRequests; }
- (void)requestInputPermission { ++self.inputRequests; }
- (void)checkFiles { ++self.fileChecks; }
- (void)presentPrivacyDialog:(NSString *)anchor enabling:(BOOL)enable completion:(void (^)(BOOL))completion {
    (void)anchor; (void)enable; (void)completion;
    ++self.dialogs;
}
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
        NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
        NSDictionary *arguments = [defaults volatileDomainForName:NSArgumentDomain];
        NSMutableDictionary *legacy = [arguments mutableCopy];
        legacy[@"ZOOMsoftStandardordnerPruefen"] = @YES;
        [defaults setVolatileDomain:legacy forName:NSArgumentDomain];
        TestAssistant *app = [[TestAssistant alloc] init];
        [defaults setVolatileDomain:arguments forName:NSArgumentDomain];
        check(!app.fileCheckRequested, @"Legacy saved preference cannot request file access on launch");
        app.openedURLs = [NSMutableArray array];
        [app menu];
        [app buildWindow];
        [app permissions];
        [app applicationDidBecomeActive:[NSNotification notificationWithName:NSApplicationDidBecomeActiveNotification object:application]];
        check(app.openedURLs.count == 0 && app.screenRequests == 0 && app.inputRequests == 0 && app.fileChecks == 0,
              @"Launch and activation do not request consent or open Settings");
        check([app.window.title isEqualToString:@"Fernwartung | ZOOMsoft GmbH"], @"Corrected window title");
        check(app.screenSwitch.state == NSControlStateValueOff && [app.screenStatus.stringValue isEqualToString:@"Aus"], @"Screen denied");
        check(app.inputSwitch.state == NSControlStateValueOff && [app.inputStatus.stringValue isEqualToString:@"Aus"], @"Input denied");
        check(app.fileSwitch.state == NSControlStateValueOff && [app.fileStatus.stringValue isEqualToString:@"Prüfen"], @"Unknown file access is not a grant");

        NSUInteger before = app.openedURLs.count;
        app.screenSwitch.state = NSControlStateValueOn;
        [app.screenSwitch sendAction:app.screenSwitch.action to:app.screenSwitch.target];
        check(app.screenRequests == 1, @"First screen enable registers the missing app through macOS");
        check(app.openedURLs.count == before && app.dialogs == 0, @"Native registration request has no competing Settings or app dialog");
        check(app.screenSwitch.state == NSControlStateValueOff, @"Registration request does not claim authorization");
        app.screenSwitch.state = NSControlStateValueOn;
        [app.screenSwitch sendAction:app.screenSwitch.action to:app.screenSwitch.target];
        check(app.openedURLs.count == before + 1 && app.screenRequests == 1, @"Repeated screen enable opens Settings without repeating registration");
        check([app.openedURLs.lastObject.absoluteString hasSuffix:@"?Privacy_ScreenCapture"], @"Screen settings route");
        check(app.screenSwitch.state == NSControlStateValueOff, @"Opening Settings does not claim a screen grant");
        app.screenAllowed = YES;
        [app permissions];
        check(app.screenSwitch.state == NSControlStateValueOn, @"Screen grant refresh");
        before = app.openedURLs.count;
        app.screenSwitch.state = NSControlStateValueOff;
        [app.screenSwitch sendAction:app.screenSwitch.action to:app.screenSwitch.target];
        check(app.openedURLs.count == before + 1 && [app.openedURLs.lastObject.absoluteString hasSuffix:@"?Privacy_ScreenCapture"],
              @"Screen off immediately opens the same Settings page");
        check(app.screenSwitch.state == NSControlStateValueOn, @"Screen grant remains honest until revoked in macOS");
        check(app.screenRequests == 1, @"Screen off does not request new authorization");

        before = app.openedURLs.count;
        app.inputSwitch.state = NSControlStateValueOn;
        [app.inputSwitch sendAction:app.inputSwitch.action to:app.inputSwitch.target];
        check(app.openedURLs.count == before + 1 && [app.openedURLs.lastObject.absoluteString hasSuffix:@"?Privacy_Accessibility"],
              @"Input on immediately opens Accessibility settings");
        check(app.inputSwitch.state == NSControlStateValueOff, @"Opening Settings does not claim an input grant");
        app.inputAllowed = YES;
        [app permissions];
        before = app.openedURLs.count;
        app.inputSwitch.state = NSControlStateValueOff;
        [app.inputSwitch sendAction:app.inputSwitch.action to:app.inputSwitch.target];
        check(app.openedURLs.count == before + 1 && [app.openedURLs.lastObject.absoluteString hasSuffix:@"?Privacy_Accessibility"],
              @"Input off immediately opens the same Settings page");
        check(app.inputSwitch.state == NSControlStateValueOn, @"Input grant remains honest until revoked in macOS");

        before = app.openedURLs.count;
        NSString *hintBeforeFiles = app.permissionHint.stringValue;
        app.fileSwitch.state = NSControlStateValueOn;
        [app.fileSwitch sendAction:app.fileSwitch.action to:app.fileSwitch.target];
        check(app.openedURLs.count == before + 1 && [app.openedURLs.lastObject.absoluteString hasSuffix:@"?Privacy_AllFiles"],
              @"File on immediately opens Full Disk Access settings");
        check(app.fileCheckRequested && app.waitingForFileSettings, @"File check follows deliberate user action");
        check(app.fileSwitch.state == NSControlStateValueOff, @"Opening file settings alone is not a grant");
        check([app.permissionHint.stringValue isEqualToString:hintBeforeFiles], @"File toggle adds no obsolete explanation");
        app.fileAccess = ZS_DATEIEN_EIN;
        [app permissions];
        before = app.openedURLs.count;
        app.fileSwitch.state = NSControlStateValueOff;
        [app.fileSwitch sendAction:app.fileSwitch.action to:app.fileSwitch.target];
        check(app.openedURLs.count == before + 1 && [app.openedURLs.lastObject.absoluteString hasSuffix:@"?Privacy_AllFiles"],
              @"File off immediately opens the same Settings page");
        check(app.fileSwitch.state == NSControlStateValueOn, @"File off does not falsely revoke the grant");
        check(app.screenRequests == 1 && app.inputRequests == 0 && app.dialogs == 0,
              @"Only the necessary screen registration request is used");

        app.fileAccess = ZS_DATEIEN_AUS;
        [app permissions];
        check(app.fileSwitch.state == NSControlStateValueOff && [app.fileStatus.stringValue isEqualToString:@"Aus"], @"Denied standard-folder access");
        app.settingsUnavailable = YES;
        before = app.openedURLs.count;
        app.fileSwitch.state = NSControlStateValueOn;
        [app.fileSwitch sendAction:app.fileSwitch.action to:app.fileSwitch.target];
        check(app.openedURLs.count == before + 2, @"Legacy settings URL fallback requires no extra dialog");
        check([app.permissionHint.stringValue containsString:@"Datenschutz & Sicherheit"], @"Visible manual fallback if Settings cannot open");
        check(!app.waitingForFileSettings, @"Failed settings launch does not suspend file checks");
        check(app.screenRequests == 1 && app.inputRequests == 0 && app.dialogs == 0, @"Failed launch adds no permission dialogs");

        TestAssistant *authorized = [[TestAssistant alloc] init];
        authorized.screenAllowed = YES;
        authorized.openedURLs = [NSMutableArray array];
        [authorized buildWindow];
        authorized.screenSwitch.state = NSControlStateValueOn;
        [authorized.screenSwitch sendAction:authorized.screenSwitch.action to:authorized.screenSwitch.target];
        check(authorized.screenRequests == 0 && authorized.openedURLs.count == 1,
              @"An existing screen grant opens Settings directly after a fresh launch");

        before = app.openedURLs.count;
        app.quitting = YES;
        [app.screenSwitch sendAction:app.screenSwitch.action to:app.screenSwitch.target];
        [app.inputSwitch sendAction:app.inputSwitch.action to:app.inputSwitch.target];
        [app.fileSwitch sendAction:app.fileSwitch.action to:app.fileSwitch.target];
        check(app.openedURLs.count == before, @"Terminating app cannot open Settings");
        app.quitting = NO;

        for (NSView *view in app.window.contentView.subviews) {
            check(NSContainsRect(app.window.contentView.bounds, view.frame), @"Control fits window");
            if ([view isKindOfClass:NSButton.class]) {
                check(![((NSButton *)view).title containsString:@"Finder"], @"Obsolete Finder button is removed");
            }
        }
        app.screenAllowed = YES;
        app.inputAllowed = NO;
        app.fileAccess = ZS_DATEIEN_UNBEKANNT;
        app.permissionHint.stringValue = @"Freigabe direkt in den Systemeinstellungen ein- oder ausschalten.\nNach einer Änderung kann ein Neustart der App nötig sein.";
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
