#import "CWRootListController.h"

static NSString *const kDir = @"/var/jb/var/mobile/Library/CharacterWallpaper";
static NSString *const kNotify = @"com.egor.characterwallpaper/Reload";

@implementation CWRootListController

- (void)viewDidLoad {
    [super viewDidLoad];
    // PSListController shows only its own specifier list. Loading Root.plist
    // and storing it there is what makes the photo button and animation row appear.
    if ([[self specifiers] count] == 0) {
        NSMutableArray *loaded = [self loadSpecifiersFromPlistName:@"Root" target:self];
        if (loaded.count) [self setSpecifiers:loaded];
    }
}

- (void)pickImage {
    [self openPhotoPicker];
}

- (void)pickImage:(id)sender {
    [self openPhotoPicker];
}

- (void)openPhotoPicker {
    PHPickerConfiguration *config = [[PHPickerConfiguration alloc] init];
    config.filter = [PHPickerFilter imagesFilter];
    config.selectionLimit = 1;
    PHPickerViewController *picker = [[PHPickerViewController alloc] initWithConfiguration:config];
    picker.delegate = self;
    [self presentViewController:picker animated:YES completion:nil];
}

- (void)picker:(PHPickerViewController *)picker didFinishPicking:(NSArray<PHPickerResult *> *)results {
    [picker dismissViewControllerAnimated:YES completion:nil];
    if (!results.count) return;
    NSItemProvider *provider = results.firstObject.itemProvider;
    if (![provider canLoadObjectOfClass:[UIImage class]]) return;
    [provider loadObjectOfClass:[UIImage class] completionHandler:^(__kindof id<NSItemProviderReading> object, NSError *error) {
        if (![object isKindOfClass:[UIImage class]]) return;
        dispatch_async(dispatch_get_main_queue(), ^{
            [self saveImage:(UIImage *)object];
        });
    }];
}

- (UIImage *)scaledImage:(UIImage *)image {
    CGFloat maxSide = 1600;
    CGSize size = image.size;
    CGFloat longest = MAX(size.width, size.height);
    if (longest <= maxSide || longest < 1) return image;
    CGFloat scale = maxSide / longest;
    CGSize target = CGSizeMake(size.width * scale, size.height * scale);
    UIGraphicsBeginImageContextWithOptions(target, NO, 1);
    [image drawInRect:CGRectMake(0, 0, target.width, target.height)];
    UIImage *scaled = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return scaled ?: image;
}

- (void)saveImage:(UIImage *)image {
    NSData *png = UIImagePNGRepresentation([self scaledImage:image]);
    NSFileManager *files = [NSFileManager defaultManager];
    NSError *error = nil;
    [files createDirectoryAtPath:kDir withIntermediateDirectories:YES attributes:nil error:&error];
    NSString *path = [kDir stringByAppendingPathComponent:@"character.png"];
    BOOL ok = png && [png writeToFile:path options:NSDataWritingAtomic error:&error];
    NSString *title = ok ? @"Картинка сохранена" : @"Не удалось сохранить";
    NSString *message = ok ? @"Она появится на экране блокировки." : (error.localizedDescription ?: @"");
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:title message:message preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"Хорошо" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
    if (!ok) return;
    CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(), (__bridge CFStringRef)kNotify, NULL, NULL, YES);
}

@end
