import { sys, EventTarget } from 'cc';
import { STORAGE_KEY_COINS } from './Constants';

export const COINS_UPDATED_EVENT = 'onCoinsChanged';

class _CoinManager extends EventTarget {
    private _coins = 0;
 
    constructor() {
        super();
        const saved = sys.localStorage.getItem(STORAGE_KEY_COINS);
        this._coins = saved ? (parseInt(saved, 10) || 0) : 0;
    }
 
    get coins(): number {
        return this._coins;
    }
 
    add(amount: number): number {
        this._coins += amount;
        this._persist();
         this.emit(COINS_UPDATED_EVENT, this.coins);
        return this._coins;
    }
 
    set(amount: number): void {
        this._coins = Math.max(0, amount);
        this._persist();
        this.emit(COINS_UPDATED_EVENT, this.coins);
    }
 
    private _persist(): void {
        sys.localStorage.setItem(STORAGE_KEY_COINS, String(this._coins));
    }
}
 
export const CoinManager = new _CoinManager();