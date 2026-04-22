#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface CocosIAPManager : NSObject

+ (void)purchaseProduct:(NSString *)callbackId productId:(NSString *)productId;
+ (void)restorePurchases:(NSString *)callbackId;

@end

NS_ASSUME_NONNULL_END
