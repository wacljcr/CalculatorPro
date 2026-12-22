#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <string.h>
#import "TweakCore.h"

extern void cpSetModel(id m);

static void (*orig_model_buttonPressed)(id, SEL, id) = NULL;
static void (*orig_ctrl_viewDidLoad)(id, SEL) = NULL;
static void (*orig_ctrl_viewDidAppear)(id, SEL, BOOL) = NULL;

static void model_buttonPressed(id self, SEL _cmd, id button) {
    cpSetModel(self);   // 缓存真实 model 实例（不依赖 KVC，避免 NSUnknownKeyException）
    CalculatorProManager *mgr = [CalculatorProManager shared];
    NSString *bid = cpBtnID(button);
    if (!mgr.programmaticInput && bid) {
        NSString *u = [bid uppercaseString];
        if ([u isEqualToString:@"="] || [u isEqualToString:@"EQUALS"] || [u isEqualToString:@"等于"]) {
            if (orig_model_buttonPressed) orig_model_buttonPressed(self, _cmd, button);
            NSString *res = [CalculatorProUI displayString];
            if (res.length) [mgr recordResult:res];
            [mgr clearExpr];
            return;
        }
        if ([u isEqualToString:@"AC"] || [u isEqualToString:@"C"] || [u isEqualToString:@"CLEAR"] ||
            [u isEqualToString:@"ALL CLEAR"] || [u isEqualToString:@"全部清除"] || [u isEqualToString:@"清除"]) {
            [mgr clearExpr];
        } else {
            [mgr appendToken:bid];
        }
    }
    if (orig_model_buttonPressed) orig_model_buttonPressed(self, _cmd, button);
}

static void ctrl_viewDidLoad(id self, SEL _cmd) {
    if (orig_ctrl_viewDidLoad) orig_ctrl_viewDidLoad(self, _cmd);
    dispatch_async(dispatch_get_main_queue(), ^{
        [CalculatorProUI setupInController:self];
    });
}

static void ctrl_viewDidAppear(id self, SEL _cmd, BOOL animated) {
    if (orig_ctrl_viewDidAppear) orig_ctrl_viewDidAppear(self, _cmd, animated);
    dispatch_async(dispatch_get_main_queue(), ^{
        [CalculatorProUI setupInController:self];
    });
}

static void installCalculatorPro(void) {
    dispatch_async(dispatch_get_main_queue(), ^{
        Class model = objc_getClass("Calculator.CalculatorModel");
        if (model) {
            Method m = class_getInstanceMethod(model, @selector(buttonPressed:));
            if (m) {
                orig_model_buttonPressed = (void(*)(id,SEL,id))method_getImplementation(m);
                method_setImplementation(m, (IMP)model_buttonPressed);
            }
        }
        Class ctrl = objc_getClass("Calculator.CalculatorController");
        if (ctrl) {
            Method m1 = class_getInstanceMethod(ctrl, @selector(viewDidLoad));
            if (m1) {
                orig_ctrl_viewDidLoad = (void(*)(id,SEL))method_getImplementation(m1);
                method_setImplementation(m1, (IMP)ctrl_viewDidLoad);
            }
            Method m2 = class_getInstanceMethod(ctrl, @selector(viewDidAppear:));
            if (m2) {
                orig_ctrl_viewDidAppear = (void(*)(id,SEL,BOOL))method_getImplementation(m2);
                method_setImplementation(m2, (IMP)ctrl_viewDidAppear);
            }
        }
    });
}

__attribute__((constructor))
static void CalculatorProInitializer(void) {
    if (strcmp(getprogname(), "Calculator") != 0) return;
    installCalculatorPro();
}
