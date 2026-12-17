#import <XCTest/XCTest.h>
#import <AppKit/AppKit.h>
#import <objc/runtime.h>
#import "SPHotkeyMonitor.h"
#import "../Audio/SPMicrophoneSignal.h"

@interface SPAppDelegateSessionStateTestProxy : NSObject
@property (nonatomic, copy) NSString *sessionState;
@property (nonatomic, assign) BOOL hasPendingConfigReload;
@property (nonatomic, assign) NSInteger reloadCount;
- (void)reloadConfigAndApplyHotkey;
- (void)reloadConfigAndApplyHotkeyIfSafe;
- (void)applyDeferredConfigReloadIfNeeded;
@end

static BOOL sessionStateAllowsConfigReloadForTest(NSString *state) {
    if (state.length == 0) return YES;
    return [state isEqualToString:@"idle"] ||
           [state isEqualToString:@"completed"] ||
           [state isEqualToString:@"failed"] ||
           [state isEqualToString:@"error"];
}

@implementation SPAppDelegateSessionStateTestProxy

- (void)reloadConfigAndApplyHotkey {
    self.reloadCount += 1;
}

- (void)reloadConfigAndApplyHotkeyIfSafe {
    if (!sessionStateAllowsConfigReloadForTest(self.sessionState)) {
        self.hasPendingConfigReload = YES;
        return;
    }

    self.hasPendingConfigReload = NO;
    [self reloadConfigAndApplyHotkey];
}

- (void)applyDeferredConfigReloadIfNeeded {
    if (!self.hasPendingConfigReload) return;
    if (!sessionStateAllowsConfigReloadForTest(self.sessionState)) return;

    self.hasPendingConfigReload = NO;
    [self reloadConfigAndApplyHotkey];
}

@end

@interface SPHotkeyMonitorTestDelegate : NSObject <SPHotkeyMonitorDelegate>
@property (nonatomic, assign) NSInteger holdStartCount;
@property (nonatomic, assign) NSInteger holdEndCount;
@property (nonatomic, assign) NSInteger tapStartCount;
@property (nonatomic, assign) NSInteger tapEndCount;
@property (nonatomic, assign) NSInteger triggerBeginCount;
@property (nonatomic, assign) NSInteger triggerCancelCount;
@property (nonatomic, copy) dispatch_block_t onHoldEnd;
@end

@implementation SPHotkeyMonitorTestDelegate

- (void)hotkeyMonitorDidBeginTrigger {
    self.triggerBeginCount += 1;
}

- (void)hotkeyMonitorDidCancelTrigger {
    self.triggerCancelCount += 1;
}

- (void)hotkeyMonitorDidDetectHoldStart {
    self.holdStartCount += 1;
}

- (BOOL)hotkeyMonitorShouldBufferReturn {
    return self.onHoldEnd != nil;
}

- (void)hotkeyMonitorDidDetectHoldEnd {
    self.holdEndCount += 1;
    if (self.onHoldEnd) self.onHoldEnd();
}

- (void)hotkeyMonitorDidDetectTapStart {
    self.tapStartCount += 1;
}

- (void)hotkeyMonitorDidDetectTapEnd {
    self.tapEndCount += 1;
}

@end

// Exercise the real debounce and handler handoff without registering global
// hotkeys on the machine running the tests.
@interface SPReturnTestMonitor : SPHotkeyMonitor
@end

@implementation SPReturnTestMonitor
- (void)updateCarbonKeyCaptureIfNeeded {}
- (BOOL)canConsumeHandlerKeyEvents { return YES; }
@end

@interface SPHotkeyMonitor (Tests)
- (void)handleTriggerDown;
- (void)handleTriggerUp;
- (void)holdTimerFired;
- (void)doubleTapTimerFired;
- (void)cancelDoubleTapCandidateForInterveningInput;
- (BOOL)handleNSEvent:(NSEvent *)event;
- (void)scheduleModifierRelease;
- (void)setRunning:(BOOL)running;
- (void)setTriggerDown:(BOOL)triggerDown;
- (NSUInteger)currentModifierFlags;
@end

static NSUInteger SPStubbedCurrentModifierFlags = 0;
static BOOL SPInstalledCurrentModifierFlagsStub = NO;

static NSUInteger SPCurrentModifierFlagsStub(id self, SEL _cmd) {
    return SPStubbedCurrentModifierFlags;
}

