#import "CocosIAPManager.h"
#import "JSBridge.h"
#import <StoreKit/StoreKit.h>

@interface CocosIAPManager () <SKProductsRequestDelegate, SKPaymentTransactionObserver>
@end

@implementation CocosIAPManager

static NSMutableDictionary *_store = nil;

// ── JS callback helper ────────────────────────────────────────────────────────

+ (void)resolve:(NSString *)cbId
          event:(NSString *)event
        success:(BOOL)success
      productId:(NSString *)productId
  transactionId:(NSString *)transactionId
        message:(NSString *)message {

    NSLog(@"[CocosIAPManager] resolve called cbId:%@ event:%@", cbId, event);

    NSString *safe = [message stringByReplacingOccurrencesOfString:@"\"" withString:@"\\\""];
    NSString *json = [NSString stringWithFormat:
        @"{\"event\":\"%@\",\"success\":%@,\"productId\":\"%@\",\"transactionId\":\"%@\",\"message\":\"%@\"}",
        event, success ? @"true" : @"false", productId, transactionId ?: @"", safe];
    NSString *js = [NSString stringWithFormat:
        @"window.__nativeCB&&window.__nativeCB('%@','%@');", cbId, json];
    [JSBridge evalScript:js];
}

// ── Purchase ──────────────────────────────────────────────────────────────────

+ (void)purchaseProduct:(NSString *)callbackId productId:(NSString *)productId {
    dispatch_async(dispatch_get_main_queue(), ^{
        if (![SKPaymentQueue canMakePayments]) {
            [self resolve:callbackId event:@"purchaseFailed" success:NO
                productId:productId transactionId:nil
                  message:@"Payments not allowed on this device"];
            return;
        }

        if (!_store) _store = [NSMutableDictionary new];
        _store[@"cbId"]      = callbackId;
        _store[@"productId"] = productId;

        [[SKPaymentQueue defaultQueue] addTransactionObserver:[self shared]];

        SKProductsRequest *req = [[SKProductsRequest alloc]
            initWithProductIdentifiers:[NSSet setWithObject:productId]];
        req.delegate = [self shared];
        [req start];

        NSLog(@"[CocosIAPManager] Requesting product: %@", productId);
    });
}

+ (void)restorePurchases:(NSString *)callbackId {
    dispatch_async(dispatch_get_main_queue(), ^{
        if (!_store) _store = [NSMutableDictionary new];
        _store[@"cbId"]      = callbackId;
        _store[@"productId"] = @"";

        [[SKPaymentQueue defaultQueue] addTransactionObserver:[self shared]];
        [[SKPaymentQueue defaultQueue] restoreCompletedTransactions];
        NSLog(@"[CocosIAPManager] Restoring purchases");
    });
}

// ── Singleton ─────────────────────────────────────────────────────────────────

+ (instancetype)shared {
    static CocosIAPManager *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{ instance = [CocosIAPManager new]; });
    return instance;
}

// ── SKProductsRequestDelegate ─────────────────────────────────────────────────

- (void)productsRequest:(SKProductsRequest *)request
     didReceiveResponse:(SKProductsResponse *)response {

    NSLog(@"[CocosIAPManager] Products received: %lu", (unsigned long)response.products.count);

    if (response.products.count == 0) {
        [CocosIAPManager resolve:_store[@"cbId"]
                           event:@"purchaseFailed"
                         success:NO
                       productId:_store[@"productId"]
                   transactionId:nil
                         message:@"Product not found"];
        return;
    }

    SKProduct *product = response.products.firstObject;
    SKPayment *payment = [SKPayment paymentWithProduct:product];
    [[SKPaymentQueue defaultQueue] addPayment:payment];
    NSLog(@"[CocosIAPManager] Adding payment for: %@", product.productIdentifier);
}

- (void)request:(SKRequest *)request didFailWithError:(NSError *)error {
    NSLog(@"[CocosIAPManager] Product request failed: %@", error.localizedDescription);
    [CocosIAPManager resolve:_store[@"cbId"]
                       event:@"purchaseFailed"
                     success:NO
                   productId:_store[@"productId"]
               transactionId:nil
                     message:error.localizedDescription];
}

// ── SKPaymentTransactionObserver ──────────────────────────────────────────────

- (void)paymentQueue:(SKPaymentQueue *)queue
 updatedTransactions:(NSArray<SKPaymentTransaction *> *)transactions {

    for (SKPaymentTransaction *tx in transactions) {
        NSString *productId = tx.payment.productIdentifier;

        switch (tx.transactionState) {
            case SKPaymentTransactionStatePurchased:
                NSLog(@"[CocosIAPManager] Purchased: %@", productId);
                [[SKPaymentQueue defaultQueue] finishTransaction:tx];
                [CocosIAPManager resolve:_store[@"cbId"]
                                   event:@"purchaseSuccess"
                                 success:YES
                               productId:productId
                           transactionId:tx.transactionIdentifier
                                 message:@"Purchase successful"];
                [[SKPaymentQueue defaultQueue] removeTransactionObserver:self];
                break;

            case SKPaymentTransactionStateFailed: {
                NSLog(@"[CocosIAPManager] Failed: %@", tx.error.localizedDescription);
                [[SKPaymentQueue defaultQueue] finishTransaction:tx];
                BOOL cancelled = tx.error.code == SKErrorPaymentCancelled;
                [CocosIAPManager resolve:_store[@"cbId"]
                                   event:cancelled ? @"purchaseCancelled" : @"purchaseFailed"
                                 success:NO
                               productId:productId
                           transactionId:nil
                                 message:tx.error.localizedDescription ?: @"Unknown error"];
                [[SKPaymentQueue defaultQueue] removeTransactionObserver:self];
                break;
            }

            case SKPaymentTransactionStateRestored:
                NSLog(@"[CocosIAPManager] Restored: %@", productId);
                [[SKPaymentQueue defaultQueue] finishTransaction:tx];
                [CocosIAPManager resolve:_store[@"cbId"]
                                   event:@"purchaseSuccess"
                                 success:YES
                               productId:productId
                           transactionId:tx.transactionIdentifier
                                 message:@"Purchase restored"];
                break;

            case SKPaymentTransactionStatePurchasing:
                NSLog(@"[CocosIAPManager] Purchasing: %@", productId);
                break;

            case SKPaymentTransactionStateDeferred:
                NSLog(@"[CocosIAPManager] Deferred: %@", productId);
                break;
        }
    }
}

- (void)paymentQueueRestoreCompletedTransactionsFinished:(SKPaymentQueue *)queue {
    NSLog(@"[CocosIAPManager] Restore complete");
    [CocosIAPManager resolve:_store[@"cbId"]
                       event:@"restoreSuccess"
                     success:YES
                   productId:@""
               transactionId:nil
                     message:@"Restore complete"];
    [[SKPaymentQueue defaultQueue] removeTransactionObserver:self];
}

- (void)paymentQueue:(SKPaymentQueue *)queue
restoreCompletedTransactionsFailedWithError:(NSError *)error {
    NSLog(@"[CocosIAPManager] Restore failed: %@", error.localizedDescription);
    [CocosIAPManager resolve:_store[@"cbId"]
                       event:@"restoreFailed"
                     success:NO
                   productId:@""
               transactionId:nil
                     message:error.localizedDescription];
    [[SKPaymentQueue defaultQueue] removeTransactionObserver:self];
}

@end
