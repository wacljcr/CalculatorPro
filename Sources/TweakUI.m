#import <UIKit/UIKit.h>
#import <math.h>
#import "TweakCore.h"
#import "TweakPrivate.h"

extern id  cpModel(void);
extern id  cpResolveModel(id controller);

static NSString *const kSciDefs[] = {
    @"sin", @"cos", @"tan", @"ln",
    @"log", @"√",   @"x²",  @"x³",
    @"xʸ",  @"1/x", @"eˣ",  @"10ˣ",
    @"|x|", @"n!",  @"π",   @"e",
};
static const int kSciCount = 16;

static double factorial(double x) {
    if (x < 0) return NAN;
    double n = floor(x);
    double acc = 1;
    for (int i = 2; i <= (int)n; i++) acc *= i;
    if (x != n) acc *= tgamma(x + 1) / acc;
    return acc;
}

@implementation CalculatorProUI

static UIButton *_histBtn;
static UIButton *_sciToggle;
static UIView  *_sciPanel;
static BOOL     _sciVisible;
static id       _currentModel;

+ (id)activeModel {
    id m = cpModel();
    if (m) { _currentModel = m; return m; }
    return _currentModel;
}

+ (void)setupInController:(id)controller {
    UIView *root = [controller view];
    if (!root) return;
    // 绝不对未知对象直接 valueForKey —— 用安全解析
    _currentModel = cpResolveModel(controller);

    if (!_histBtn) {
        _histBtn = [UIButton buttonWithType:UIButtonTypeSystem];
        _histBtn.frame = CGRectMake(root.bounds.size.width - 74, root.bounds.size.height - 88, 56, 56);
        [_histBtn setTitle:@"🕘" forState:UIControlStateNormal];
        _histBtn.titleLabel.font = [UIFont systemFontOfSize:26];
        _histBtn.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleTopMargin;
        [_histBtn addTarget:self action:@selector(showHistory) forControlEvents:UIControlEventTouchUpInside];
        [root addSubview:_histBtn];
    }
    if (!_sciToggle) {
        _sciToggle = [UIButton buttonWithType:UIButtonTypeSystem];
        _sciToggle.frame = CGRectMake(16, root.bounds.size.height - 88, 56, 56);
        [_sciToggle setTitle:@"ƒx" forState:UIControlStateNormal];
        _sciToggle.titleLabel.font = [UIFont boldSystemFontOfSize:22];
        _sciToggle.autoresizingMask = UIViewAutoresizingFlexibleRightMargin | UIViewAutoresizingFlexibleTopMargin;
        [_sciToggle addTarget:self action:@selector(toggleSci) forControlEvents:UIControlEventTouchUpInside];
        [root addSubview:_sciToggle];
    }
    [self attachLongPressInView:root];
    [self ensureSciPanelInView:root];
}

+ (void)attachLongPressInView:(UIView *)root {
    __block BOOL attached = NO;
    [root.subviews enumerateObjectsUsingBlock:^(UIView *sv, NSUInteger i, BOOL *stop){
        if ([NSStringFromClass([sv class]) containsString:@"DisplayView"]) {
            if (!sv.gestureRecognizers.count) {
                UILongPressGestureRecognizer *lp = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(displayLongPress:)];
                [sv addGestureRecognizer:lp];
            }
            attached = YES;
            *stop = YES;
        }
    }];
    if (!attached && root.subviews.count) {
        UIView *sv = root.subviews.firstObject;
        if (!sv.gestureRecognizers.count) {
            UILongPressGestureRecognizer *lp = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(displayLongPress:)];
            [sv addGestureRecognizer:lp];
        }
    }
}

+ (void)displayLongPress:(UILongPressGestureRecognizer *)g {
    if (g.state != UIGestureRecognizerStateBegan) return;
    NSString *s = [self displayString];
    if (s.length) {
        [UIPasteboard generalPasteboard].string = s;
        [self toast:@"已复制 "];
    }
}

