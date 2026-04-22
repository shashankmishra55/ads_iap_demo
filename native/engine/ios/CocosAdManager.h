#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface CocosAdManager : NSObject

+ (void)initializeSDK;
+ (void)showBannerAd:(NSString *)callbackId;
+ (void)hideBannerAd:(NSString *)callbackId;
+ (void)showInterstitialAd:(NSString *)callbackId;
+ (void)showRewardedAd:(NSString *)callbackId;

@end

NS_ASSUME_NONNULL_END
