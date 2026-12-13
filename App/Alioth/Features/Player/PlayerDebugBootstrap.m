// 调试入口：仅当启动参数含 `-aliothPlayerDebug` 时，把窗口根视图控制器换成 `PlayerDebugView`。
//
// 不带参数时什么都不做，正式界面默认行为（首页）不受影响。
// 走 ObjC `+load` 是因为 App 层的启动入口不属于本模块；`App/**` 不能改。
#import <UIKit/UIKit.h>

#if DEBUG

@interface AliothPlayerDebugBootstrap : NSObject
@end

@implementation AliothPlayerDebugBootstrap

+ (void)load {
  if (![[NSProcessInfo processInfo].arguments containsObject:@"-aliothPlayerDebug"]) {
    return;
  }
  [[NSNotificationCenter defaultCenter] addObserver:self
                                           selector:@selector(presentIfNeeded)
                                               name:UIApplicationDidBecomeActiveNotification
                                             object:nil];
}

+ (void)presentIfNeeded {
  static BOOL shown = NO;
  if (shown) {
    return;
  }
  Class controller = NSClassFromString(@"AliothPlayerDebugHostController");
  UIWindow *window = [self keyWindow];
  if (controller == Nil || window.rootViewController == nil) {
    return;
  }
  shown = YES;
  UIViewController *host = [[controller alloc] initWithNibName:nil bundle:nil];
  host.modalPresentationStyle = UIModalPresentationFullScreen;
  // 模态呈现而不是替换根控制器：底下的正式界面（含账号刷新）继续跑，调试页只是盖在上面。
  [[self topViewController:window.rootViewController] presentViewController:host
                                                                   animated:YES
                                                                 completion:nil];
}

+ (UIViewController *)topViewController:(UIViewController *)controller {
  UIViewController *top = controller;
  while (top.presentedViewController != nil) {
    top = top.presentedViewController;
  }
  return top;
}

+ (UIWindow *)keyWindow {
  for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
    if (![scene isKindOfClass:[UIWindowScene class]]) {
      continue;
    }
    for (UIWindow *window in ((UIWindowScene *)scene).windows) {
      if (window.isKeyWindow) {
        return window;
      }
    }
  }
  return nil;
}

@end

#endif
