#import <UIKit/UIKit.h>
#import <PhotosUI/PhotosUI.h>

@interface PSListController : UIViewController
@property (nonatomic, strong) NSMutableArray *specifiers;
- (NSMutableArray *)loadSpecifiersFromPlistName:(NSString *)name target:(id)target;
- (void)setSpecifiers:(NSMutableArray *)specifiers;
@end

@interface CWRootListController : PSListController <PHPickerViewControllerDelegate>
- (void)pickImage;
@end
