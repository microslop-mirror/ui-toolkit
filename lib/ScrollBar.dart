import 'package:drawlite_dart/drawlite.dart'
    show MouseEvent;
import 'package:drawlite_dart/drawlite-touch.dart';

import 'ui-toolkit.dart';

class ScrollBar extends Box {
    double value = 0;
    double targetValue = 0;
    int sliderSize = 0;
    int grabPoint = 0;

    ScrollBar(Object x, Object y, Object w, Object h) : super(x, y, w, h);

    int sliderAvailSize() {
        if (this.width > this.height) {
            return (this.width - this.style.paddingLeft - this.style.paddingRight).round();
        } else {
            return (this.height - this.style.paddingTop - this.style.paddingBottom).round();
        }
    }

    BoxBounds getSliderBoxBounds() {
        if (this.width > this.height) {
            return new BoxBounds(
                (this.x + this.style.paddingLeft + this.value*(this.sliderAvailSize()-this.sliderSize)).round(),
                this.y.round(),
                this.sliderSize,
                this.height.round()
            );
        } else {
            return new BoxBounds(
                this.x.round(),
                (this.y + this.style.paddingTop + this.value*(this.sliderAvailSize()-this.sliderSize)).round(),
                this.width.round(),
                this.sliderSize
            );
        }
    }

    void mousePressed(MouseEvent event, [bool useCapture=false]) {
        super.mousePressed(event, useCapture);

        if (!useCapture && this.isPointInside(event.mouseX, event.mouseY)) {
            this.grabPoint = event.mouseY - this.getSliderBoxBounds().y;
            this.pressed = true;
        }
    }

    void mouseReleased(MouseEvent event, [bool useCapture=false]) {
        super.mouseReleased(event, useCapture);

        if (!useCapture) {
            this.pressed = false;
        }
    }

    void mouseDragged(MouseEvent event, [bool useCapture=false]) {
        super.mouseDragged(event, useCapture);

        if (!useCapture) {
            final mouseX = event.mouseX;
            final mouseY = event.mouseY;

            if (this.pressed) {
                if (this.width > this.height) {
                    final val = mouseX - this.grabPoint + this.sliderSize/2;
                    final begin = this.x + this.style.paddingLeft + this.sliderSize/2;
                    final end = this.x + this.width - this.style.paddingRight - this.sliderSize/2;
                    this.targetValue = dl.constrain(dl.map(val, begin, end, 0, 1), 0, 1).toDouble();   
                    this.value = this.targetValue;
                } else {
                    final val = mouseY - this.grabPoint + this.sliderSize/2;
                    final begin = this.y + this.style.paddingTop + this.sliderSize/2;
                    final end = this.y + this.height - this.style.paddingBottom - this.sliderSize/2;
                    this.targetValue = dl.constrain(dl.map(val, begin, end, 0, 1), 0, 1).toDouble();
                    this.value = this.targetValue;
                }
                for (final callback in this.inputCallbacks) {
                    callback(this);
                }
            }

            event.stop();
        }
    }

    void update(Object? options) {
        super.update(null);
        
        this.value += (this.targetValue - this.value) / 5;
    }
}