#import "CocosAdManager.h"
#import "JSBridge.h"
#import <GoogleMobileAds/GoogleMobileAds.h>

static GADBannerView     *_bannerView     = nil;
static GADInterstitialAd *_interstitialAd = nil;
static GADRewardedAd     *_rewardedAd     = nil;


@interface _AdDelegate : NSObject <GADBannerViewDelegate, GADFullScreenContentDelegate>
@property (nonatomic, copy)   NSString *callbackId;
@property (nonatomic, assign) BOOL      rewardEarned;
+ (instancetype)withCallbackId:(NSString *)callbackId;
@end

@implementation _AdDelegate

+ (instancetype)withCallbackId:(NSString *)callbackId {
    _AdDelegate *d = [_AdDelegate new];
    d.callbackId   = callbackId;
    d.rewardEarned = NO;
    return d;
}

- (void)bannerViewDidReceiveAd:(GADBannerView *)bannerView {
    [CocosAdManager resolve:self.callbackId event:@"bannerLoaded" success:YES message:@"Banner loaded"];
}

- (void)bannerView:(GADBannerView *)bannerView didFailToReceiveAdWithError:(NSError *)error {
    [CocosAdManager resolve:self.callbackId event:@"bannerFailed" success:NO message:error.localizedDescription];
}

- (void)adDidDismissFullScreenContent:(id<GADFullScreenPresentingAd>)ad {
    if ([ad isKindOfClass:[GADInterstitialAd class]]) {
        [CocosAdManager resolve:self.callbackId event:@"interDismissed" success:YES message:@"Dismissed"];
    } else {
        NSString *event   = self.rewardEarned ? @"rewardedEarned"  : @"rewardedSkipped";
        NSString *message = self.rewardEarned ? @"Reward earned"   : @"Video skipped";
        [CocosAdManager resolve:self.callbackId event:event success:YES message:message];
    }
}

- (void)ad:(id<GADFullScreenPresentingAd>)ad didFailToPresentFullScreenContentWithError:(NSError *)error {
    NSString *event = [ad isKindOfClass:[GADInterstitialAd class]] ? @"interFailed" : @"rewardedFailed";
    [CocosAdManager resolve:self.callbackId event:event success:NO message:error.localizedDescription];
}

@end

static _AdDelegate *_bannerDelegate       = nil;
static _AdDelegate *_interstitialDelegate = nil;
static _AdDelegate *_rewardedDelegate     = nil;


@implementation CocosAdManager

+ (void)initializeSDK {
    dispatch_async(dispatch_get_main_queue(), ^{
        [GADMobileAds.sharedInstance startWithCompletionHandler:^(GADInitializationStatus *status) {
            NSLog(@"[CocosAdManager] AdMob initialized");
        }];
    });
}

+ (NSString *)adUnitForKey:(NSString *)key {
    return [[NSBundle mainBundle] objectForInfoDictionaryKey:key];
}

+ (void)resolve:(NSString *)callbackId
          event:(NSString *)event
        success:(BOOL)success
        message:(NSString *)message {
    NSString *safe = [message stringByReplacingOccurrencesOfString:@"\"" withString:@"\\\""];
    NSString *json = [NSString stringWithFormat:
        @"{\"event\":\"%@\",\"success\":%@,\"message\":\"%@\"}",
        event, success ? @"true" : @"false", safe];
    NSString *js = [NSString stringWithFormat:
        @"window.__nativeCB&&window.__nativeCB('%@','%@');", callbackId, json];
    [JSBridge evalScript:js];
}

+ (UIViewController *)rootVC {
    UIWindow *keyWindow = nil;
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if ([scene isKindOfClass:[UIWindowScene class]]) {
            for (UIWindow *w in ((UIWindowScene *)scene).windows) {
                if (w.isKeyWindow) { keyWindow = w; break; }
            }
        }
    }
    UIViewController *vc = keyWindow.rootViewController;
    while (vc.presentedViewController) vc = vc.presentedViewController;
    return vc;
}

