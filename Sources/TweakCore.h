#ifndef TWEAKCORE_H
#define TWEAKCORE_H

#import <UIKit/UIKit.h>

#define kHistKey @"CalculatorProHistory"
#define kMaxHist 200

// ---- 共享访问器 ----
extern NSString *cpBtnID(id button);
extern double   cpCurrentValue(id model);
extern UIView  *cpFindDisplayViewInView(UIView *view);
extern UIWindow *cpMainWin(void);
extern NSString *cpTextOfView(UIView *v);

// ---- 历史管理器 ----
@interface CalculatorProManager : NSObject
+ (instancetype)shared;
@property (nonatomic, strong) NSMutableArray *history;
@property (nonatomic, strong) NSMutableString *currentExpr;
@property (nonatomic, assign) BOOL programmaticInput;
- (void)appendToken:(NSString *)t;
- (void)clearExpr;
- (void)recordResult:(NSString *)result;
- (void)setNote:(NSString *)note at:(NSInteger)idx;
- (void)removeAt:(NSInteger)idx;
- (void)clearAll;
- (void)save;
@end

// ---- 主 UI ----
@interface CalculatorProUI : NSObject
+ (void)setupInController:(id)controller;
+ (NSString *)displayString;
+ (void)toast:(NSString *)prefix;
+ (void)showHistory;
+ (void)displayLongPress:(UILongPressGestureRecognizer *)g;
@end

@interface CalculatorProHistoryVC : UITableViewController
@end

#endif
