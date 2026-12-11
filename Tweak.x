// CharacterWallpaper
// The picture lives inside the wallpaper view, so icons, the keyboard
// and opening apps cover it the same way they cover the wallpaper.

#import <UIKit/UIKit.h>
#import <objc/message.h>
#import <objc/runtime.h>

typedef NS_ENUM(NSInteger, CWPose) {
    CWPoseLock = 0,
    CWPoseHome = 1,
};

@interface SpringBoard : UIApplication
@end

@interface SBApplication : NSObject
@end

@interface SBLockScreenManager : NSObject
+ (instancetype)sharedInstance;
- (BOOL)isUILocked;
@end

static const void *kCWPictureKey = &kCWPictureKey;
static NSHashTable *cwHosts;
static UIImage *cwImage;
static NSTimeInterval cwImageStamp = -1;
static NSTimeInterval cwImageChecked = 0;
static BOOL cwAppOpen = NO;
static BOOL cwPlacing = NO;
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

static UIImage *cwCurrentImage(void) {
    NSTimeInterval now = [NSDate date].timeIntervalSince1970;
    if (cwImage && now - cwImageChecked < 1.0) return cwImage;
    cwImageChecked = now;
    NSString *path = cwImagePath();
    NSDate *modified = [[NSFileManager defaultManager] attributesOfItemAtPath:path error:nil][NSFileModificationDate];
    NSTimeInterval stamp = modified.timeIntervalSince1970;
    if (cwImage && stamp == cwImageStamp) return cwImage;
    UIImage *image = [UIImage imageWithContentsOfFile:path];
    if (!image) return cwImage;
    cwImage = image;
    cwImageStamp = stamp;
    return cwImage;
}

static BOOL cwIsWallpaper(UIView *view) {
    if (![view isKindOfClass:[UIView class]] || view.bounds.size.width < 80 || view.bounds.size.height < 80) return NO;
    Class wallpaperClass = %c(SBFWallpaperView);
    if (wallpaperClass && [view isKindOfClass:wallpaperClass]) return YES;
    NSString *name = NSStringFromClass(object_getClass(view));
    if ([name containsString:@"Effect"] || [name containsString:@"Remote"]) return NO;
    return [name isEqualToString:@"SBFWallpaperView"]
        || [name isEqualToString:@"SBFStaticWallpaperView"]
        || [name isEqualToString:@"SBFProceduralWallpaperView"]
        || [name isEqualToString:@"SBFScrollableStaticWallpaperView"];
}

