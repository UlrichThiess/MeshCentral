// Copyright 2026 ZOOMsoft GmbH. Licensed under Apache-2.0.
#import <Cocoa/Cocoa.h>
#import <ApplicationServices/ApplicationServices.h>
#import <CoreGraphics/CoreGraphics.h>
#import <dispatch/dispatch.h>
#include <signal.h>
#include <unistd.h>
#include "Dateizugriff.h"
#include "Verbindungsstatus.h"

static NSString *const Produkt = @"Fernwartung | ZOOMsoft GmbH";

@interface Assistant : NSObject <NSApplicationDelegate, NSWindowDelegate>
@property(nonatomic, strong) NSWindow *window;
@property(nonatomic, strong) NSTextField *status;
@property(nonatomic, strong) NSTextField *screenStatus;
@property(nonatomic, strong) NSTextField *inputStatus;
@property(nonatomic, strong) NSTextField *fileStatus;
@property(nonatomic, strong) NSTextField *permissionHint;
@property(nonatomic, strong) NSSwitch *screenSwitch;
@property(nonatomic, strong) NSSwitch *inputSwitch;
@property(nonatomic, strong) NSSwitch *fileSwitch;
@property(nonatomic, strong) NSButton *showAppButton;
@property(nonatomic, strong) NSButton *retryButton;
@property(nonatomic, strong) NSTask *guardian;
@property(nonatomic, strong) NSPipe *control;
@property(nonatomic, strong) NSFileHandle *reader;
@property(nonatomic, strong) NSMutableData *outputBuffer;
@property(nonatomic, strong) NSTimer *permissionsTimer;
@property(nonatomic, strong) NSMutableArray *signalSources;
@property(nonatomic, assign) BOOL quitting;
@property(nonatomic, assign) BOOL connected;
@property(nonatomic, assign) ZSDateizugriff fileAccess;
@property(nonatomic, assign) BOOL fileCheckRequested;
@property(nonatomic, assign) BOOL checkingFiles;
@property(nonatomic, assign) BOOL waitingForFileSettings;
@property(nonatomic, assign) BOOL screenRequestIssued;
@property(nonatomic, assign) BOOL inputRequestIssued;
@property(nonatomic, assign) BOOL permissionDialogVisible;
@property(nonatomic, copy) NSString *sessionError;
- (void)start;
- (void)permissions;
- (void)consume:(NSData *)bytes;
- (void)failure:(NSString *)text;
- (void)closeControl;
- (void)buildWindow;
- (BOOL)screenPermission;
- (BOOL)inputPermission;
- (void)requestScreenPermission;
- (void)requestInputPermission;
- (void)checkFiles;
- (void)showFileAccess;
- (BOOL)openSettingsURL:(NSURL *)url;
- (void)showAppInFinder:(NSURL *)url;
- (NSAlert *)privacyAlertFor:(NSString *)anchor enabling:(BOOL)enable;
- (void)presentPrivacyDialog:(NSString *)anchor enabling:(BOOL)enable completion:(void (^)(BOOL))completion;
- (void)confirmPrivacySettings:(NSString *)anchor enabling:(BOOL)enable;
@end

@implementation Assistant
- (instancetype)init {
    self = [super init];
    if (self) {
        _fileAccess = ZS_DATEIEN_UNBEKANNT;
        // Each launch requires a fresh deliberate file-switch action.
        _fileCheckRequested = NO;
    }
    return self;
}

- (NSTextField *)label:(NSString *)text x:(CGFloat)x y:(CGFloat)y width:(CGFloat)width height:(CGFloat)height {
    NSTextField *label = [NSTextField wrappingLabelWithString:text];
    label.frame = NSMakeRect(x, y, width, height);
    [self.window.contentView addSubview:label];
    return label;
}

- (NSButton *)button:(NSString *)title action:(SEL)action x:(CGFloat)x y:(CGFloat)y width:(CGFloat)width {
    NSButton *button = [NSButton buttonWithTitle:title target:self action:action];
    button.bezelStyle = NSBezelStyleRounded;
    button.frame = NSMakeRect(x, y, width, 32);
    [self.window.contentView addSubview:button];
    return button;
}

