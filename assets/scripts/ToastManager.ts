import { Node, Label, UIOpacity } from 'cc';

export class ToastManager {
    private label:   Label     = null;
    private opacity: UIOpacity = null;
    private timer:   ReturnType<typeof setTimeout> | null = null;

    constructor(node: Node) {
        this.label   = node.getComponent(Label)!;
        this.opacity = node.getComponent(UIOpacity) ?? node.addComponent(UIOpacity);
        this.opacity.opacity = 0;
    }

    show(msg: string, seconds?: number): void {
        this.clearTimer();
        this.label.string    = msg;
        this.opacity.opacity = 255;
 
        if (seconds !== undefined) {
            this.timer = setTimeout(() => {
                this.opacity.opacity = 0;
                this.timer = null;
            }, seconds * 1000);
        }
    }


    hide(): void {
        this.clearTimer();
        this.opacity.opacity = 0;
    }

    private clearTimer(): void {
        if (this.timer) {
            clearTimeout(this.timer);
            this.timer = null;
        }
    }
}