static UIImageView *cwPicture(UIView *host) {
    UIImageView *picture = objc_getAssociatedObject(host, kCWPictureKey);
    if (picture) return picture;
    picture = [[UIImageView alloc] initWithFrame:CGRectZero];
    picture.contentMode = UIViewContentModeScaleAspectFit;
    picture.userInteractionEnabled = NO;
    picture.backgroundColor = UIColor.clearColor;
    picture.autoresizingMask = UIViewAutoresizingNone;
    picture.accessibilityElementsHidden = YES;
    objc_setAssociatedObject(host, kCWPictureKey, picture, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    return picture;
}

static CGRect cwVisibleBounds(UIView *host) {
    if (!host.window) return host.bounds;
    CGRect visible = [host convertRect:host.window.bounds fromView:nil];
    visible = CGRectIntersection(visible, host.bounds);
    if (CGRectIsNull(visible) || visible.size.width < 80 || visible.size.height < 80) return host.bounds;
    return visible;
}

static NSInteger cwVariant(UIView *host) {
    SEL selector = @selector(variant);
    if ([host respondsToSelector:selector]) {
        return (NSInteger)((long long (*)(id, SEL))objc_msgSend)(host, selector);
    }
    return cwPhoneIsLocked() ? 0 : 1;
}

static CGRect cwFrameForPose(CWPose pose, UIImage *image, CGRect screen) {
    CGFloat aspect = image.size.height / MAX(image.size.width, 1);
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

    CGFloat x = screen.origin.x + (screen.size.width - width) / 2.0;
    CGFloat y = screen.origin.y + screen.size.height - bottomGap - height;
    if (placement == 1 && [style isEqualToString:@"slide"]) x = screen.origin.x + screen.size.width - width * 0.46;
    else if (placement == 1) x = screen.origin.x + screen.size.width - width - 12;
    else if (placement == 2) y = screen.origin.y + screen.size.height - height * 0.32;
    return CGRectIntegral(CGRectMake(x, y, width, height));
}

static void cwPlace(UIView *host, BOOL animated) {
    if (cwPlacing || !cwIsWallpaper(host)) return;
    cwPlacing = YES;
    if (![cwHosts containsObject:host]) [cwHosts addObject:host];

    UIImage *image = cwCurrentImage();
    UIImageView *picture = cwPicture(host);
    if (!image) {
        picture.hidden = YES;
        cwPlacing = NO;
        return;
    }

    picture.image = image;
    if (picture.superview != host) [host addSubview:picture];
    if (host.subviews.lastObject != picture) [host bringSubviewToFront:picture];

    CWPose pose = cwVariant(host) == 0 ? CWPoseLock : CWPoseHome;
    CGRect target = cwFrameForPose(pose, image, cwVisibleBounds(host));
    BOOL show = !cwAppOpen || cwPhoneIsLocked();
    if (!show) {
        picture.alpha = 0;
        picture.hidden = YES;
        picture.frame = target;
        cwPlacing = NO;
        return;
    }

    picture.hidden = NO;
    if (!animated || CGRectEqualToRect(picture.frame, target)) {
        picture.frame = target;
        picture.alpha = 1;
        cwPlacing = NO;
        return;
    }

    [UIView animateWithDuration:0.7
                          delay:0
         usingSpringWithDamping:0.82
          initialSpringVelocity:0.4
                        options:UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction
                     animations:^{
                         picture.frame = target;
                         picture.alpha = 1;
                     }
                     completion:nil];
    cwPlacing = NO;
}

static void cwScan(UIView *view) {
    if (cwIsWallpaper(view)) cwPlace(view, NO);
    NSArray *subviews = [view.subviews copy];
    for (UIView *subview in subviews) cwScan(subview);
}

static void cwRefresh(BOOL animated) {
    Class controllerClass = %c(SBWallpaperController);
    id controller = [controllerClass respondsToSelector:@selector(sharedInstance)] ? [controllerClass sharedInstance] : nil;
    SEL variantSelector = @selector(wallpaperViewForVariant:);
    if (controller && [controller respondsToSelector:variantSelector]) {
        for (long long variant = 0; variant <= 1; variant++) {
            UIView *view = ((UIView *(*)(id, SEL, long long))objc_msgSend)(controller, variantSelector, variant);
            if ([view isKindOfClass:[UIView class]]) cwScan(view);
        }
    }

    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (![scene isKindOfClass:[UIWindowScene class]]) continue;
        for (UIWindow *window in ((UIWindowScene *)scene).windows) cwScan(window);
    }
    for (UIView *host in cwHosts.allObjects) cwPlace(host, animated);
}

static void cwPrefsChanged(CFNotificationCenterRef center, void *observer, CFStringRef name, const void *object, CFDictionaryRef userInfo) {
    dispatch_async(dispatch_get_main_queue(), ^{
        cwImage = nil;
        cwImageStamp = -1;
        cwImageChecked = 0;
        cwRefresh(YES);
    });
}

%hook SBFWallpaperView
- (void)didMoveToWindow {
    %orig;
    cwPlace((UIView *)self, NO);
}
- (void)layoutSubviews {
    %orig;
    cwPlace((UIView *)self, NO);
}
%end

%hook SBLockScreenManager
- (void)lockUIFromSource:(int)source withOptions:(id)options {
    %orig;
    dispatch_async(dispatch_get_main_queue(), ^{
        cwAppOpen = NO;
        cwRefresh(NO);
    });
}
- (BOOL)unlockUIFromSource:(int)source withOptions:(id)options {
    BOOL unlocked = %orig;
    dispatch_async(dispatch_get_main_queue(), ^{
        cwRefresh(YES);
    });
    return unlocked;
}
%end

%hook SpringBoard
- (void)applicationDidFinishLaunching:(id)application {
    %orig;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        cwRefresh(NO);
    });
}
- (void)frontDisplayDidChange:(id)display {
    %orig;
    cwAppOpen = display && [display isKindOfClass:%c(SBApplication)];
    cwRefresh(cwAppOpen ? NO : YES);
}
%end

%ctor {
    cwHosts = [NSHashTable weakObjectsHashTable];
    CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(), NULL, cwPrefsChanged, (__bridge CFStringRef)kNotify, NULL, CFNotificationSuspensionBehaviorDeliverImmediately);
}
