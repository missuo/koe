#import <Foundation/Foundation.h>

/// Delegate protocol for hotkey events
@protocol SPHotkeyMonitorDelegate <NSObject>
/// Fired immediately on trigger-down, before tap/hold classification.
- (void)hotkeyMonitorDidBeginTrigger;
/// Fired when an unconfirmed trigger is discarded (for example, a short tap
/// while configured for hold mode).
- (void)hotkeyMonitorDidCancelTrigger;
- (void)hotkeyMonitorDidDetectHoldStart;
/// Should Return be buffered while a modifier-only hold release is verified?
- (BOOL)hotkeyMonitorShouldBufferReturn;
- (void)hotkeyMonitorDidDetectHoldEnd;
- (void)hotkeyMonitorDidDetectTapStart;
- (void)hotkeyMonitorDidDetectTapEnd;
@end

typedef NS_ENUM(uint8_t, SPHotkeyMatchKind) {
    SPHotkeyMatchKindModifierOnly = 0,
    SPHotkeyMatchKindKeyDown = 1,
    /// otherMouseDown/otherMouseUp; targetKeyCode holds the zero-based
    /// CGEvent button number (3 = back, 4 = forward).
    SPHotkeyMatchKindMouseButton = 2,
};

typedef NS_ENUM(uint8_t, SPHotkeyTriggerMode) {
    SPHotkeyTriggerModeHold = 0,
    SPHotkeyTriggerModeToggle = 1,
    SPHotkeyTriggerModeDoubleTap = 2,
};

@interface SPHotkeyMonitor : NSObject

/// Threshold in milliseconds to distinguish tap from hold. Default 180ms.
@property (nonatomic, assign) NSTimeInterval holdThresholdMs;

@property (nonatomic, assign) SPHotkeyTriggerMode triggerMode;

/// Primary key code to monitor (default: 63 = Fn/Globe). For
/// SPHotkeyMatchKindMouseButton this is the CGEvent button number instead.
@property (nonatomic, assign) NSInteger targetKeyCode;

/// Alternative key code to monitor (default: 179 = Globe on newer keyboards), 0 to disable
@property (nonatomic, assign) NSInteger altKeyCode;

/// Modifier flag to check for key state (default: 0x800000 = NSEventModifierFlagFunction)
@property (nonatomic, assign) NSUInteger targetModifierFlag;

/// How the trigger hotkey should be matched.
@property (nonatomic, assign) uint8_t targetMatchKind;

/// Maximum interval from the first press to the second press in double-tap
/// mode. Defaults to the user's macOS double-click interval.
@property (nonatomic, assign) NSTimeInterval doubleTapThresholdMs;

- (instancetype)initWithDelegate:(id<SPHotkeyMonitorDelegate>)delegate;
- (void)start;
- (void)stop;

/// Temporarily suppress hotkey detection (e.g. while a menu is open).
@property (nonatomic, assign) BOOL suspended;

/// Reset the state machine to idle. Call when an external event (e.g. audio error)
/// terminates a recording session outside the normal hotkey flow.
- (void)resetToIdle;

/// Arm the state machine as a confirmed hands-free (toggle) recording. Call when
/// an external source (e.g. the status bar menu) starts a session outside the
/// hotkey flow, so the next trigger press ends that session instead of starting
/// a second one. Pair with `resetToIdle` when the same source ends the session.
- (void)markExternalToggleRecording;

/// Whether the number/Enter handler keys can actually be swallowed globally
/// right now. For modifier-only triggers this reflects the Carbon hotkey
/// capture (the tap stays listen-only for its whole life); for non-modifier
/// triggers it reflects the consuming tap.
@property (nonatomic, assign, readonly) BOOL canConsumeHandlerKeyEvents;

/// How many number shortcuts (1..limit) the capture should swallow while
/// numberKeyHandler is set. Set BEFORE assigning numberKeyHandler so digits
/// without a template are never consumed. Default 9.
@property (assign) NSInteger numberKeyCaptureLimit;

/// Optional block called when a number key (1-9) is pressed.
/// Return YES to consume the key event so it does not continue to the target app.
/// Atomic: read from the event-tap thread while set/cleared on the main thread.
@property (copy) BOOL (^numberKeyHandler)(NSInteger number);

/// Optional block called when any non-template key is pressed (any key except 1-9).
/// The key event is NOT consumed — it always passes through to the target app.
/// Used to dismiss the overlay when the user resumes typing after text insertion.
/// Atomic: read from the event-tap thread while set/cleared on the main thread.
@property (copy) void (^anyKeyDismissHandler)(void);

/// Optional block called when Return/Enter is pressed.
/// Return YES to consume the key event. Requires Carbon hotkey capture or
/// a CGEventTap that can suppress the event globally.
/// Atomic: read from the event-tap thread while set/cleared on the main thread.
@property (copy) BOOL (^enterKeyHandler)(void);

@end