- (NSSwitch *)permissionSwitch:(NSString *)title action:(SEL)action y:(CGFloat)y labelWidth:(CGFloat)width {
    [self label:title x:28 y:y width:width height:25];
    NSSwitch *control = [[NSSwitch alloc] initWithFrame:NSMakeRect(520, y - 2, 52, 28)];
    control.target = self;
    control.action = action;
    control.accessibilityLabel = title;
    control.toolTip = @"Freigabe anfordern oder ändern. Die Systemeinstellungen öffnen Sie über die Schaltfläche im Hinweisdialog.";
    [self.window.contentView addSubview:control];
    return control;
}

- (NSTextField *)permissionStatusAt:(CGFloat)y {
    NSTextField *label = [self label:@"Prüfen" x:376 y:y width:124 height:25];
    label.alignment = NSTextAlignmentRight;
    return label;
}

- (void)menu {
    NSMenu *bar = [[NSMenu alloc] init];
    NSMenuItem *item = [[NSMenuItem alloc] init];
    NSMenu *menu = [[NSMenu alloc] initWithTitle:Produkt];
    NSMenuItem *quit = [[NSMenuItem alloc] initWithTitle:@"Fernwartung beenden"
        action:@selector(beenden:) keyEquivalent:@"q"];
    quit.target = self;
    [menu addItem:quit];
    item.submenu = menu;
    [bar addItem:item];
    NSApp.mainMenu = bar;
}

- (void)applicationDidFinishLaunching:(NSNotification *)notification {
    (void)notification;
    NSBundle *bundle = [NSBundle mainBundle];
    for (NSRunningApplication *app in [NSRunningApplication runningApplicationsWithBundleIdentifier:bundle.bundleIdentifier]) {
        if (app.processIdentifier != getpid()) {
            [app activateWithOptions:0];
            [NSApp terminate:nil];
            return;
        }
    }
    [self menu];
    [NSApp activate];
    NSString *path = bundle.bundlePath;
    if ([path hasPrefix:@"/Volumes/"] || [path containsString:@"/AppTranslocation/"]) {
        NSAlert *alert = [[NSAlert alloc] init];
        alert.messageText = Produkt;
        alert.informativeText = @"Ziehen Sie die App zuerst in „Programme“ und starten Sie sie anschließend von dort.";
        [alert addButtonWithTitle:@"Programme öffnen"];
        [alert addButtonWithTitle:@"Schließen"];
        if ([alert runModal] == NSAlertFirstButtonReturn) {
            [[NSWorkspace sharedWorkspace] openURL:[NSURL fileURLWithPath:@"/Applications" isDirectory:YES]];
        }
        [NSApp terminate:nil];
        return;
    }

    [self buildWindow];
    [self.window makeKeyAndOrderFront:nil];
    [self permissions];
    self.permissionsTimer = [NSTimer scheduledTimerWithTimeInterval:2 target:self
        selector:@selector(permissions) userInfo:nil repeats:YES];
    [[NSProcessInfo processInfo] disableAutomaticTermination:@"Fernwartung läuft"];

    self.signalSources = [NSMutableArray array];
    for (NSNumber *number in @[@(SIGTERM), @(SIGINT), @(SIGHUP)]) {
        int value = number.intValue;
        signal(value, SIG_IGN);
        dispatch_source_t source = dispatch_source_create(DISPATCH_SOURCE_TYPE_SIGNAL,
            (uintptr_t)value, 0, dispatch_get_main_queue());
        dispatch_source_set_event_handler(source, ^{ [NSApp terminate:nil]; });
        dispatch_resume(source);
        [self.signalSources addObject:source];
    }
    [self start];
}