+ (NSString *)displayString {
    id m = [self activeModel];
    id dv = nil;
    if (m && [m respondsToSelector:@selector(displayValue)])
        dv = [m displayValue];
    if (!dv && m) {
        @try { dv = [m valueForKey:@"displayValue"]; }
        @catch (NSException *e) { dv = nil; }
    }
    if (dv && [dv respondsToSelector:@selector(formattedValue)])
        return [dv formattedValue];
    if (dv && [dv respondsToSelector:@selector(stringValue)])
        return [dv stringValue];
    UIView *dvView = cpFindDisplayViewInView(cpMainWin().rootViewController.view);
    NSString *s = cpTextOfView(dvView);
    if (s.length) return s;
    return nil;
}

+ (void)toast:(NSString *)prefix {
    UIWindow *w = cpMainWin();
    if (!w) return;
    UILabel *l = [[UILabel alloc] initWithFrame:CGRectMake(0, 0, 200, 40)];
    l.text = [prefix stringByAppendingString:@"到剪贴板"];
    l.textAlignment = NSTextAlignmentCenter;
    l.backgroundColor = [UIColor colorWithWhite:0 alpha:0.8];
    l.textColor = [UIColor whiteColor];
    l.layer.cornerRadius = 10; l.clipsToBounds = YES;
    l.center = CGPointMake(w.bounds.size.width/2, w.bounds.size.height*0.3);
    [w addSubview:l];
    [UIView animateWithDuration:1.4 animations:^{ l.alpha = 0; } completion:^(BOOL f){ [l removeFromSuperview]; }];
}

+ (void)showHistory {
    UIWindow *w = cpMainWin();
    if (!w) return;
    UIViewController *root = w.rootViewController;
    if (!root) return;
    CalculatorProHistoryVC *vc = [CalculatorProHistoryVC new];
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:vc];
    nav.modalPresentationStyle = UIModalPresentationPageSheet;
    [root presentViewController:nav animated:YES completion:nil];
}

+ (void)ensureSciPanelInView:(UIView *)root {
    if (_sciPanel) return;
    _sciPanel = [[UIView alloc] initWithFrame:CGRectZero];
    _sciPanel.backgroundColor = [UIColor colorWithWhite:0.12 alpha:0.96];
    _sciPanel.layer.cornerRadius = 14;
    _sciPanel.clipsToBounds = YES;
    _sciPanel.hidden = YES;
    _sciPanel.autoresizingMask = UIViewAutoresizingFlexibleTopMargin | UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin;
    CGFloat btnW = 52, btnH = 44, gap = 6;
    CGFloat panelW = btnW*4 + gap*5;
    CGFloat panelH = btnH*4 + gap*5;
    _sciPanel.frame = CGRectMake((root.bounds.size.width - panelW)/2, 100, panelW, panelH);
    for (int i = 0; i < kSciCount; i++) {
        int col = i % 4, row = i / 4;
        UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
        b.frame = CGRectMake(gap + col*(btnW+gap), gap + row*(btnH+gap), btnW, btnH);
        [b setTitle:kSciDefs[i] forState:UIControlStateNormal];
        b.titleLabel.font = [UIFont systemFontOfSize:16 weight:UIFontWeightMedium];
        [b setTitleColor:[UIColor systemOrangeColor] forState:UIControlStateNormal];
        b.layer.cornerRadius = 8;
        b.backgroundColor = [UIColor colorWithWhite:0.22 alpha:1];
        b.tag = i;
        [b addTarget:self action:@selector(sciPressed:) forControlEvents:UIControlEventTouchUpInside];
        [_sciPanel addSubview:b];
    }
    [root addSubview:_sciPanel];
}

+ (void)toggleSci {
    _sciVisible = !_sciVisible;
    _sciPanel.hidden = !_sciVisible;
}