+ (void)showBannerAd:(NSString *)callbackId {
    dispatch_async(dispatch_get_main_queue(), ^{
        UIViewController *root = [self rootVC];
        if (!root) {
            [self resolve:callbackId event:@"bannerFailed" success:NO message:@"No root VC"];
            return;
        }
        [_bannerView removeFromSuperview];
        _bannerDelegate = nil;

        CGFloat width = root.view.frame.size.width;
        GADAdSize size = GADCurrentOrientationAnchoredAdaptiveBannerAdSizeWithWidth(width);
        GADBannerView *banner = [[GADBannerView alloc] initWithAdSize:size];
        banner.adUnitID       = [self adUnitForKey:@"AdUnitBanner"];
        banner.rootViewController = root;

        _AdDelegate *d  = [_AdDelegate withCallbackId:callbackId];
        banner.delegate = d;
        _bannerDelegate = d;

        [root.view addSubview:banner];
        banner.translatesAutoresizingMaskIntoConstraints = NO;
        [NSLayoutConstraint activateConstraints:@[
            [banner.centerXAnchor constraintEqualToAnchor:root.view.centerXAnchor],
            [banner.bottomAnchor  constraintEqualToAnchor:root.view.safeAreaLayoutGuide.bottomAnchor],
        ]];

        _bannerView = banner;
        [banner loadRequest:[GADRequest request]];
    });
}

+ (void)hideBannerAd:(NSString *)callbackId {
    dispatch_async(dispatch_get_main_queue(), ^{
        [_bannerView removeFromSuperview];
        _bannerView     = nil;
        _bannerDelegate = nil;
        [self resolve:callbackId event:@"bannerHidden" success:YES message:@"Banner removed"];
    });
}

+ (void)showInterstitialAd:(NSString *)callbackId {
    dispatch_async(dispatch_get_main_queue(), ^{
        NSString *cbId = [callbackId copy];
        [GADInterstitialAd loadWithAdUnitID:[self adUnitForKey:@"AdUnitInterstitial"]
                                    request:[GADRequest request]
                          completionHandler:^(GADInterstitialAd *ad, NSError *error) {
            if (error) {
                [self resolve:cbId event:@"interFailed" success:NO message:error.localizedDescription];
                return;
            }
            _interstitialAd = ad;
            _AdDelegate *d  = [_AdDelegate withCallbackId:cbId];
            ad.fullScreenContentDelegate = d;
            _interstitialDelegate = d;
            [self resolve:cbId event:@"interLoaded" success:YES message:@"Interstitial loaded"];
            [ad presentFromRootViewController:[self rootVC]];
        }];
    });
}

+ (void)showRewardedAd:(NSString *)callbackId {
    dispatch_async(dispatch_get_main_queue(), ^{
        NSString *cbId = [callbackId copy];
        [GADRewardedAd loadWithAdUnitID:[self adUnitForKey:@"AdUnitRewarded"]
                                request:[GADRequest request]
                      completionHandler:^(GADRewardedAd *ad, NSError *error) {
            if (error) {
                [self resolve:cbId event:@"rewardedFailed" success:NO message:error.localizedDescription];
                return;
            }
            _rewardedAd = ad;
            _AdDelegate *d  = [_AdDelegate withCallbackId:cbId];
            ad.fullScreenContentDelegate = d;
            _rewardedDelegate = d;
            [self resolve:cbId event:@"rewardedLoaded" success:YES message:@"Rewarded loaded"];
            [ad presentFromRootViewController:[self rootVC]
                     userDidEarnRewardHandler:^{
                d.rewardEarned = YES;
                NSLog(@"[CocosAdManager] Reward earned: %@ x%ld",
                      ad.adReward.type, (long)ad.adReward.amount.integerValue);
            }];
        }];
    });
}

@end