- (void)buildWindow {
    self.window = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, 600, 464)
        styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable
        backing:NSBackingStoreBuffered defer:NO];
    self.window.title = Produkt;
    self.window.delegate = self;
    self.window.releasedWhenClosed = NO;
    self.window.restorable = NO;
    [self.window center];
    NSImageView *logo = [[NSImageView alloc] initWithFrame:NSMakeRect(28, 342, 90, 90)];
    logo.image = NSApp.applicationIconImage;
    logo.imageScaling = NSImageScaleProportionallyUpOrDown;
    [self.window.contentView addSubview:logo];
    NSTextField *title = [self label:Produkt x:140 y:390 width:438 height:35];
    title.font = [NSFont boldSystemFontOfSize:21];
    [self label:@"Die Fernwartung ist aktiv, solange dieses Fenster geöffnet ist.\nSchließen beendet die Verbindung."
        x:140 y:343 width:430 height:44];
    self.status = [self label:@"Verbindung wird aufgebaut …" x:28 y:294 width:540 height:30];
    self.status.font = [NSFont boldSystemFontOfSize:17];
    NSString *computer = [NSHost currentHost].localizedName ?: [NSProcessInfo processInfo].hostName;
    [self label:[@"Rechner: " stringByAppendingString:computer] x:28 y:266 width:540 height:22];
    self.screenSwitch = [self permissionSwitch:@"Bildschirmaufnahme" action:@selector(bildschirm:) y:212 labelWidth:340];
    self.screenStatus = [self permissionStatusAt:212];
    self.inputSwitch = [self permissionSwitch:@"Bedienung" action:@selector(bedienung:) y:168 labelWidth:340];
    self.inputStatus = [self permissionStatusAt:168];
    self.fileSwitch = [self permissionSwitch:@"Dateiübertragung" action:@selector(dateien:) y:124 labelWidth:180];
    self.showAppButton = [self button:@"App im Finder zeigen" action:@selector(appZeigen:) x:220 y:120 width:152];
    self.fileStatus = [self permissionStatusAt:124];
    self.fileSwitch.toolTip = @"Öffnet „Festplattenvollzugriff“. Die Anzeige prüft den Zugriff auf Schreibtisch, Dokumente und Downloads; weitere Ordner können eigene Freigaben benötigen.";
    self.permissionHint = [self label:@"Im Hinweisdialog „Systemeinstellungen öffnen“ wählen.\nNach einer Änderung kann ein Neustart der App nötig sein."
        x:28 y:72 width:544 height:38];
    self.permissionHint.textColor = NSColor.secondaryLabelColor;
    self.retryButton = [self button:@"Erneut verbinden" action:@selector(erneut:) x:28 y:24 width:180];
    self.retryButton.enabled = NO;
    [self button:@"Fernwartung beenden" action:@selector(beenden:) x:352 y:24 width:220];
}

- (BOOL)screenPermission { return CGPreflightScreenCaptureAccess(); }
- (BOOL)inputPermission { return AXIsProcessTrusted(); }

- (void)showPermission:(BOOL)allowed control:(NSSwitch *)control label:(NSTextField *)label {
    control.state = allowed ? NSControlStateValueOn : NSControlStateValueOff;
    label.stringValue = allowed ? @"Ein" : @"Aus";
    label.textColor = allowed ? NSColor.secondaryLabelColor : NSColor.systemOrangeColor;
}

- (void)permissions {
    if (!self.window || self.quitting) { return; }
    [self showPermission:[self screenPermission] control:self.screenSwitch label:self.screenStatus];
    [self showPermission:[self inputPermission] control:self.inputSwitch label:self.inputStatus];
    [self showFileAccess];
    if (NSApp.isActive && self.fileCheckRequested && !self.waitingForFileSettings) { [self checkFiles]; }
}

- (void)showFileAccess {
    [self showPermission:self.fileAccess == ZS_DATEIEN_EIN control:self.fileSwitch label:self.fileStatus];
    if (self.fileAccess == ZS_DATEIEN_UNBEKANNT) {
        self.fileStatus.stringValue = @"Prüfen";
        self.fileStatus.toolTip = @"Der Dateizugriff wurde noch nicht bestätigt. Öffnen Sie die Freigabe über den Schalter.";
    } else {
        self.fileStatus.toolTip = @"Zugriff auf vorhandene Standardordner: Schreibtisch, Dokumente und Downloads. Dies ist keine Zusage für alle Dateien des Macs.";
    }
}

