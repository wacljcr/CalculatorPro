#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <string.h>
#import <stdint.h>
#import "TweakCore.h"

extern void cpSetModel(id m);

// buttonPressed: 的第三个参数在部分调用路径下不是对象指针，而是小整数值
// （枚举/索引，如 0x12）。若按 id 强类型处理，ARC 会 objc_retain(0x12) 直接 SIGSEGV。
// 因此入参用 void*（不触发 ARC retain），只有确认是合理对象指针才访问。
static void (*orig_model_buttonPressed)(id, SEL, void *) = NULL;
static void (*orig_ctrl_viewDidLoad)(id, SEL) = NULL;
static void (*orig_ctrl_viewDidAppear)(id, SEL, BOOL) = NULL;

static BOOL cpLooksLikeObject(void *p) {
    uintptr_t v = (uintptr_t)p;
    if (v < 0x10000) return NO;   // 小整数 / 枚举值（如 0x12）
    if (v & 0xF) return NO;       // 非法对齐
    return YES;
}

static void model_buttonPressed(id self, SEL _cmd, void *buttonRaw) {
    cpSetModel(self);   // self 是有效的 model 实例，直接缓存（不依赖 KVC）
    if (cpLooksLikeObject(buttonRaw)) {
        // 借用引用（__bridge 不 retain/release），仅读取，不持有
        id button = (__bridge id)buttonRaw;
        CalculatorProManager *mgr = [CalculatorProManager shared];
        if (!mgr.programmaticInput) {
            NSString *bid = nil;
            @try { bid = cpBtnID(button); }
            @catch (NSException *e) { bid = nil; }
            if (bid.length) {
                NSString *u = [bid uppercaseString];
                if ([u isEqualToString:@"="] || [u isEqualToString:@"EQUALS"] || [u isEqualToString:@"等于"]) {
                    if (orig_model_buttonPressed) orig_model_buttonPressed(self, _cmd, buttonRaw);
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
        }
    }
    if (orig_model_buttonPressed) orig_model_buttonPressed(self, _cmd, buttonRaw);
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
                orig_model_buttonPressed = (void(*)(id,SEL,void*))method_getImplementation(m);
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
