
#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface JSBridge : NSObject

/**
 * Evaluates a JavaScript string in the Cocos Creator V8 (JSB) engine.
 * Must be called on the main thread.
 */
+ (void)evalScript:(NSString *)script;

@end

NS_ASSUME_NONNULL_END