- (void)checkFiles {
    if (self.checkingFiles || self.quitting) { return; }
    self.checkingFiles = YES;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
        @autoreleasepool {
            NSFileManager *manager = [NSFileManager defaultManager];
            NSURL *desktop = [manager URLsForDirectory:NSDesktopDirectory inDomains:NSUserDomainMask].firstObject;
            NSURL *documents = [manager URLsForDirectory:NSDocumentDirectory inDomains:NSUserDomainMask].firstObject;
            NSURL *downloads = [manager URLsForDirectory:NSDownloadsDirectory inDomains:NSUserDomainMask].firstObject;
            const char *paths[] = { desktop.fileSystemRepresentation, documents.fileSystemRepresentation,
                                   downloads.fileSystemRepresentation };
            ZSDateizugriff access = zs_dateizugriff(paths, sizeof(paths) / sizeof(paths[0]));
            dispatch_async(dispatch_get_main_queue(), ^{
                self.checkingFiles = NO;
                if (!self.quitting) { self.fileAccess = access; [self showFileAccess]; }
            });
        }
    });
}

- (void)requestScreenPermission { (void)CGRequestScreenCaptureAccess(); }

- (void)requestInputPermission {
    NSDictionary *options = @{ (__bridge NSString *)kAXTrustedCheckOptionPrompt: @YES };
    (void)AXIsProcessTrustedWithOptions((__bridge CFDictionaryRef)options);
}

- (BOOL)openSettingsURL:(NSURL *)url { return [[NSWorkspace sharedWorkspace] openURL:url]; }

- (void)openPrivacySettings:(NSString *)anchor {
    NSString *modern = [@"x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?" stringByAppendingString:anchor];
    NSString *legacy = [@"x-apple.systempreferences:com.apple.preference.security?" stringByAppendingString:anchor];
    if (![self openSettingsURL:[NSURL URLWithString:modern]] &&
        ![self openSettingsURL:[NSURL URLWithString:legacy]]) {
        self.waitingForFileSettings = NO;
        self.permissionHint.stringValue = @"Öffnen Sie die Systemeinstellungen und dort „Datenschutz & Sicherheit“, um die Freigabe zu ändern.";
    }
}

- (NSAlert *)privacyAlertFor:(NSString *)anchor enabling:(BOOL)enable {
    NSDictionary *names = @{ @"Privacy_ScreenCapture": @"Bildschirmaufnahme",
                             @"Privacy_Accessibility": @"Bedienung",
                             @"Privacy_AllFiles": @"Dateiübertragung" };
    NSString *name = names[anchor] ?: @"Freigabe";
    NSAlert *alert = [[NSAlert alloc] init];
    alert.alertStyle = NSAlertStyleInformational;
    alert.messageText = [name stringByAppendingString:enable ? @" freigeben" : @" ausschalten"];
    if (!enable) {
        alert.informativeText = @"Diese macOS-Freigabe ist noch aktiv. Schalten Sie die App in den zugehörigen Systemeinstellungen aus. Die Anzeige wird anschließend aktualisiert; möglicherweise ist ein Neustart der App nötig.";
    } else if ([anchor isEqualToString:@"Privacy_AllFiles"]) {
        alert.informativeText = @"Erlauben Sie den Zugriff auf geschützte Dateien unter „Datenschutz & Sicherheit > Festplattenvollzugriff“. Fehlt die App in der Liste, fügen Sie „Fernwartung | ZOOMsoft GmbH“ mit „+“ hinzu. „App im Finder zeigen“ markiert die laufende App.";
    } else {
        alert.informativeText = @"Erlauben Sie die Freigabe für „Fernwartung | ZOOMsoft GmbH“ unter „Datenschutz & Sicherheit“. macOS zeigt seine erste Freigabenachfrage möglicherweise nicht erneut an; hier können Sie die passende Einstellungsseite öffnen.";
    }
    [alert addButtonWithTitle:@"Systemeinstellungen öffnen"];
    [alert addButtonWithTitle:@"Abbrechen"];
    return alert;
}