static void SPInstallCurrentModifierFlagsStub(void) {
    if (SPInstalledCurrentModifierFlagsStub) return;
    class_replaceMethod([SPHotkeyMonitor class],
                        @selector(currentModifierFlags),
                        (IMP)SPCurrentModifierFlagsStub,
                        "Q@:");
    SPInstalledCurrentModifierFlagsStub = YES;
}

@interface SPAppDelegateLogicTests : XCTestCase
@end

@implementation SPAppDelegateLogicTests

- (void)testTriggerDownBeginsAudioBeforeHoldClassification {
    SPHotkeyMonitorTestDelegate *delegate = [SPHotkeyMonitorTestDelegate new];
    SPHotkeyMonitor *monitor = [[SPHotkeyMonitor alloc] initWithDelegate:delegate];
    [monitor setRunning:YES];
    monitor.triggerMode = SPHotkeyTriggerModeHold;

    [monitor handleTriggerDown];

    XCTAssertEqual(delegate.triggerBeginCount, 1);
    XCTAssertEqual(delegate.holdStartCount, 0);
}

- (void)testIgnoredShortHoldGestureCancelsEarlyAudio {
    SPHotkeyMonitorTestDelegate *delegate = [SPHotkeyMonitorTestDelegate new];
    SPHotkeyMonitor *monitor = [[SPHotkeyMonitor alloc] initWithDelegate:delegate];
    [monitor setRunning:YES];
    monitor.triggerMode = SPHotkeyTriggerModeHold;

    [monitor handleTriggerDown];
    [monitor handleTriggerUp];

    XCTAssertEqual(delegate.triggerBeginCount, 1);
    XCTAssertEqual(delegate.triggerCancelCount, 1);
    XCTAssertEqual(delegate.holdStartCount, 0);
}

- (void)testModifierShortReleaseCancelsBeforeHoldTimerFires {
    SPHotkeyMonitorTestDelegate *delegate = [SPHotkeyMonitorTestDelegate new];
    SPHotkeyMonitor *monitor = [[SPHotkeyMonitor alloc] initWithDelegate:delegate];
    [monitor setRunning:YES];
    monitor.triggerMode = SPHotkeyTriggerModeHold;

    [monitor setTriggerDown:YES];
    [monitor handleTriggerDown];
    [monitor setTriggerDown:NO];
    [monitor scheduleModifierRelease];
    [monitor holdTimerFired];

    XCTAssertEqual(delegate.triggerCancelCount, 1);
    XCTAssertEqual(delegate.holdStartCount, 0);
}

- (void)testDefersReloadDuringActiveSession {
    SPAppDelegateSessionStateTestProxy *proxy = [SPAppDelegateSessionStateTestProxy new];
    proxy.sessionState = @"recording_hold";

    [proxy reloadConfigAndApplyHotkeyIfSafe];

    XCTAssertTrue(proxy.hasPendingConfigReload);
    XCTAssertEqual(proxy.reloadCount, 0);
}

- (void)testAppliesDeferredReloadOnceIdle {
    SPAppDelegateSessionStateTestProxy *proxy = [SPAppDelegateSessionStateTestProxy new];
    proxy.sessionState = @"recording_toggle";

    [proxy reloadConfigAndApplyHotkeyIfSafe];
    XCTAssertTrue(proxy.hasPendingConfigReload);
    XCTAssertEqual(proxy.reloadCount, 0);

    proxy.sessionState = @"idle";
    [proxy applyDeferredConfigReloadIfNeeded];

    XCTAssertFalse(proxy.hasPendingConfigReload);
    XCTAssertEqual(proxy.reloadCount, 1);
}

- (void)testIdleReloadDoesNotDefer {
    SPAppDelegateSessionStateTestProxy *proxy = [SPAppDelegateSessionStateTestProxy new];
    proxy.sessionState = @"idle";

    [proxy reloadConfigAndApplyHotkeyIfSafe];

    XCTAssertFalse(proxy.hasPendingConfigReload);
    XCTAssertEqual(proxy.reloadCount, 1);
}

