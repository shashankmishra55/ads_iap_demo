import { native } from 'cc';
import { NATIVE_TIMEOUT_SEC } from './Constants';

export interface BannerDelegate {
    onLoaded:  () => void;
    onFailed:  (message: string) => void;
}

export interface InterstitialDelegate {
    onLoaded:    () => void;
    onFailed:    (message: string) => void;
    onDismissed: () => void;
}

export interface RewardedDelegate {
    onLoaded:  () => void;
    onFailed:  (message: string) => void;
    onEarned:  () => void;
    onSkipped: () => void;
}

export interface IAPDelegate {
    onSuccess:   (productId: string, transactionId: string) => void;
    onFailed:    (message: string) => void;
    onCancelled: () => void;
}

let activeHandler: ((result: any) => void) | null = null;

function onNativeCallback(id: string, jsonStr: string): void {
    if (!activeHandler) return;

    let result: any;
    try {
        result = JSON.parse(jsonStr);
    } catch {
        result = { event: 'error', success: false, message: 'Bad JSON from native' };
    }

    const isIntermediate = result.event === 'interLoaded'
                        || result.event === 'rewardedLoaded';

    const handler = activeHandler;
    if (!isIntermediate) activeHandler = null;
    handler(result);
}

(window as any).__nativeCB = onNativeCallback;


function callNative(
    className: string,
    selector:  string,
    args:      string[],
    handler:   (result: any) => void,
): void {
    const timer = setTimeout(() => {
        activeHandler = null;
        handler({ event: 'timeout', success: false, message: 'Native timeout' });
    }, NATIVE_TIMEOUT_SEC * 1000);

    activeHandler = (result: any) => {
        if (!isIntermediate(result.event)) clearTimeout(timer);
        handler(result);
    };

    native.reflection.callStaticMethod(className, selector, 'cb', ...args);
}

function isIntermediate(event: string): boolean {
    return event === 'interLoaded' || event === 'rewardedLoaded';
}

const AD  = 'CocosAdManager';
const IAP = 'CocosIAPManager';

export const NativeBridge = {

    showBannerAd(delegate: BannerDelegate): void {
        callNative(AD, 'showBannerAd:', [], (r) =>
            r.success ? delegate.onLoaded() : delegate.onFailed(r.message)
        );
    },

    hideBannerAd(onHidden: () => void): void {
        callNative(AD, 'hideBannerAd:', [], () => onHidden());
    },

    showInterstitialAd(delegate: InterstitialDelegate): void {
        callNative(AD, 'showInterstitialAd:', [], (r) => {
            if (!r.success)                   { delegate.onFailed(r.message); return; }
            if (r.event === 'interLoaded')    { delegate.onLoaded();           return; }
            if (r.event === 'interDismissed') { delegate.onDismissed();        return; }
            delegate.onFailed(r.message);
        });
    },

    showRewardedAd(delegate: RewardedDelegate): void {
        callNative(AD, 'showRewardedAd:', [], (r) => {
            if (!r.success)                    { delegate.onFailed(r.message); return; }
            if (r.event === 'rewardedLoaded')  { delegate.onLoaded();           return; }
            if (r.event === 'rewardedEarned')  { delegate.onEarned();           return; }
            if (r.event === 'rewardedSkipped') { delegate.onSkipped();          return; }
            delegate.onFailed(r.message);
        });
    },

    purchaseProduct(productId: string, delegate: IAPDelegate): void {
        callNative(IAP, 'purchaseProduct:productId:', [productId], (r) => {
            if (r.event === 'purchaseSuccess')   { delegate.onSuccess(r.productId, r.transactionId); return; }
            if (r.event === 'purchaseCancelled') { delegate.onCancelled();                            return; }
            delegate.onFailed(r.message);
        });
    },
};