- (void)presentPrivacyDialog:(NSString *)anchor enabling:(BOOL)enable completion:(void (^)(BOOL))completion {
    NSAlert *alert = [self privacyAlertFor:anchor enabling:enable];
    [alert beginSheetModalForWindow:self.window completionHandler:^(NSModalResponse response) {
        completion(response == NSAlertFirstButtonReturn);
    }];
}

- (void)confirmPrivacySettings:(NSString *)anchor enabling:(BOOL)enable {
    if (self.permissionDialogVisible || self.quitting) { return; }
    self.permissionDialogVisible = YES;
    __weak Assistant *weakSelf = self;
    [self presentPrivacyDialog:anchor enabling:enable completion:^(BOOL open) {
        Assistant *strongSelf = weakSelf;
        if (!strongSelf) { return; }
        strongSelf.permissionDialogVisible = NO;
        if (!open || strongSelf.quitting) { return; }
        if ([anchor isEqualToString:@"Privacy_AllFiles"]) {
            strongSelf.fileCheckRequested = YES;
            strongSelf.waitingForFileSettings = YES;
            strongSelf.permissionHint.stringValue = @"Fehlt die App bei „Festplattenvollzugriff“? Mit „+“ hinzufügen.\n„App im Finder zeigen“ markiert die richtige App.";
        }
        [strongSelf openPrivacySettings:anchor];
        [strongSelf permissions];
    }];
}

- (void)bildschirm:(NSSwitch *)sender {
    BOOL enable = sender.state == NSControlStateValueOn;
    [self permissions]; // The click does not grant or revoke a macOS permission.
    if (!enable) {
        if ([self screenPermission]) { [self confirmPrivacySettings:@"Privacy_ScreenCapture" enabling:NO]; }
        return;
    }
    if (![self screenPermission] && !self.screenRequestIssued) {
        self.screenRequestIssued = YES;
        self.permissionHint.stringValue = @"Im macOS-Hinweis „Systemeinstellungen öffnen“ wählen.\nKein Hinweis? Den Schalter noch einmal einschalten.";
        [self requestScreenPermission]; // macOS owns the dialog and its Settings button.
    } else {
        [self confirmPrivacySettings:@"Privacy_ScreenCapture" enabling:YES];
    }
    [self permissions];
}

- (void)bedienung:(NSSwitch *)sender {
    BOOL enable = sender.state == NSControlStateValueOn;
    [self permissions];
    if (!enable) {
        if ([self inputPermission]) { [self confirmPrivacySettings:@"Privacy_Accessibility" enabling:NO]; }
        return;
    }
    if (![self inputPermission] && !self.inputRequestIssued) {
        self.inputRequestIssued = YES;
        self.permissionHint.stringValue = @"Im macOS-Hinweis „Systemeinstellungen öffnen“ wählen.\nKein Hinweis? Den Schalter noch einmal einschalten.";
        [self requestInputPermission];
    } else {
        [self confirmPrivacySettings:@"Privacy_Accessibility" enabling:YES];
    }
    [self permissions];
}

- (void)dateien:(NSSwitch *)sender {
    BOOL enable = sender.state == NSControlStateValueOn;
    [self showFileAccess];
    if (enable || self.fileAccess == ZS_DATEIEN_EIN) {
        [self confirmPrivacySettings:@"Privacy_AllFiles" enabling:enable];
    }
}

- (void)showAppInFinder:(NSURL *)url {
    [[NSWorkspace sharedWorkspace] activateFileViewerSelectingURLs:@[url]];
}

- (void)appZeigen:(id)sender {
    (void)sender;
    [self showAppInFinder:NSBundle.mainBundle.bundleURL];
}

- (void)applicationDidBecomeActive:(NSNotification *)notification {
    (void)notification;
    self.waitingForFileSettings = NO;
    [self permissions];
}

