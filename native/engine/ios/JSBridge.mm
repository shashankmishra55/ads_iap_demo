
#import "JSBridge.h"

#include "bindings/jswrapper/SeApi.h"

@implementation JSBridge

+ (void)evalScript:(NSString *)script {
    NSAssert(NSThread.isMainThread, @"JSBridge.evalScript must be called on main thread");
    if (!script.length) return;

    const char *utf8 = [script UTF8String];
    if (!utf8) return;

    se::ScriptEngine *engine = se::ScriptEngine::getInstance();
    if (engine && engine->isValid()) {
        engine->evalString(utf8);
    } else {
        NSLog(@"[JSBridge] ScriptEngine not ready, dropping: %@", script);
    }
}

@end
