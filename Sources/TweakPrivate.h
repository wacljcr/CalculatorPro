#import <UIKit/UIKit.h>
// 计算器 App 私有 selector 声明 —— 仅为让 clang 通过，运行时动态绑定，不影响 ABI
@interface NSObject (CalculatorProPrivate)
- (id)displayValue;
- (id)model;
- (double)doubleValue;
- (NSString *)formattedValue;
- (NSString *)stringValue;
- (NSString *)accessibilityStringValue;
- (NSString *)accessibilityCalculatorButtonID;
- (NSString *)currentTitle;
- (void)buttonPressed:(id)button;
@end