- (void)start {
    if (self.guardian || self.quitting) { return; }
    NSBundle *bundle = [NSBundle mainBundle];
    NSError *error = nil;
    NSFileManager *manager = [NSFileManager defaultManager];
    NSURL *support = [manager URLForDirectory:NSApplicationSupportDirectory
        inDomain:NSUserDomainMask appropriateForURL:nil create:YES error:&error];
    NSURL *data = [support URLByAppendingPathComponent:bundle.bundleIdentifier isDirectory:YES];
    if (!data || ![manager createDirectoryAtURL:data withIntermediateDirectories:YES
        attributes:@{ NSFilePosixPermissions: @0700 } error:&error] ||
        ![manager setAttributes:@{ NSFilePosixPermissions: @0700 } ofItemAtPath:data.path error:&error]) {
        [self failure:@"Das persönliche Verzeichnis für die Verbindungsdaten ist nicht erreichbar."];
        return;
    }
    NSData *configuration = [NSData dataWithContentsOfURL:[bundle URLForResource:@"meshagent" withExtension:@"msh"]];
    NSURL *destination = [data URLByAppendingPathComponent:@"meshagent.msh"];
    if (!configuration || ![configuration writeToURL:destination options:NSDataWritingAtomic error:&error] ||
        ![manager setAttributes:@{ NSFilePosixPermissions: @0600 } ofItemAtPath:destination.path error:&error]) {
        [self failure:@"Die Verbindungseinstellungen konnten nicht geladen werden."];
        return;
    }
    self.outputBuffer = [NSMutableData data];
    self.sessionError = nil;
    self.connected = NO;
    self.control = [NSPipe pipe];
    NSPipe *output = [NSPipe pipe];
    self.reader = output.fileHandleForReading;
    NSTask *task = [[NSTask alloc] init];
    task.executableURL = [bundle.bundleURL URLByAppendingPathComponent:@"Contents/MacOS/Sitzungswaechter"];
    NSURL *agent = [bundle.bundleURL URLByAppendingPathComponent:@"Contents/MacOS/meshagent"];
    task.arguments = @[[NSString stringWithFormat:@"%d", getpid()], agent.path, data.path];
    task.standardInput = self.control;
    task.standardOutput = output;
    task.standardError = output;
    task.currentDirectoryURL = data;
    __weak Assistant *weakSelf = self;
    __weak NSTask *weakTask = task;
    self.reader.readabilityHandler = ^(NSFileHandle *handle) {
        /* Read only currently available pipe data. readDataUpToLength: can wait
         * for its requested byte count while the long-lived agent keeps the pipe open.
         */
        NSData *bytes = nil;
        @try { bytes = handle.availableData; }
        @catch (NSException *exception) { (void)exception; }
        if (bytes.length == 0) { handle.readabilityHandler = nil; return; }
        dispatch_async(dispatch_get_main_queue(), ^{
            Assistant *strongSelf = weakSelf;
            if (strongSelf && strongSelf.guardian == weakTask) { [strongSelf consume:bytes]; }
        });
    };
    task.terminationHandler = ^(NSTask *finished) {
        (void)finished;
        dispatch_async(dispatch_get_main_queue(), ^{
            Assistant *strongSelf = weakSelf;
            if (!strongSelf || strongSelf.guardian != finished) { return; }
            strongSelf.reader.readabilityHandler = nil;
            [strongSelf.reader closeAndReturnError:NULL];
            strongSelf.reader = nil;
            [strongSelf closeControl];
            strongSelf.guardian = nil;
            if (strongSelf.quitting) { [NSApp replyToApplicationShouldTerminate:YES]; }
            else { [strongSelf failure:strongSelf.sessionError ?: @"Die Verbindung wurde beendet. Sie können sie erneut aufbauen."]; }
        });
    };
    self.guardian = task;
    if (![task launchAndReturnError:&error]) {
        self.reader.readabilityHandler = nil;
        [self.reader closeAndReturnError:NULL];
        [self closeControl];
        self.reader = nil;
        self.control = nil;
        self.guardian = nil;
        [self failure:@"Die Fernwartung konnte nicht gestartet werden."];
        return;
    }
    self.retryButton.enabled = NO;
    self.status.stringValue = @"Verbindung wird aufgebaut …";
    self.status.textColor = NSColor.secondaryLabelColor;
}

