// Copyright 2026 ZOOMsoft GmbH. Licensed under Apache-2.0.
// Test the production Cocoa UI without requesting permissions or starting agents.
#define main zs_application_main
#import "Assistant.m"
#undef main

// Intercept actual permission-request APIs in this test executable. Registration
// is allowed only on the deliberate screen-enable click, never during polling.
static NSUInteger screenRequests = 0;
static NSUInteger inputRequests = 0;
static bool screenRequestAllowed = false;
bool CGRequestScreenCaptureAccess(void) { ++screenRequests; return screenRequestAllowed; }
Boolean AXIsProcessTrustedWithOptions(CFDictionaryRef options) {
    (void)options;
    ++inputRequests;
    return false;
}

@interface TestAssistant : Assistant
@property(nonatomic, assign) BOOL screenAllowed;
@property(nonatomic, assign) BOOL screenUnknown;
@property(nonatomic, assign) BOOL inputAllowed;
@property(nonatomic, assign) BOOL settingsUnavailable;
@property(nonatomic, strong) NSMutableArray<NSURL *> *openedURLs;
@property(nonatomic, assign) NSUInteger dialogs;
@end

@implementation TestAssistant
- (BOOL)screenPermission { return self.screenAllowed; }
- (BOOL)inputPermission { return self.inputAllowed; }
- (BOOL)screenPermissionKnown { return !self.screenUnknown; }
- (void)refreshScreenPermission { /* Fresh-process polling is tested separately. */ }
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
        TestAssistant *app = [[TestAssistant alloc] init];
        app.openedURLs = [NSMutableArray array];
        [app menu];
        [app buildWindow];
        [app permissions];
        [app applicationDidBecomeActive:[NSNotification notificationWithName:NSApplicationDidBecomeActiveNotification object:application]];
        check(app.openedURLs.count == 0 && screenRequests == 0 && inputRequests == 0,
              @"Launch and activation do not request consent or open Settings");
        check([app.window.title isEqualToString:@"Fernwartung | ZOOMsoft GmbH"], @"Corrected window title");
        check(app.screenSwitch.state == NSControlStateValueOff && [app.screenStatus.stringValue isEqualToString:@"Aus"], @"Screen denied");
        check(app.inputSwitch.state == NSControlStateValueOff && [app.inputStatus.stringValue isEqualToString:@"Aus"], @"Input denied");
        check([app.fileSettingsButton isKindOfClass:NSButton.class], @"File access has a Settings button instead of an unqueryable status switch");

        NSUInteger before = app.openedURLs.count;
        app.screenSwitch.state = NSControlStateValueOn;
        [app.screenSwitch sendAction:app.screenSwitch.action to:app.screenSwitch.target];
        check(screenRequests == 1, @"First screen enable requests automatic registration through macOS");
        check(app.openedURLs.count == before && app.dialogs == 0, @"Native registration has no competing Settings window or app dialog");
        check(app.screenSwitch.state == NSControlStateValueOff, @"Registration request does not claim authorization");
        app.screenSwitch.state = NSControlStateValueOn;
        [app.screenSwitch sendAction:app.screenSwitch.action to:app.screenSwitch.target];
        check(app.openedURLs.count == before + 1 && screenRequests == 1, @"Repeated screen enable opens Settings without another request");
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
        check(screenRequests == 1, @"Screen off does not request authorization");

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
        [app.fileSettingsButton sendAction:app.fileSettingsButton.action to:app.fileSettingsButton.target];
        check(app.openedURLs.count == before + 1 && [app.openedURLs.lastObject.absoluteString hasSuffix:@"?Privacy_AllFiles"],
              @"File Settings button opens Full Disk Access directly");
        check([app.permissionHint.stringValue isEqualToString:hintBeforeFiles], @"File button adds no obsolete explanation");
        check(screenRequests == 1 && inputRequests == 0 && app.dialogs == 0,
              @"Only the necessary screen registration request is used");

        app.settingsUnavailable = YES;
        before = app.openedURLs.count;
        [app.fileSettingsButton sendAction:app.fileSettingsButton.action to:app.fileSettingsButton.target];
        check(app.openedURLs.count == before + 2, @"Legacy settings URL fallback requires no extra dialog");
        check([app.permissionHint.stringValue containsString:@"Datenschutz & Sicherheit"], @"Visible manual fallback if Settings cannot open");
        check(screenRequests == 1 && inputRequests == 0 && app.dialogs == 0, @"Failed launch adds no permission dialogs");

        TestAssistant *authorized = [[TestAssistant alloc] init];
        authorized.screenAllowed = YES;
        authorized.openedURLs = [NSMutableArray array];
        [authorized buildWindow];
        authorized.screenSwitch.state = NSControlStateValueOn;
        [authorized.screenSwitch sendAction:authorized.screenSwitch.action to:authorized.screenSwitch.target];
        check(screenRequests == 1 && authorized.openedURLs.count == 1,
              @"An existing screen grant opens Settings directly after a fresh launch");

        TestAssistant *pending = [[TestAssistant alloc] init];
        pending.screenUnknown = YES;
        pending.openedURLs = [NSMutableArray array];
        [pending buildWindow];
        pending.screenSwitch.state = NSControlStateValueOn;
        [pending.screenSwitch sendAction:pending.screenSwitch.action to:pending.screenSwitch.target];
        check(screenRequests == 2 && pending.openedURLs.count == 0,
              @"Click before the first status result still requests automatic registration");
        [pending permissions];
        check(screenRequests == 2, @"Polling after registration does not repeat the request");

        TestAssistant *outdated = [[TestAssistant alloc] init];
        outdated.openedURLs = [NSMutableArray array];
        [outdated buildWindow];
        outdated.screenSwitch.state = NSControlStateValueOn;
        screenRequestAllowed = true;
        [outdated.screenSwitch sendAction:outdated.screenSwitch.action to:outdated.screenSwitch.target];
        check(screenRequests == 3 && outdated.openedURLs.count == 1,
              @"An already granted native result opens Settings despite an outdated UI status");
        screenRequestAllowed = false;

        before = app.openedURLs.count;
        app.quitting = YES;
        [app.screenSwitch sendAction:app.screenSwitch.action to:app.screenSwitch.target];
        [app.inputSwitch sendAction:app.inputSwitch.action to:app.inputSwitch.target];
        [app.fileSettingsButton sendAction:app.fileSettingsButton.action to:app.fileSettingsButton.target];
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
