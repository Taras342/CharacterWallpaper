// CharacterWallpaper
// A character on the lock screen that eases into a smaller home-screen pose.
// Picture and pose come from Settings → Персонаж.

#import <UIKit/UIKit.h>

typedef NS_ENUM(NSInteger, CWPose) {
    CWPoseLock = 0,
    CWPoseHome = 1,
    CWPoseHidden = 2,
};

@interface CSCoverSheetViewController : UIViewController
@end

@interface SpringBoard : UIApplication
@end

@interface SBApplication : NSObject
@end

@interface SBLockScreenManager : NSObject
+ (instancetype)sharedInstance;
- (BOOL)isUILocked;
@end

@interface CWWindow : UIWindow
@end

@implementation CWWindow
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    return nil;
}
@end

static CWWindow *cwWindow;
static UIImageView *cwView;
static __weak UIView *cwLockView;
static CWPose cwPose = CWPoseLock;
static NSTimeInterval cwImageStamp = -1;
static NSInteger cwSceneTries = 0;
static BOOL cwKeeping = NO;
static NSString *const kImageDir = @"/var/jb/var/mobile/Library/CharacterWallpaper";
static NSString *const kNotify = @"com.egor.characterwallpaper/Reload";

static NSString *cwImagePath(void) {
    NSArray *paths = @[[kImageDir stringByAppendingPathComponent:@"character.png"],
                       @"/var/mobile/Library/CharacterWallpaper/character.png"];
    NSFileManager *files = [NSFileManager defaultManager];
    for (NSString *path in paths) {
        if ([files fileExistsAtPath:path]) return path;
    }
    return paths.firstObject;
}

static NSString *cwStyle(void) {
    NSArray *paths = @[@"/var/jb/var/mobile/Library/Preferences/com.egor.characterwallpaper.plist",
                       @"/var/mobile/Library/Preferences/com.egor.characterwallpaper.plist",
                       [kImageDir stringByAppendingPathComponent:@"config.plist"],
                       @"/var/mobile/Library/CharacterWallpaper/config.plist"];
    for (NSString *path in paths) {
        NSString *style = [NSDictionary dictionaryWithContentsOfFile:path][@"style"];
        if (style.length) return style;
    }
    return @"shrink";
}

static BOOL cwPhoneIsLocked(void) {
    SBLockScreenManager *manager = [%c(SBLockScreenManager) sharedInstance];
    return [manager respondsToSelector:@selector(isUILocked)] && [manager isUILocked];
}

static void cwAttachScene(void);
static void cwRaiseWindow(void);

static BOOL cwPrepare(void) {
    NSString *path = cwImagePath();
    NSDate *modified = [[NSFileManager defaultManager] attributesOfItemAtPath:path error:nil][NSFileModificationDate];
    NSTimeInterval stamp = modified.timeIntervalSince1970;
    UIImage *image = nil;
    if (!cwView.image || stamp != cwImageStamp) {
        image = [UIImage imageWithContentsOfFile:path];
        if (image) cwImageStamp = stamp;
    }
    if (!image && !cwView.image) return NO;

    if (!cwWindow) {
        CGRect bounds = UIScreen.mainScreen.bounds;
        cwWindow = [[CWWindow alloc] initWithFrame:bounds];
        cwWindow.windowLevel = UIWindowLevelAlert;
        cwWindow.backgroundColor = UIColor.clearColor;
        cwWindow.userInteractionEnabled = NO;
        cwWindow.hidden = NO;
        cwView = [[UIImageView alloc] initWithFrame:bounds];
        cwView.contentMode = UIViewContentModeScaleAspectFit;
        cwView.userInteractionEnabled = NO;
        cwView.autoresizingMask = UIViewAutoresizingNone;
        [cwWindow addSubview:cwView];
    }
    if (image) cwView.image = image;
    cwAttachScene();
    return cwView.image != nil;
}

// Fits the picture inside a box. A tall photo used to keep 85% of the screen
// width and run off the top, so it looked huge or seemed missing.
static CGRect cwFrameForPose(CWPose pose, CGRect screen) {
    CGFloat aspect = cwView.image.size.height / MAX(cwView.image.size.width, 1);
    NSString *style = cwStyle();
    CGFloat widthFraction = 0.50;
    CGFloat heightFraction = 0.36;
    CGFloat bottomGap = screen.size.height * 0.18;
    NSInteger placement = 0;

    if (pose == CWPoseHome) {
        if ([style isEqualToString:@"slide"]) {
            widthFraction = 0.40;
            heightFraction = 0.32;
            bottomGap = 20;
            placement = 1;
        } else if ([style isEqualToString:@"peek"]) {
            widthFraction = 0.44;
            heightFraction = 0.30;
            placement = 2;
        } else {
            widthFraction = 0.24;
            heightFraction = 0.18;
            bottomGap = 88;
            placement = 1;
        }
    }

    CGFloat width = screen.size.width * widthFraction;
    CGFloat height = width * aspect;
    CGFloat maxHeight = screen.size.height * heightFraction;
    if (height > maxHeight) {
        height = maxHeight;
        width = height / MAX(aspect, 0.01);
    }

    CGFloat x = (screen.size.width - width) / 2.0;
    CGFloat y = screen.size.height - bottomGap - height;
    if (placement == 1 && [style isEqualToString:@"slide"]) x = screen.size.width - width * 0.46;
    else if (placement == 1) x = screen.size.width - width - 12;
    else if (placement == 2) y = screen.size.height - height * 0.32;
    return CGRectIntegral(CGRectMake(x, y, width, height));
}