- (void)testModifierReleaseDebounceDoesNotEndHoldWhileModifierStillDown {
    SPInstallCurrentModifierFlagsStub();

    SPHotkeyMonitorTestDelegate *delegate = [SPHotkeyMonitorTestDelegate new];
    SPHotkeyMonitor *monitor = [[SPHotkeyMonitor alloc] initWithDelegate:delegate];
    [monitor setRunning:YES];
    monitor.triggerMode = SPHotkeyTriggerModeHold;
    SPStubbedCurrentModifierFlags = monitor.targetModifierFlag;

    [monitor setTriggerDown:YES];
    [monitor handleTriggerDown];
    [monitor holdTimerFired];

    [monitor setTriggerDown:NO];
    [monitor scheduleModifierRelease];
    XCTAssertNil(monitor.enterKeyHandler);

    XCTestExpectation *expectation = [self expectationWithDescription:@"release verification window"];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        XCTAssertEqual(delegate.holdStartCount, 1);
        XCTAssertEqual(delegate.holdEndCount, 0);
        [expectation fulfill];
    });

    [self waitForExpectations:@[expectation] timeout:1.0];
}

- (void)testModifierReleaseDebounceIgnoresBriefFalseRelease {
    SPInstallCurrentModifierFlagsStub();

    SPHotkeyMonitorTestDelegate *delegate = [SPHotkeyMonitorTestDelegate new];
    SPHotkeyMonitor *monitor = [[SPReturnTestMonitor alloc] initWithDelegate:delegate];
    delegate.onHoldEnd = ^{ XCTFail(@"A bounced release must not end dictation"); };
    [monitor setRunning:YES];
    monitor.triggerMode = SPHotkeyTriggerModeHold;
    SPStubbedCurrentModifierFlags = 0;

    [monitor setTriggerDown:YES];
    [monitor handleTriggerDown];
    [monitor holdTimerFired];

    [monitor setTriggerDown:NO];
    [monitor scheduleModifierRelease];
    XCTAssertNotNil(monitor.enterKeyHandler);
    if (monitor.enterKeyHandler) XCTAssertTrue(monitor.enterKeyHandler());

    XCTestExpectation *expectation = [self expectationWithDescription:@"release debounce window"];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        SPStubbedCurrentModifierFlags = monitor.targetModifierFlag;
        [monitor setTriggerDown:YES];
        [monitor handleTriggerDown];
        XCTAssertNil(monitor.enterKeyHandler);
    });
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.55 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        XCTAssertEqual(delegate.holdStartCount, 1);
        XCTAssertEqual(delegate.holdEndCount, 0);
        [expectation fulfill];
    });

    [self waitForExpectations:@[expectation] timeout:1.0];
}

- (void)testModifierReleaseDebounceEndsHoldWhenReleasePersists {
    SPInstallCurrentModifierFlagsStub();

    SPHotkeyMonitorTestDelegate *delegate = [SPHotkeyMonitorTestDelegate new];
    SPHotkeyMonitor *monitor = [[SPReturnTestMonitor alloc] initWithDelegate:delegate];
    __block NSInteger accepts = 0;
    delegate.onHoldEnd = ^{
        monitor.enterKeyHandler = ^BOOL{
            accepts++;
            return YES;
        };
    };
    [monitor setRunning:YES];
    monitor.triggerMode = SPHotkeyTriggerModeHold;
    SPStubbedCurrentModifierFlags = 0;

    [monitor setTriggerDown:YES];
    [monitor handleTriggerDown];
    [monitor holdTimerFired];
    XCTAssertNil(monitor.enterKeyHandler);

    [monitor setTriggerDown:NO];
    [monitor scheduleModifierRelease];
    XCTAssertNotNil(monitor.enterKeyHandler);
    if (monitor.enterKeyHandler) {
        XCTAssertTrue(monitor.enterKeyHandler());
        XCTAssertTrue(monitor.enterKeyHandler());
    }
    XCTAssertEqual(accepts, 0);

    XCTestExpectation *expectation = [self expectationWithDescription:@"release debounce fires"];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        XCTAssertEqual(delegate.holdStartCount, 1);
        XCTAssertEqual(delegate.holdEndCount, 1);
        XCTAssertEqual(accepts, 1);
        [expectation fulfill];
    });

    [self waitForExpectations:@[expectation] timeout:1.0];
}