+ (void)sciPressed:(UIButton *)b {
    id m = [self activeModel];
    double v = cpCurrentValue(m);
    if (isnan(v)) v = 0;
    double r = v;
    NSString *name = kSciDefs[b.tag];
    if ([name isEqualToString:@"sin"])   r = sin(v);
    else if ([name isEqualToString:@"cos"])   r = cos(v);
    else if ([name isEqualToString:@"tan"])   r = tan(v);
    else if ([name isEqualToString:@"ln"])    r = log(v);
    else if ([name isEqualToString:@"log"])   r = log10(v);
    else if ([name isEqualToString:@"√"])     r = sqrt(v);
    else if ([name isEqualToString:@"x²"])    r = v*v;
    else if ([name isEqualToString:@"x³"])    r = v*v*v;
    else if ([name isEqualToString:@"1/x"])   r = 1.0/v;
    else if ([name isEqualToString:@"eˣ"])    r = exp(v);
    else if ([name isEqualToString:@"10ˣ"])   r = pow(10, v);
    else if ([name isEqualToString:@"|x|"])   r = fabs(v);
    else if ([name isEqualToString:@"n!"])    r = factorial(v);
    else if ([name isEqualToString:@"π"])     r = M_PI;
    else if ([name isEqualToString:@"e"])     r = M_E;
    else if ([name isEqualToString:@"xʸ"])    r = v;
    [self setDisplay:r];
}

+ (void)setDisplay:(double)value {
    id m = [self activeModel];
    if (!m) { [self toastFallback:value]; return; }
    UIView *keypad = [self findKeypadFromModel:m];
    if (!keypad) { [self toastFallback:value]; return; }
    NSString *s = [self formatValue:value];
    CalculatorProManager *mgr = [CalculatorProManager shared];
    mgr.programmaticInput = YES;
    [self pressKey:@"AC" in:keypad];
    if ([s hasPrefix:@"-"]) {
        [self pressKey:@"0" in:keypad];
        [self pressKey:@"+/-" in:keypad];
        s = [s substringFromIndex:1];
    }
    for (NSUInteger i = 0; i < s.length; i++) {
        unichar c = [s characterAtIndex:i];
        NSString *key = (c == '.') ? @"." : [NSString stringWithFormat:@"%c", c];
        [self pressKey:key in:keypad];
    }
    mgr.programmaticInput = NO;
}

+ (NSString *)formatValue:(double)value {
    if (isnan(value) || isinf(value)) return @"0";
    if (fabs(value) >= 1e12 || (fabs(value) < 1e-9 && value != 0)) {
        return [NSString stringWithFormat:@"%.10e", value];
    }
    return [NSString stringWithFormat:@"%.10g", value];
}

+ (void)pressKey:(NSString *)key in:(UIView *)keypad {
    id m = [self activeModel];
    UIButton *b = [self findButton:key in:keypad];
    if (b && m && [m respondsToSelector:@selector(buttonPressed:)]) {
        [m buttonPressed:b];
    } else if (b) {
        [b sendActionsForControlEvents:UIControlEventTouchUpInside];
    }
}

+ (UIButton *)findButton:(NSString *)key in:(UIView *)keypad {
    __block UIButton *found = nil;
    [keypad.subviews enumerateObjectsUsingBlock:^(UIView *sv, NSUInteger i, BOOL *stop){
        if ([sv isKindOfClass:[UIButton class]]) {
            UIButton *b = (UIButton *)sv;
            NSString *idv = cpBtnID(b);
            if ([idv isEqualToString:key] || [[b currentTitle] isEqualToString:key]) {
                found = b; *stop = YES;
            }
        }
    }];
    if (found) return found;
    for (UIView *sv in keypad.subviews) {
        found = [self findButton:key in:sv];
        if (found) return found;
    }
    return nil;
}

+ (UIView *)findKeypadFromModel:(id)model {
    UIWindow *w = cpMainWin();
    if (!w) return nil;
    return [self findKeypadInView:w.rootViewController.view];
}

+ (UIView *)findKeypadInView:(UIView *)view {
    if (!view) return nil;
    if ([NSStringFromClass([view class]) containsString:@"KeypadView"]) return view;
    for (UIView *sv in view.subviews) {
        UIView *r = [self findKeypadInView:sv];
        if (r) return r;
    }
    return nil;
}

+ (void)toastFallback:(double)value {
    [UIPasteboard generalPasteboard].string = [self formatValue:value];
    [self toast:@"结果已复制(仅)"];
}
@end
