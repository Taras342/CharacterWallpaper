// CharacterWallpaper v0.0.2
// Shows a character image on the lock screen. When you unlock, the character
// animates (shrink / slide / peek) instead of just disappearing.
//
// Settings → CharacterWallpaper: pick a photo and an animation.
// The chosen image is stored at:
//   /var/jb/var/mobile/Library/CharacterWallpaper/character.png

#import <UIKit/UIKit.h>

@interface CSCoverSheetViewController : UIViewController
@end

@interface SpringBoard : UIApplication
@end

@interface SBApplication : NSObject
@end

// Window that never catches touches, so the phone stays usable.
@interface CWWindow : UIWindow
@end
@implementation CWWindow
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event { return nil; }
@end

static CWWindow *cwWindow;
static UIImageView *cwView;
static NSInteger cwMode = 0;
static NSString *const kDir = @"/var/jb/var/mobile/Library/CharacterWallpaper";
static NSString *const kNotify = @"com.egor.characterwallpaper/Reload";

static UIImage *cwImage(void) {
    NSArray *paths = @[[kDir stringByAppendingPathComponent:@"character.png"],
                       @"/var/mobile/Library/CharacterWallpaper/character.png"];
    for (NSString *p in paths) {
        UIImage *img = [UIImage imageWithContentsOfFile:p];
        if (img) return img;
    }
    return nil;
}

static NSString *cwStyle(void) {
    NSArray *paths = @[@"/var/jb/var/mobile/Library/Preferences/com.egor.characterwallpaper.plist",
                       @"/var/mobile/Library/Preferences/com.egor.characterwallpaper.plist",
                       [kDir stringByAppendingPathComponent:@"config.plist"],
                       @"/var/mobile/Library/CharacterWallpaper/config.plist"];
    for (NSString *p in paths) {
        NSDictionary *d = [NSDictionary dictionaryWithContentsOfFile:p];
        NSString *s = d[@"style"];
        if (s.length) return s;
    }
    return @"shrink";
}

// iOS 13+ does not show a UIWindow until it belongs to a window scene.
static void cwAttachScene(void) {
    if (!cwWindow || cwWindow.windowScene) return;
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
    cwWindow.windowScene = fallback;
}

static BOOL cwSetup(void) {
    if (cwView) {
        cwAttachScene();
        return YES;
    }
    UIImage *img = cwImage();
    if (!img) return NO;
    CGRect b = [UIScreen mainScreen].bounds;
    cwWindow = [[CWWindow alloc] initWithFrame:b];
    cwWindow.windowLevel = UIWindowLevelAlert + 50;
    cwWindow.backgroundColor = UIColor.clearColor;
    cwWindow.userInteractionEnabled = NO;
    cwView = [[UIImageView alloc] initWithImage:img];
    cwView.contentMode = UIViewContentModeScaleAspectFit;
    cwView.userInteractionEnabled = NO;
    [cwWindow addSubview:cwView];
    cwAttachScene();
    cwWindow.hidden = NO;
    return YES;
}

// Frame for the character. mode: 0 = lock pose, 1 = home pose
static CGRect cwFrame(NSInteger mode) {
    CGRect b = [UIScreen mainScreen].bounds;
    CGFloat aspect = cwView.image.size.height / MAX(cwView.image.size.width, 1);
    CGFloat w = b.size.width * 0.85;
    NSString *style = cwStyle();
    CGFloat x, y;
    if (mode == 1) {
        if ([style isEqualToString:@"slide"]) {
            w = b.size.width * 0.55; x = b.size.width - w * 0.7; y = b.size.height - w * aspect;
        } else if ([style isEqualToString:@"peek"]) {
            w = b.size.width * 0.7; x = (b.size.width - w) / 2; y = b.size.height - w * aspect * 0.35;
        } else {
            w = b.size.width * 0.32; x = b.size.width - w - 10; y = b.size.height - w * aspect - 90;
        }
    } else {
        x = (b.size.width - w) / 2; y = b.size.height - w * aspect;
    }
    return CGRectMake(x, y, w, w * aspect);
}

static void cwMove(NSInteger mode, BOOL animated) {
    if (!cwSetup()) return;
    cwMode = mode;
    cwWindow.hidden = NO;
    void (^change)(void) = ^{ cwView.frame = cwFrame(mode); cwView.alpha = 1; };
    if (!animated) { change(); return; }
    [UIView animateWithDuration:0.75 delay:0 usingSpringWithDamping:0.78 initialSpringVelocity:0.6
                        options:UIViewAnimationOptionBeginFromCurrentState
                     animations:change completion:nil];
}

static void cwHide(void) {
    if (!cwView) return;
    [UIView animateWithDuration:0.25 animations:^{ cwView.alpha = 0; }];
}

%hook CSCoverSheetViewController
- (void)viewWillAppear:(BOOL)animated {
    %orig;
    if (!cwSetup()) return;
    cwMode = 0;
    cwView.frame = cwFrame(0);   // lock pose
    cwView.alpha = 1;
    cwWindow.hidden = NO;
}
- (void)viewWillDisappear:(BOOL)animated {
    %orig;
    cwMove(1, YES);              // unlock: animate to home pose
}
%end

%hook SpringBoard
- (void)frontDisplayDidChange:(id)display {
    %orig;
    if (display && [display isKindOfClass:%c(SBApplication)]) {
        cwHide();                // an app is open
    } else if (cwView) {
        cwMove(1, YES);          // back on the home screen
    }
}
%end

static void cwReloadPrefs(CFNotificationCenterRef center, void *observer, CFStringRef name, const void *object, CFDictionaryRef userInfo) {
    dispatch_async(dispatch_get_main_queue(), ^{
        UIImage *img = cwImage();
        if (cwView && img) cwView.image = img;
        cwMove(cwMode, YES);
    });
}

%ctor {
    CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(), NULL, cwReloadPrefs, (__bridge CFStringRef)kNotify, NULL, CFNotificationSuspensionBehaviorDeliverImmediately);
}