- (void)testModifierReleaseBufferClearsWhenUnreplacedAndPreservesSessionHandler {
    SPInstallCurrentModifierFlagsStub();

    // 1) If hold-end does not install a replacement handler, the temporary
    //    Return buffer must not remain armed.
    SPHotkeyMonitorTestDelegate *delegate = [SPHotkeyMonitorTestDelegate new];
    SPHotkeyMonitor *monitor = [[SPReturnTestMonitor alloc] initWithDelegate:delegate];
    delegate.onHoldEnd = ^{}; // truthy for hotkeyMonitorShouldBufferReturn, leaves enterKeyHandler untouched
    [monitor setRunning:YES];
    monitor.triggerMode = SPHotkeyTriggerModeHold;
    SPStubbedCurrentModifierFlags = 0;

    [monitor setTriggerDown:YES];
    [monitor handleTriggerDown];
    [monitor holdTimerFired];
    [monitor setTriggerDown:NO];
    [monitor scheduleModifierRelease];
    XCTAssertNotNil(monitor.enterKeyHandler);
    if (monitor.enterKeyHandler) XCTAssertTrue(monitor.enterKeyHandler());

    XCTestExpectation *unreplaced = [self expectationWithDescription:@"unreplaced buffer cleared"];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        XCTAssertEqual(delegate.holdEndCount, 1);
        XCTAssertNil(monitor.enterKeyHandler);
        [unreplaced fulfill];
    });
    [self waitForExpectations:@[unreplaced] timeout:1.0];

    // 2) If a real session handler replaces the buffer before resetToIdle
    //    (as happens when stopping from the status bar menu), resetToIdle must
    //    keep the real handler intact; suspending while the buffer is active
    //    must release the temporary buffer immediately.
    [monitor setTriggerDown:YES];
    [monitor handleTriggerDown];
    [monitor holdTimerFired];
    [monitor setTriggerDown:NO];
    [monitor scheduleModifierRelease];
    XCTAssertNotNil(monitor.enterKeyHandler);

    monitor.suspended = YES;
    XCTAssertNil(monitor.enterKeyHandler);
    monitor.suspended = NO;

    [monitor setTriggerDown:YES];
    [monitor handleTriggerDown];
    [monitor holdTimerFired];
    [monitor setTriggerDown:NO];
    [monitor scheduleModifierRelease];
    XCTAssertNotNil(monitor.enterKeyHandler);

    __block NSInteger sessionAccepts = 0;
    monitor.enterKeyHandler = ^BOOL{
        sessionAccepts += 1;
        return YES;
    };
    [monitor resetToIdle];
    XCTAssertNotNil(monitor.enterKeyHandler);
    if (monitor.enterKeyHandler) XCTAssertTrue(monitor.enterKeyHandler());
    XCTAssertEqual(sessionAccepts, 1);
}

- (void)testToggleModeDoesNotEnterHoldFlowAfterLongPress {
    SPHotkeyMonitorTestDelegate *delegate = [SPHotkeyMonitorTestDelegate new];
    SPHotkeyMonitor *monitor = [[SPHotkeyMonitor alloc] initWithDelegate:delegate];
    [monitor setRunning:YES];
    monitor.triggerMode = SPHotkeyTriggerModeToggle;

    [monitor setTriggerDown:YES];
    [monitor handleTriggerDown];
    [monitor holdTimerFired];

    XCTAssertEqual(delegate.holdStartCount, 0);
    XCTAssertEqual(delegate.tapStartCount, 0);

    [monitor setTriggerDown:NO];
    [monitor handleTriggerUp];

    XCTAssertEqual(delegate.holdStartCount, 0);
    XCTAssertEqual(delegate.holdEndCount, 0);
    XCTAssertEqual(delegate.tapStartCount, 1);
    XCTAssertEqual(delegate.tapEndCount, 0);
}

- (void)testDoubleTapModeWaitsForSecondTapBeforeStarting {
    SPHotkeyMonitorTestDelegate *delegate = [SPHotkeyMonitorTestDelegate new];
    SPHotkeyMonitor *monitor = [[SPHotkeyMonitor alloc] initWithDelegate:delegate];
    [monitor setRunning:YES];
    monitor.triggerMode = SPHotkeyTriggerModeDoubleTap;

    [monitor handleTriggerDown];
    [monitor handleTriggerUp];

    XCTAssertEqual(delegate.triggerBeginCount, 0);
    XCTAssertEqual(delegate.tapStartCount, 0);

    [monitor doubleTapTimerFired];
    [monitor handleTriggerDown];
    [monitor handleTriggerUp];

    XCTAssertEqual(delegate.triggerBeginCount, 0);
    XCTAssertEqual(delegate.tapStartCount, 0);
}

