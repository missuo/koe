#import <Cocoa/Cocoa.h>

@protocol SPOverlayPanelDelegate <NSObject>
@optional
/// Called when user selects a prompt template (by click or keyboard shortcut).
/// templateIndex is 0-based index into the prompt_templates array.
- (void)overlayPanel:(id)panel didSelectTemplateAtIndex:(NSInteger)templateIndex;
/// Called when the overlay dismisses itself (e.g. linger timer expired).
- (void)overlayPanelDidDismiss:(id)panel;
/// Called when the user clicks the subtitle bubble to use raw ASR text.
- (void)overlayPanelDidRequestRawAsrFallback:(id)panel;
@end

/// Floating status pill displayed at bottom-center of screen, above the Dock.
@interface SPOverlayPanel : NSObject

@property (nonatomic, weak) id<SPOverlayPanelDelegate> delegate;

- (instancetype)init;

/// Update displayed state.
- (void)updateState:(NSString *)state;

/// Normalized RMS level, sampled once per capture buffer.
- (void)updateMicrophoneLevel:(float)level;

/// Update interim ASR text shown during recording.
- (void)updateInterimText:(NSString *)text;

/// Update display text shown during non-recording phases.
- (void)updateDisplayText:(NSString *)text;

/// Enable clicking the main subtitle bubble to accept the raw ASR result.
- (void)setRawAsrFallbackClickEnabled:(BOOL)enabled;

/// Show a small capsule badge (e.g. "✓ Copied") at the trailing edge of the
/// pill. The badge is chrome, not transcript: it stays out of the display
/// text, so diff animations and text measurement never see it. Cleared on
/// every state change and when the overlay hides; call after updateState:.
- (void)showResultBadge:(NSString *)badgeText;

/// Dismiss the overlay after a dynamic linger period based on text length.
- (void)lingerAndDismiss;
/// Dismiss the overlay after a caller-specified linger duration (seconds).
/// Pass a non-positive value to fall back to the dynamic default behavior.
- (void)lingerAndDismissWithDuration:(NSTimeInterval)duration;

/// Dismiss the overlay immediately (with exit animation, no linger delay).
- (void)dismissToIdle;

/// Reload overlay typography and bottom position from config.yaml.
- (void)reloadAppearanceFromConfig;

/// Show a temporary on-screen preview using unsaved overlay settings.
- (void)showPreviewWithText:(NSString *)text
                   fontSize:(CGFloat)fontSize
                 fontFamily:(NSString *)fontFamily
               bottomMargin:(CGFloat)bottomMargin
          limitVisibleLines:(BOOL)limitVisibleLines
            maxVisibleLines:(NSInteger)maxVisibleLines;

/// Hide the temporary on-screen preview and restore configured appearance.
- (void)hidePreview;

/// Show template selection buttons. Templates is array of dicts with "name" and "shortcut" keys.
/// Optional "source_index" is preserved and returned to the delegate on selection.
- (void)showTemplateButtons:(NSArray<NSDictionary *> *)templates;
/// Show template buttons with a caller-specified linger duration (seconds).
/// Pass a non-positive value to use the default template linger duration.
- (void)showTemplateButtons:(NSArray<NSDictionary *> *)templates lingerDuration:(NSTimeInterval)lingerDuration;

/// Hide template buttons and return to normal display.
- (void)hideTemplateButtons;

/// Handle a number key press (1-9). Returns YES if a template was triggered.
- (BOOL)handleNumberKey:(NSInteger)number;

@end
