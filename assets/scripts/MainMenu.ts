import { _decorator, Component, Label, Button, Node } from 'cc';
import { CoinManager, COINS_UPDATED_EVENT } from './CoinManager';
import { ToastManager } from './ToastManager';
import { NativeBridge } from './NativeBridge';
import {
    IAP_PRODUCT_COINS_100,
    COINS_REWARDED_AD,
    COINS_IAP_100,
    TOAST_DURATION,
} from './Constants';

const { ccclass, property } = _decorator;

@ccclass('MainMenu')
export class MainMenu extends Component {

    @property(Label)  coinLabel:       Label  = null!;
    @property(Button) btnBanner:       Button = null!;
    @property(Button) btnInterstitial: Button = null!;
    @property(Button) btnRewarded:     Button = null!;
    @property(Button) btnIAP:          Button = null!;
    @property(Node)   toastNode:       Node   = null!;

    private toast: ToastManager;
    private bannerVisible = false;
    private busy          = false;

    onLoad() {
        this.toast = new ToastManager(this.toastNode);
        CoinManager.on(COINS_UPDATED_EVENT, this.onCoinsChanged, this);
        this.updateCoinLabel(CoinManager.coins);
    }

    onDestroy() {
        CoinManager.off(COINS_UPDATED_EVENT, this.onCoinsChanged, this);
    }

    private onCoinsChanged(total: number) {
        this.updateCoinLabel(total);
    }

    onBannerClick() {
        if (this.busy) return;
        this.busy = true;

        if (this.bannerVisible) {
            NativeBridge.hideBannerAd(() => {
                this.bannerVisible = false;
                this.updateBannerLabel();
                this.toast.show('Banner hidden', TOAST_DURATION);
                this.busy = false;
            });
        } else {
            this.toast.show('Loading banner...');
            NativeBridge.showBannerAd({
                onLoaded: () => {
                    this.bannerVisible = true;
                    this.updateBannerLabel();
                    this.toast.show('Banner loaded', TOAST_DURATION);
                    this.busy = false;
                },
                onFailed: (msg) => {
                    this.toast.show(`Banner failed: ${msg}`, TOAST_DURATION);
                    this.busy = false;
                },
            });
        }
    }

    onInterstitialClick() {
        if (this.busy) return;
        this.busy = true;
        this.setAllButtons(false);
        this.toast.show('Loading interstitial...');

        NativeBridge.showInterstitialAd({
            onLoaded: () => {
                this.toast.show('Interstitial presenting...');
            },
            onDismissed: () => {
                this.toast.show('Interstitial dismissed', TOAST_DURATION);
                this.setAllButtons(true);
                this.busy = false;
            },
            onFailed: (msg) => {
                this.toast.show(`Interstitial failed: ${msg}`, TOAST_DURATION);
                this.setAllButtons(true);
                this.busy = false;
            },
        });
    }

    onRewardedClick() {
        if (this.busy) return;
        this.busy = true;
        this.setAllButtons(false);
        this.toast.show('Loading rewarded video...');

        NativeBridge.showRewardedAd({
            onLoaded: () => {
                this.toast.show('Rewarded video presenting...');
            },
            onEarned: () => {
                const total = CoinManager.add(COINS_REWARDED_AD);
                this.toast.show(`Reward succeeded! +${COINS_REWARDED_AD} coins!`, TOAST_DURATION);
                this.setAllButtons(true);
                this.busy = false;
            },
            onSkipped: () => {
                this.toast.show('Video skipped, no reward', TOAST_DURATION);
                this.setAllButtons(true);
                this.busy = false;
            },
            onFailed: (msg) => {
                this.toast.show(`Rewarded failed: ${msg}`, TOAST_DURATION);
                this.setAllButtons(true);
                this.busy = false;
            },
        });
    }

    onIAPClick() {
        if (this.busy) return;
        this.busy = true;
        this.setAllButtons(false);
        this.toast.show('Opening store...');

        NativeBridge.purchaseProduct(IAP_PRODUCT_COINS_100, {
            onSuccess: (productId, transactionId) => {
                const total = CoinManager.add(COINS_IAP_100);
                this.toast.show(`Purchase succeeded! +${COINS_IAP_100} coins!`, TOAST_DURATION);
                this.setAllButtons(true);
                this.busy = false;
            },
            onCancelled: () => {
                this.toast.show('Purchase cancelled', TOAST_DURATION);
                this.setAllButtons(true);
                this.busy = false;
            },
            onFailed: (msg) => {
                this.toast.show(`Purchase failed: ${msg}`, TOAST_DURATION);
                this.setAllButtons(true);
                this.busy = false;
            },
        });
    }

    private updateCoinLabel(total: number) {
        if (this.coinLabel) this.coinLabel.string = `${total} Coins`;
    }

    private updateBannerLabel() {
        const lbl = this.btnBanner?.getComponentInChildren(Label);
        if (lbl) lbl.string = this.bannerVisible ? 'Hide Banner' : 'Show Banner Ad';
    }

    private setAllButtons(enabled: boolean) {
        [this.btnBanner, this.btnInterstitial, this.btnRewarded, this.btnIAP]
            .forEach(b => { if (b) b.interactable = enabled; });
    }
}