- (void)testDoubleTapModeStartsOnSecondTapAndStopsOnNextSingleTap {
    SPHotkeyMonitorTestDelegate *delegate = [SPHotkeyMonitorTestDelegate new];
    SPHotkeyMonitor *monitor = [[SPHotkeyMonitor alloc] initWithDelegate:delegate];
    [monitor setRunning:YES];
    monitor.triggerMode = SPHotkeyTriggerModeDoubleTap;

    [monitor handleTriggerDown];
    [monitor handleTriggerUp];
    [monitor handleTriggerDown];

    XCTAssertEqual(delegate.triggerBeginCount, 1);
    XCTAssertEqual(delegate.tapStartCount, 0);

    [monitor handleTriggerUp];

    XCTAssertEqual(delegate.tapStartCount, 1);
    XCTAssertEqual(delegate.tapEndCount, 0);

    [monitor handleTriggerDown];

    XCTAssertEqual(delegate.tapEndCount, 0);

    [monitor handleTriggerUp];

    XCTAssertEqual(delegate.tapStartCount, 1);
    XCTAssertEqual(delegate.tapEndCount, 1);
}

- (void)testDoubleTapModeDoesNotStopRecordingForCommandShortcut {
    SPHotkeyMonitorTestDelegate *delegate = [SPHotkeyMonitorTestDelegate new];
    SPHotkeyMonitor *monitor = [[SPHotkeyMonitor alloc] initWithDelegate:delegate];
    [monitor setRunning:YES];
    monitor.triggerMode = SPHotkeyTriggerModeDoubleTap;

    [monitor handleTriggerDown];
    [monitor handleTriggerUp];
    [monitor handleTriggerDown];
    [monitor handleTriggerUp];
    XCTAssertEqual(delegate.tapStartCount, 1);

    [monitor handleTriggerDown];
    NSEvent *commandC = [NSEvent keyEventWithType:NSEventTypeKeyDown
                                         location:NSZeroPoint
                                    modifierFlags:NSEventModifierFlagCommand
                                        timestamp:0
                                     windowNumber:0
                                          context:nil
                                       characters:@"c"
                      charactersIgnoringModifiers:@"c"
                                         isARepeat:NO
                                           keyCode:8];
    [monitor handleNSEvent:commandC];
    [monitor handleTriggerUp];

    XCTAssertEqual(delegate.tapEndCount, 0);

    [monitor handleTriggerDown];
    [monitor handleTriggerUp];

    XCTAssertEqual(delegate.tapEndCount, 1);
}

- (void)testDoubleTapModeCancelsCandidateWhenAnotherKeyIsPressed {
    SPHotkeyMonitorTestDelegate *delegate = [SPHotkeyMonitorTestDelegate new];
    SPHotkeyMonitor *monitor = [[SPHotkeyMonitor alloc] initWithDelegate:delegate];
    [monitor setRunning:YES];
    monitor.triggerMode = SPHotkeyTriggerModeDoubleTap;

    [monitor handleTriggerDown];
    [monitor cancelDoubleTapCandidateForInterveningInput];
    [monitor handleTriggerUp];
    [monitor handleTriggerDown];
    [monitor handleTriggerUp];

    XCTAssertEqual(delegate.triggerBeginCount, 0);
    XCTAssertEqual(delegate.triggerCancelCount, 0);
    XCTAssertEqual(delegate.tapStartCount, 0);
}

- (void)testDoubleTapModeCancelsPreCaptureIfSecondTapBecomesShortcut {
    SPHotkeyMonitorTestDelegate *delegate = [SPHotkeyMonitorTestDelegate new];
    SPHotkeyMonitor *monitor = [[SPHotkeyMonitor alloc] initWithDelegate:delegate];
    [monitor setRunning:YES];
    monitor.triggerMode = SPHotkeyTriggerModeDoubleTap;

    [monitor handleTriggerDown];
    [monitor handleTriggerUp];
    [monitor handleTriggerDown];
    [monitor cancelDoubleTapCandidateForInterveningInput];

    XCTAssertEqual(delegate.triggerBeginCount, 1);
    XCTAssertEqual(delegate.triggerCancelCount, 1);
    XCTAssertEqual(delegate.tapStartCount, 0);
}

@end

@interface SPMicrophoneSignalTests : XCTestCase
@end

@implementation SPMicrophoneSignalTests

