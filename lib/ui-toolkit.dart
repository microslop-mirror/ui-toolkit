import 'package:drawlite_dart/drawlite.dart'
    show Drawlite, Event, KeyboardEvent, MouseEvent, EventType;

import './state.dart';
import './Box.dart';
import './Button.dart';
import './ScrollBar.dart';
import './TextArea.dart';
import './MenuBar.dart';

export './state.dart';
export './Box.dart';
export './Button.dart';
export './ScrollBar.dart';
export './TextArea.dart';
export './MenuBar.dart';

class Styles {
    double marginLeft = 0;
    double marginRight = 0;
    double marginTop = 0;
    double marginBottom = 0;

    double paddingLeft = 0;
    double paddingRight = 0;
    double paddingTop = 0;
    double paddingBottom = 0;

    String font = "Open Sans";
    double fontSize = 12;

    Styles() {}

    void padding({double? left, double? right, double? top, double? bottom, double? all}) {
        if (all != null) {
            this.paddingLeft = all;
            this.paddingRight = all;
            this.paddingTop = all;
            this.paddingBottom = all;
        }
        if (left != null) this.paddingLeft = left;
        if (right != null) this.paddingRight = right;
        if (top != null) this.paddingTop = top;
        if (bottom != null) this.paddingBottom = bottom;
    }

    void margin({double? left, double? right, double? top, double? bottom, double? all}) {
        if (all != null) {
            this.marginLeft = all;
            this.marginRight = all;
            this.marginTop = all;
            this.marginBottom = all;
        }
        if (left != null) this.marginLeft = left;
        if (right != null) this.marginRight = right;
        if (top != null) this.marginTop = top;
        if (bottom != null) this.marginBottom = bottom;
    }

}

class Display {
    static final int NONE = 0;
    static final int BLOCK = 1;
    static final int INLINE = 2;
}

class Coord {
    int row;
    int col;

    Coord(this.row, this.col);

    String toString() {
        return "<${this.row}, ${this.col}>";
    }
}

class BoxBounds {
    int x;
    int y;
    int w;
    int h;
    BoxBounds(this.x, this.y, this.w, this.h);
}

List<Box> getMouseEventElementPath(Box root, MouseEvent event) {
    // more efficient that recursion?
    List<Box> path = [];
    Box? currentBox = root;
    while (currentBox != null) {
        path.add(currentBox);
        var foundChild = false;
        for (int i = currentBox.children.length - 1; i >= 0; i--) {
            final child = currentBox!.children[i];
            if (child.display != Display.NONE && child.isPointInside(event.mouseX, event.mouseY)) {
                currentBox = child;
                foundChild = true;
                break;
            }
        }
        if (!foundChild) {
            currentBox = null;
        }
    }
    return path;
}

void applyEventOnEl(Box el, Event event, bool useCapture) {
    if (event is MouseEvent) {
        if (event.type == EventType.MouseDown) {
            el.mousePressed(event, useCapture);
        } else if (event.type == EventType.MouseUp) {
            el.mouseReleased(event, useCapture);
        } else if (event.type == EventType.MouseMove) {
            if (dl.get.mouseIsPressed) {
                el.mouseDragged(event, useCapture);
            } else {
                el.mouseMoved(event, useCapture);
            }
        } else if (event.type == EventType.MouseScroll) {
            el.mouseScrolled(event, useCapture);
        }
    }
}

void handleMouseEvent(Box root, MouseEvent event) {
    final path = getMouseEventElementPath(root, event);

    if (focusedElement != null) {
        applyEventOnEl(focusedElement!, event, false);
    }

    if (!event.stopped && path.isNotEmpty) {
        if (event.type == EventType.MouseDown) {
            focusedElement = path.last;
        }
        
        for (int i = 0; i < path.length; i++) {
            applyEventOnEl(path[i], event, true);
            if (event.stopped) {
                break;
            }
        }

        if (!event.stopped) {
            for (int i = path.length - 1; i >= 0; i--) {
                applyEventOnEl(path[i], event, false);
                if (event.stopped) {
                    break;
                }
            }
        }
    }
}

void handleKeyboardEvent(Box root, KeyboardEvent event) {
    Box? currentBox = focusedElement;
    while (currentBox != null) {
        if (event.type == EventType.KeyDown) {
            currentBox.keyPressed(event);
        } else if (event.type == EventType.KeyUp) {
            // el.keyReleased(event);
        }

        if (event.stopped) {
            break;
        }

        currentBox = currentBox.parent;
    }
}
