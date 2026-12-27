/* OpenRacer for iOS: a full-screen WKWebView on the game that is bundled in the app, served from 127.0.0.1. */
#import <UIKit/UIKit.h>
#import <WebKit/WebKit.h>
#import <AVFoundation/AVFoundation.h>
#include "server.h"

#define PORT 47831   /* fixed: saved games belong to the origin, which includes the port */

@interface GameController : UIViewController <WKNavigationDelegate, WKUIDelegate, WKDownloadDelegate>
@property (nonatomic, strong) WKWebView *web;
@property (nonatomic, strong) NSURL *downloadURL;
@end

@implementation GameController
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.blackColor;
    WKWebViewConfiguration *c = [WKWebViewConfiguration new];
    c.allowsInlineMediaPlayback = YES;
    c.mediaTypesRequiringUserActionForPlayback = WKAudiovisualMediaTypeNone;
    c.websiteDataStore = WKWebsiteDataStore.defaultDataStore;
    self.web = [[WKWebView alloc] initWithFrame:self.view.bounds configuration:c];
    self.web.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.web.navigationDelegate = self;
    self.web.UIDelegate = self;
    self.web.opaque = NO;
    self.web.backgroundColor = UIColor.blackColor;
    /* the page handles the safe areas itself (viewport-fit=cover) */
    self.web.scrollView.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    self.web.scrollView.bounces = NO;
    [self.view addSubview:self.web];
    [self load];
}
- (void)load {
    [self.web loadRequest:[NSURLRequest requestWithURL:[NSURL URLWithString:
        [NSString stringWithFormat:@"http://127.0.0.1:%d/index.html", PORT]]]];
}
- (BOOL)prefersStatusBarHidden { return YES; }
- (BOOL)prefersHomeIndicatorAutoHidden { return YES; }
- (UIRectEdge)preferredScreenEdgesDeferringSystemGestures { return UIRectEdgeAll; }
- (UIInterfaceOrientationMask)supportedInterfaceOrientations { return UIInterfaceOrientationMaskLandscape; }

- (void)webViewWebContentProcessDidTerminate:(WKWebView *)w { [self load]; }

- (void)webView:(WKWebView *)w decidePolicyForNavigationAction:(WKNavigationAction *)a decisionHandler:(void (^)(WKNavigationActionPolicy))h {
    NSURL *u = a.request.URL;
    if (a.shouldPerformDownload) { h(WKNavigationActionPolicyDownload); return; }
    if ([u.scheme hasPrefix:@"http"] && ![u.host isEqualToString:@"127.0.0.1"] && a.targetFrame.isMainFrame != NO) {
        [UIApplication.sharedApplication openURL:u options:@{} completionHandler:nil];
        h(WKNavigationActionPolicyCancel);
        return;
    }
    h(WKNavigationActionPolicyAllow);
}
- (WKWebView *)webView:(WKWebView *)w createWebViewWithConfiguration:(WKWebViewConfiguration *)c
   forNavigationAction:(WKNavigationAction *)a windowFeatures:(WKWindowFeatures *)f {
    NSURL *u = a.request.URL;
    if ([u.host isEqualToString:@"127.0.0.1"]) [w loadRequest:a.request];
    else if ([u.scheme hasPrefix:@"http"]) [UIApplication.sharedApplication openURL:u options:@{} completionHandler:nil];
    return nil;
}

/* exports (zip, backup, replay, photo): save to a temporary file, then the share sheet */
- (void)webView:(WKWebView *)w navigationAction:(WKNavigationAction *)a didBecomeDownload:(WKDownload *)d { d.delegate = self; }
- (void)webView:(WKWebView *)w navigationResponse:(WKNavigationResponse *)r didBecomeDownload:(WKDownload *)d { d.delegate = self; }
- (void)download:(WKDownload *)d decideDestinationUsingResponse:(NSURLResponse *)r suggestedFilename:(NSString *)name
  completionHandler:(void (^)(NSURL *))h {
    NSString *dir = [NSTemporaryDirectory() stringByAppendingPathComponent:NSUUID.UUID.UUIDString];
    [NSFileManager.defaultManager createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];
    self.downloadURL = [NSURL fileURLWithPath:[dir stringByAppendingPathComponent:name.lastPathComponent]];
    h(self.downloadURL);
}
- (void)downloadDidFinish:(WKDownload *)d {
    if (!self.downloadURL) return;
    UIActivityViewController *s = [[UIActivityViewController alloc] initWithActivityItems:@[self.downloadURL] applicationActivities:nil];
    s.popoverPresentationController.sourceView = self.view;
    s.popoverPresentationController.sourceRect = CGRectMake(CGRectGetMidX(self.view.bounds), CGRectGetMidY(self.view.bounds), 1, 1);
    [self presentViewController:s animated:YES completion:nil];
}

/* JavaScript dialogs */
- (void)webView:(WKWebView *)w runJavaScriptAlertPanelWithMessage:(NSString *)m initiatedByFrame:(WKFrameInfo *)f completionHandler:(void (^)(void))h {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:nil message:m preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x) { h(); }]];
    [self presentViewController:a animated:YES completion:nil];
}
- (void)webView:(WKWebView *)w runJavaScriptConfirmPanelWithMessage:(NSString *)m initiatedByFrame:(WKFrameInfo *)f completionHandler:(void (^)(BOOL))h {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:nil message:m preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:^(UIAlertAction *x) { h(NO); }]];
    [a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x) { h(YES); }]];
    [self presentViewController:a animated:YES completion:nil];
}
- (void)webView:(WKWebView *)w runJavaScriptTextInputPanelWithPrompt:(NSString *)m defaultText:(NSString *)t initiatedByFrame:(WKFrameInfo *)f
  completionHandler:(void (^)(NSString *))h {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:nil message:m preferredStyle:UIAlertControllerStyleAlert];
    [a addTextFieldWithConfigurationHandler:^(UITextField *x) { x.text = t; }];
    __weak UIAlertController *wa = a;
    [a addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:^(UIAlertAction *x) { h(nil); }]];
    [a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x) { h(wa.textFields.firstObject.text); }]];
    [self presentViewController:a animated:YES completion:nil];
}
- (void)webView:(WKWebView *)w requestDeviceOrientationAndMotionPermissionForOrigin:(WKSecurityOrigin *)o initiatedByFrame:(WKFrameInfo *)f
  decisionHandler:(void (^)(WKPermissionDecision))h { h(WKPermissionDecisionGrant); }
@end

@interface AppDelegate : UIResponder <UIApplicationDelegate>
@property (nonatomic, strong) UIWindow *window;
@end

@implementation AppDelegate
- (void)startServer {
    NSString *root = [NSBundle.mainBundle.bundlePath stringByAppendingPathComponent:@"web"];
    if (server_start(root.fileSystemRepresentation, PORT)) NSLog(@"OpenRacer: port %d is not available", PORT);
}
- (BOOL)application:(UIApplication *)app didFinishLaunchingWithOptions:(NSDictionary *)o {
    [AVAudioSession.sharedInstance setCategory:AVAudioSessionCategoryPlayback error:nil];
    [self startServer];
    self.window = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];
    self.window.rootViewController = [GameController new];
    [self.window makeKeyAndVisible];
    app.idleTimerDisabled = YES;
    return YES;
}
/* iOS can take away the listening socket of a suspended app */
- (void)applicationWillEnterForeground:(UIApplication *)app { [self startServer]; }
@end

int main(int argc, char *argv[]) {
    @autoreleasepool { return UIApplicationMain(argc, argv, nil, NSStringFromClass(AppDelegate.class)); }
}