static void cwApply(CWPose pose, BOOL animated) {
    if (!cwPrepare()) return;
    UIView *host = cwWindow;
    if (pose == CWPoseLock && cwLockView) host = cwLockView;
    cwPose = pose;
    if (host == cwWindow) {
        cwRaiseWindow();
        cwWindow.hidden = NO;
    }
    CGRect target = cwFrameForPose(pose == CWPoseHidden ? CWPoseHome : pose, host.bounds);
    CGFloat alpha = pose == CWPoseHidden ? 0 : 1;
    if (cwView.superview != host) {
        CGRect start = target;
        if (cwView.superview) {
            CGRect onScreen = [cwView.superview convertRect:cwView.frame toView:nil];
            start = [host convertRect:onScreen fromView:nil];
        }
        [host addSubview:cwView];
        cwView.frame = start;
    }
    void (^changes)(void) = ^{
        cwView.frame = target;
        cwView.alpha = alpha;
    };
    if (!animated) {
        changes();
        return;
    }
    [UIView animateWithDuration:0.7
                          delay:0
         usingSpringWithDamping:0.82
          initialSpringVelocity:0.4
                        options:UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction
                     animations:changes
                     completion:nil];
}

static void cwAttachScene(void) {
    if (!cwWindow || cwWindow.windowScene) {
        cwSceneTries = 0;
        return;
    }
    UIWindowScene *fallback = nil;
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (![scene isKindOfClass:[UIWindowScene class]]) continue;
        UIWindowScene *windowScene = (UIWindowScene *)scene;
        if (!fallback) fallback = windowScene;
        if (scene.activationState == UISceneActivationStateForegroundActive) {
            cwWindow.windowScene = windowScene;
            return;
        }
    }
    if (fallback) {
        cwWindow.windowScene = fallback;
        return;
    }
    if (cwSceneTries >= 8) return;
    cwSceneTries++;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.35 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        cwAttachScene();
        if (cwView.image) cwApply(cwPose, NO);
    });
}

static void cwRaiseWindow(void) {
    if (!cwWindow) return;
    CGFloat level = UIWindowLevelAlert;
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (![scene isKindOfClass:[UIWindowScene class]]) continue;
        for (UIWindow *window in ((UIWindowScene *)scene).windows) {
            if (window != cwWindow && window.windowLevel > level) level = window.windowLevel;
        }
    }
    cwWindow.windowLevel = level + 2;
}

static void cwKeeper(void) {
    UIView *host = cwLockView;
    if (!host.window) {
        cwKeeping = NO;
        return;
    }
    // The lock screen rebuilds itself about a second after wake and covers
    // anything that was added once. Put the picture back on top while it is up.
    if (cwPose != CWPoseLock || cwView.superview != host || cwView.alpha < 0.95) cwApply(CWPoseLock, NO);
    else [host bringSubviewToFront:cwView];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        cwKeeper();
    });
}

static void cwWatchLockScreen(void) {
    if (cwKeeping) return;
    cwKeeping = YES;
    cwKeeper();
}

static void cwShowForCurrentScreen(BOOL animated) {
    if (cwLockView.window || cwPhoneIsLocked()) cwApply(CWPoseLock, animated);
    else cwApply(CWPoseHome, animated);
}

static void cwPrefsChanged(CFNotificationCenterRef center, void *observer, CFStringRef name, const void *object, CFDictionaryRef userInfo) {
    dispatch_async(dispatch_get_main_queue(), ^{
        cwImageStamp = -1;
        cwShowForCurrentScreen(YES);
    });
}

%hook CSCoverSheetViewController
- (void)viewDidAppear:(BOOL)animated {
    %orig;
    cwLockView = self.view;
    cwApply(CWPoseLock, NO);
    cwWatchLockScreen();
}
- (void)viewDidDisappear:(BOOL)animated {
    %orig;
    if (self.view.window) return;
    if (!cwPhoneIsLocked()) cwApply(CWPoseHome, YES);
}
%end

%hook SBLockScreenManager
- (void)lockUIFromSource:(int)source withOptions:(id)options {
    %orig;
    dispatch_async(dispatch_get_main_queue(), ^{
        cwApply(CWPoseLock, NO);
    });
}
- (BOOL)unlockUIFromSource:(int)source withOptions:(id)options {
    BOOL unlocked = %orig;
    dispatch_async(dispatch_get_main_queue(), ^{
        if (!cwLockView.window) cwApply(CWPoseHome, YES);
    });
    return unlocked;
}
%end

%hook SpringBoard
- (void)applicationDidFinishLaunching:(id)application {
    %orig;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        cwShowForCurrentScreen(NO);
    });
}
- (void)frontDisplayDidChange:(id)display {
    %orig;
    if (display && [display isKindOfClass:%c(SBApplication)]) cwApply(CWPoseHidden, YES);
    else if (!cwLockView.window) cwApply(CWPoseHome, YES);
}
%end

%ctor {
    CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(), NULL, cwPrefsChanged, (__bridge CFStringRef)kNotify, NULL, CFNotificationSuspensionBehaviorDeliverImmediately);
}
