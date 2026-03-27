import 'package:drawlite_dart/drawlite.dart'
    show KeyboardEvent, MouseEvent, Key, KeyState;

import 'ui-toolkit.dart';

class MenuBar extends Box {
    Box? focusedButton = null;
    
    MenuBar(Object x, Object y, Object w, Object h) : super(x, y, w, h) {
        
    }

    void mousePressed(MouseEvent event, [bool useCapture=false]) {
        super.mousePressed(event, useCapture);

        if (!useCapture) {
            bool inAnyButton = false;
            for (final btn in this.children) {
                if (btn.isPointInside(event.mouseX, event.mouseY)) {
                    inAnyButton = true;
                    break;
                }
            }

            this.active = inAnyButton;
            this.update(event);

            event.stop();
        }
    }

    void mouseMoved(MouseEvent event, [bool useCapture=false]) {
        super.mouseMoved(event, useCapture);
        if (!useCapture) {
            this.update(event);

            event.stop();
        }
    }

    void update(Object? options) {
        super.update(null);
        
        if (options is MouseEvent) {
            final event = options as MouseEvent;
            if (this.active) {
                for (final el in this.children) {
                    final btn = el as Button;
                    if (btn.isPointInside(event.mouseX, event.mouseY)) {
                        this.focusedButton = btn;
                    } else {
                        btn.active = false;
                        btn.target?.display = Display.NONE;
                    }
                }
                
                final focusedBtn = this.focusedButton;
                if (focusedBtn is Button) {
                    focusedBtn.active = true;
                    focusedBtn.target?.display = Display.BLOCK;
                }
            } else {
                this.deactivate();
            }
        }
    }

    void deactivate() {
        final focusedBtn = this.focusedButton;
        if (focusedBtn is Button) {
            focusedBtn.active = false;
            focusedBtn.target?.display = Display.NONE;
        }

        this.focusedButton = null;
        this.active = false;
    }
}