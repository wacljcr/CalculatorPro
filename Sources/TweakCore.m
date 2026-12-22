#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <math.h>
#import "TweakCore.h"
#import "TweakPrivate.h"

NSString *cpBtnID(id button) {
    if (!button) return nil;
    NSString *bid = nil;
    if ([button respondsToSelector:@selector(accessibilityCalculatorButtonID)])
        bid = [button accessibilityCalculatorButtonID];
    if (!bid && [button respondsToSelector:@selector(currentTitle)])
        bid = [button currentTitle];
    if (!bid && [button respondsToSelector:@selector(accessibilityLabel)])
        bid = [button accessibilityLabel];
    return bid;
}

UIWindow *cpMainWin(void) {
    return [UIApplication sharedApplication].keyWindow ?: [UIApplication sharedApplication].windows.firstObject;
}

UIView *cpFindDisplayViewInView(UIView *view) {
    if (!view) return nil;
    if ([NSStringFromClass([view class]) containsString:@"DisplayView"]) return view;
    for (UIView *sv in view.subviews) {
        UIView *r = cpFindDisplayViewInView(sv);
        if (r) return r;
    }
    return nil;
}

NSString *cpTextOfView(UIView *v) {
    if (!v) return nil;
    if ([v isKindOfClass:[UILabel class]]) {
        return [(UILabel *)v text] ?: [[(UILabel *)v attributedText] string];
    }
    if ([v isKindOfClass:[UIButton class]]) return [(UIButton *)v titleForState:UIControlStateNormal];
    if ([v respondsToSelector:@selector(accessibilityStringValue)]) {
        id x = [v accessibilityStringValue];
        if ([x isKindOfClass:[NSString class]] && [(NSString *)x length]) return x;
    }
    if ([v respondsToSelector:@selector(accessibilityValue)]) {
        id x = [v accessibilityValue];
        if ([x isKindOfClass:[NSString class]] && [(NSString *)x length]) return x;
    }
    if ([v respondsToSelector:@selector(accessibilityLabel)]) {
        id x = [v accessibilityLabel];
        if ([x isKindOfClass:[NSString class]] && [(NSString *)x length]) return x;
    }
    for (UIView *sv in v.subviews) {
        NSString *s = cpTextOfView(sv);
        if (s.length) return s;
    }
    return nil;
}

#pragma mark - model 缓存（取自 buttonPressed: 的实例，最可靠）

static id _cachedModel = nil;

void cpSetModel(id m) {
    if (m) _cachedModel = m;
}

id cpModel(void) {
    return _cachedModel;
}

// 三级解析：hook 缓存 → respondsToSelector(model) → KVC（异常吞掉）
id cpResolveModel(id controller) {
    if (_cachedModel) return _cachedModel;
    if (controller) {
        if ([controller respondsToSelector:@selector(model)]) {
            id m = [controller model];
            if (m) { _cachedModel = m; return m; }
        }
        if ([controller respondsToSelector:@selector(calculatorModel)]) {
            id m = [controller calculatorModel];
            if (m) { _cachedModel = m; return m; }
        }
        @try {
            id m = [controller valueForKey:@"model"];
            if (m) { _cachedModel = m; return m; }
        } @catch (NSException *e) {
            // 计算器 controller 没有 KVC 兼容的 model 键 —— 正常，不崩
        }
    }
    return nil;
}

double cpCurrentValue(id model) {
    id m = model ?: cpModel();
    id dv = nil;
    if (m && [m respondsToSelector:@selector(displayValue)])
        dv = [m displayValue];
    if (!dv && m) {
        @try { dv = [m valueForKey:@"displayValue"]; }
        @catch (NSException *e) { dv = nil; }
    }
    if (dv && [dv respondsToSelector:@selector(doubleValue)])
        return [dv doubleValue];
    if (dv && [dv respondsToSelector:@selector(stringValue)])
        return [[dv stringValue] doubleValue];
    NSString *s = [CalculatorProUI displayString];
    if (s.length) {
        NSString *clean = [s stringByReplacingOccurrencesOfString:@"," withString:@""];
        return [clean doubleValue];
    }
    return NAN;
}

@implementation CalculatorProManager
+ (instancetype)shared {
    static CalculatorProManager *s = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ s = [CalculatorProManager new]; });
    return s;
}
- (instancetype)init {
    self = [super init];
    if (self) {
        _history = [NSMutableArray array];
        _currentExpr = [NSMutableString string];
        NSArray *saved = [[NSUserDefaults standardUserDefaults] arrayForKey:kHistKey];
        if (saved) [_history addObjectsFromArray:saved];
    }
    return self;
}
- (void)appendToken:(NSString *)t {
    if (!t.length) return;
    NSString *u = [t uppercaseString];
    if ([u isEqualToString:@"AC"] || [u isEqualToString:@"C"] || [u isEqualToString:@"CLEAR"] ||
        [u isEqualToString:@"ALL CLEAR"] || [u isEqualToString:@"全部清除"] || [u isEqualToString:@"清除"]) {
        [self clearExpr];
        return;
    }
    if ([u isEqualToString:@"+/-"] || [u isEqualToString:@"SIGN"] || [u isEqualToString:@"±"]) {
        if (_currentExpr.length) [_currentExpr insertString:@"-" atIndex:0];
        return;
    }
    if ([u isEqualToString:@"="] || [u isEqualToString:@"EQUALS"] || [u isEqualToString:@"等于"]) return;
    [_currentExpr appendString:t];
    if (_currentExpr.length > 256) [_currentExpr deleteCharactersInRange:NSMakeRange(0, _currentExpr.length - 256)];
}
- (void)clearExpr { [_currentExpr setString:@""]; }
- (void)recordResult:(NSString *)result {
    NSString *expr = _currentExpr.length ? [_currentExpr copy] : (result ?: @"");
    NSMutableDictionary *e = [NSMutableDictionary dictionary];
    e[@"expr"] = expr ?: @"";
    e[@"result"] = result ?: @"";
    e[@"note"] = @"";
    e[@"date"] = @([[NSDate date] timeIntervalSince1970]);
    [_history insertObject:e atIndex:0];
    if (_history.count > kMaxHist) [_history removeObjectsInRange:NSMakeRange(kMaxHist, _history.count - kMaxHist)];
    [self save];
}
- (void)setNote:(NSString *)note at:(NSInteger)idx {
    if (idx < 0 || idx >= (NSInteger)_history.count) return;
    NSMutableDictionary *e = [NSMutableDictionary dictionaryWithDictionary:_history[idx]];
    e[@"note"] = note ?: @"";
    _history[idx] = e;
    [self save];
}
- (void)removeAt:(NSInteger)idx {
    if (idx < 0 || idx >= (NSInteger)_history.count) return;
    [_history removeObjectAtIndex:idx];
    [self save];
}
- (void)clearAll { [_history removeAllObjects]; [self save]; }
- (void)save {
    [[NSUserDefaults standardUserDefaults] setObject:_history forKey:kHistKey];
    [[NSUserDefaults standardUserDefaults] synchronize];
}
@end