- (void)testBluetoothColdStartWaitsThroughSilentCallbacks {
    int16_t pcm[800] = {0};
    SPMicrophoneSignal signal = {0};
    for (int i = 0; i < 32; ++i) {
        signal = SPMeasureInput(signal, pcm, 800);
        XCTAssertEqual(SPMicStageForInput(signal, kAudioDeviceTransportTypeBluetooth,
                                          480 + i * 50), SPMicPreparing);
    }
    XCTAssertEqual(signal.level, 0);
    XCTAssertEqual(SPMicStageForInput(signal, kAudioDeviceTransportTypeBluetooth, 2500),
                   SPMicNoSignal);
    // Quiet background, without waiting for a word to cross a speech threshold.
    for (int i = 0; i < 800; ++i) pcm[i] = i % 2 ? 3 : -3;
    signal = SPMeasureInput(signal, pcm, 800);
    XCTAssertFalse(signal.hasSignal);
    signal = SPMeasureInput(signal, pcm, 800);
    XCTAssertEqual(SPMicStageForInput(signal, kAudioDeviceTransportTypeBluetooth, 2700),
                   SPMicListening);
}

- (void)testWarmedBluetoothInputCanBeReadyBeforeHoldDecision {
    int16_t pcm[800];
    for (int i = 0; i < 800; ++i) pcm[i] = i % 2 ? 120 : -120;
    SPMicrophoneSignal signal = SPMeasureInput((SPMicrophoneSignal){0}, pcm, 800);
    signal = SPMeasureInput(signal, pcm, 800);
    XCTAssertEqual(SPMicStageForInput(signal, kAudioDeviceTransportTypeBluetoothLE, 175),
                   SPMicListening);
    XCTAssertEqual(SPMicStageForInput((SPMicrophoneSignal){0},
                                      kAudioDeviceTransportTypeBluetoothLE, 175), SPMicPreparing);
}

- (void)testClicksDitherAndConstantBuffersDoNotArmHeadset {
    int16_t pcm[800] = {0};
    SPMicrophoneSignal signal = {0};
    pcm[350] = INT16_MAX;
    for (int i = 0; i < 3; ++i) signal = SPMeasureInput(signal, pcm, 800);
    XCTAssertFalse(signal.hasSignal);
    for (int i = 0; i < 800; ++i) pcm[i] = i % 2 ? 1 : -1;
    for (int i = 0; i < 3; ++i) signal = SPMeasureInput(signal, pcm, 800);
    XCTAssertFalse(signal.hasSignal);
    for (int i = 0; i < 800; ++i) pcm[i] = 15;
    for (int i = 0; i < 3; ++i) signal = SPMeasureInput(signal, pcm, 800);
    XCTAssertFalse(signal.hasSignal);
}

- (void)testSignalMustBeConsecutiveAndSurvivesPauses {
    int16_t pcm[800], silence[800] = {0};
    for (int i = 0; i < 800; ++i) pcm[i] = i % 2 ? INT16_MAX : INT16_MIN;
    SPMicrophoneSignal signal = SPMeasureInput((SPMicrophoneSignal){0}, pcm, 800);
    signal = SPMeasureInput(signal, silence, 800);
    signal = SPMeasureInput(signal, pcm, 800);
    XCTAssertFalse(signal.hasSignal);
    signal = SPMeasureInput(signal, pcm, 800);
    XCTAssertEqual(signal.level, 1);
    for (int i = 0; i < 20; ++i) signal = SPMeasureInput(signal, silence, 800);
    XCTAssertLessThan(signal.level, 0.001f);
    XCTAssertEqual(SPMicStageForInput(signal, kAudioDeviceTransportTypeBluetooth, 5000),
                   SPMicListening);
}

- (void)testLocalInputsNeedOneRealBufferButNoSound {
    int16_t silence[800] = {0};
    SPMicrophoneSignal signal = SPMeasureInput((SPMicrophoneSignal){0}, NULL, 0);
    XCTAssertEqual(SPMicStageForInput(signal, kAudioDeviceTransportTypeBuiltIn, 0), SPMicPreparing);
    signal = SPMeasureInput(signal, silence, 800);
    XCTAssertEqual(SPMicStageForInput(signal, kAudioDeviceTransportTypeBuiltIn, 55), SPMicListening);
    XCTAssertEqual(SPMicStageForInput(signal, kAudioDeviceTransportTypeUSB, 55), SPMicListening);
    XCTAssertEqual(SPMicStageForInput(signal, kAudioDeviceTransportTypeUnknown, 55), SPMicPreparing);
}

@end