- (void)consume:(NSData *)bytes {
    if (self.quitting) { return; }
    [self.outputBuffer appendData:bytes];
    const unsigned char *content = self.outputBuffer.bytes;
    NSUInteger consumed = 0;
    for (NSUInteger index = 0; index < self.outputBuffer.length; ++index) {
        if (content[index] != '\n') { continue; }
        NSData *lineData = [self.outputBuffer subdataWithRange:NSMakeRange(consumed, index - consumed)];
        NSString *line = [[NSString alloc] initWithData:lineData encoding:NSUTF8StringEncoding];
        line = [line stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        consumed = index + 1;
        ZSStatus state = zs_verbindungsstatus(line.UTF8String);
        if (state == ZS_VERBUNDEN) {
            self.connected = YES;
        } else if (state == ZS_VERBINDET) {
            self.status.stringValue = @"Verbindung wird aufgebaut …";
            self.status.textColor = NSColor.systemOrangeColor;
            self.connected = NO;
        } else if ([line hasPrefix:@"ZOOMSOFT:ERROR "]) {
            self.connected = NO;
            self.sessionError = [line substringFromIndex:15];
            [self failure:self.sessionError];
        } else if (state == ZS_FEHLER) {
            self.status.stringValue = @"Server konnte nicht bestätigt werden";
            self.status.textColor = NSColor.systemRedColor;
            self.connected = NO;
        }
        if (self.connected) {
            self.status.stringValue = @"Mit ZOOMsoft verbunden";
            self.status.textColor = NSColor.systemGreenColor;
        }
    }
    if (consumed) { [self.outputBuffer replaceBytesInRange:NSMakeRange(0, consumed) withBytes:NULL length:0]; }
    if (self.outputBuffer.length > 65536) { [self.outputBuffer setLength:0]; }
}

- (void)failure:(NSString *)text {
    self.status.stringValue = text;
    self.status.textColor = NSColor.systemRedColor;
    self.retryButton.enabled = self.guardian == nil;
}

- (void)erneut:(id)sender { (void)sender; [self start]; }
- (void)beenden:(id)sender { (void)sender; [NSApp terminate:nil]; }

- (void)closeControl {
    NSFileHandle *writer = self.control.fileHandleForWriting;
    self.control = nil;
    [writer closeAndReturnError:NULL];
}

- (BOOL)windowShouldClose:(NSWindow *)sender {
    (void)sender;
    [NSApp terminate:nil];
    return NO;
}

- (BOOL)applicationShouldHandleReopen:(NSApplication *)sender hasVisibleWindows:(BOOL)visible {
    (void)sender; (void)visible;
    if (!self.quitting) { [self.window makeKeyAndOrderFront:nil]; }
    return YES;
}

- (NSApplicationTerminateReply)applicationShouldTerminate:(NSApplication *)sender {
    (void)sender;
    if (!self.guardian) { return NSTerminateNow; }
    if (!self.quitting) {
        self.quitting = YES;
        self.status.stringValue = @"Verbindung wird beendet …";
        self.retryButton.enabled = NO;
        [self.permissionsTimer invalidate];
        [self closeControl];
    }
    return NSTerminateLater;
}

- (void)applicationWillTerminate:(NSNotification *)notification {
    (void)notification;
    [self closeControl];
    [self.permissionsTimer invalidate];
}
@end

int main(void) {
    @autoreleasepool {
        [[NSUserDefaults standardUserDefaults] setObject:@[@"de"] forKey:@"AppleLanguages"];
        [[NSUserDefaults standardUserDefaults] setObject:@"de_DE" forKey:@"AppleLocale"];
        [[NSUserDefaults standardUserDefaults] setBool:NO forKey:@"NSQuitAlwaysKeepsWindows"];
        NSApplication *application = [NSApplication sharedApplication];
        [application setActivationPolicy:NSApplicationActivationPolicyRegular];
        __attribute__((objc_precise_lifetime)) Assistant *delegate = [[Assistant alloc] init];
        application.delegate = delegate;
        [application run];
    }
    return 0;
}
