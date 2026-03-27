import 'package:drawlite_dart/drawlite.dart'
    show KeyboardEvent, MouseEvent;
import 'package:drawlite_dart/drawlite-touch.dart';

import 'ui-toolkit.dart';

void defaultRenderBox(Box b) {
    dl.noStroke();
    dl.fill(255, 0, 0);
    dl.rect(b.x, b.y, b.width, b.height);

    dl.fill(0, 255, 0);
    dl.rect(b.x+b.style.marginLeft, b.y+b.style.marginTop, b.width-(b.style.marginLeft+b.style.marginRight), b.height-(b.style.marginTop+b.style.marginBottom));
}

class Box {
    late double x;
    late double y;
    late double width;
    late double height;

    int display = Display.BLOCK;

    String? id = null;
    List<String> classNames = [];

    Styles style = new Styles();

    bool active = false;
    bool pressed = false;
    Object? content = null;

    Box? parent = null;
    List<Box> children = [];

    double Function(Box)? xFn = null;
    double Function(Box)? yFn = null;
    double Function(Box)? widthFn = null;
    double Function(Box)? heightFn = null;

    void Function(Box) renderFn = defaultRenderBox;

    List<void Function(Box, MouseEvent)> mousePressedCaptureCallbacks = [];
    List<void Function(Box, MouseEvent)> mouseReleasedCaptureCallbacks = [];
    List<void Function(Box, MouseEvent)> mouseDraggedCaptureCallbacks = [];
    List<void Function(Box, MouseEvent)> mouseMovedCaptureCallbacks = [];
    List<void Function(Box, MouseEvent)> mouseScrolledCaptureCallbacks = [];
    List<void Function(Box, KeyboardEvent)> keyPressedCaptureCallbacks = [];
    List<void Function(Box, MouseEvent)> mousePressedBubbleCallbacks = [];
    List<void Function(Box, MouseEvent)> mouseReleasedBubbleCallbacks = [];
    List<void Function(Box, MouseEvent)> mouseDraggedBubbleCallbacks = [];
    List<void Function(Box, MouseEvent)> mouseMovedBubbleCallbacks = [];
    List<void Function(Box, MouseEvent)> mouseScrolledBubbleCallbacks = [];
    List<void Function(Box, KeyboardEvent)> keyPressedBubbleCallbacks = [];
    List<void Function(Box)> inputCallbacks = [];

    Box(Object x, Object y, Object width, Object height, {this.content}) {
        if (x is num) {
            this.x = x.toDouble();
        } else if (x is double Function(Box)) {
            this.xFn = x;
        }

        if (y is num) {
            this.y = y.toDouble();
        } else if (y is double Function(Box)) {
            this.yFn = y;
        }
        
        if (width is num) {
            this.width = width.toDouble();
        } else if (width is double Function(Box)) {
            this.widthFn = width;
        }

        if (height is num) {
            this.height = height.toDouble();
        } else if (height is double Function(Box)) {
            this.heightFn = height;
        }

        this.update(null);
    }

    Box? queryById(String id) {
        return idTable[id];
    }

    List<Box> queryByClass(String className, [List<Box>? results]) {
        if (results == null) {
            results = [];
        }
        for (final child in this.children) {
            if (child.classNames.contains(className)) {
                results.add(child);
            }
            child.queryByClass(className, results);
        }
        return results;
    }

    void setId(String id) {
        this.id = id;
        idTable[id] = this;
    }

    void addClass(String name) {
        this.classNames.add(name);
    }

    void renderer(void Function(Box) fn) {
        this.renderFn = fn;
    }

    void update(Object? options) {
        if (this.xFn != null) this.x = this.xFn!(this);
        if (this.yFn != null) this.y = this.yFn!(this);
        if (this.widthFn != null) this.width = this.widthFn!(this);
        if (this.heightFn != null) this.height = this.heightFn!(this);
    }

    void render() {
        this.update(null);
        this.renderFn(this);
        for (Box child in this.children) {
            if (child.display != Display.NONE) {
                child.render();
            }
        }
    }

    void addChild(Box box) {
        box.parent = this;
        this.children.add(box);
    }

    void addChildren(List<Box> boxes) {
        for (Box child in boxes) {
            child.parent = this;
        }
        this.children.addAll(boxes);
    }

    bool isPointInside(num px, num py) {
        return point_rect(px, py, this.x, this.y, this.width, this.height);
    }

    void mousePressed(MouseEvent event, [bool useCapture=false]) {
        final callbacks = useCapture ? this.mousePressedCaptureCallbacks : this.mousePressedBubbleCallbacks;
        for (final callback in callbacks) {
            callback(this, event);
        }
    }

    void onMousePressed(void Function(Box, MouseEvent) fn, [bool useCapture=false]) {
        final callbacks = useCapture ? this.mousePressedCaptureCallbacks : this.mousePressedBubbleCallbacks;
        callbacks.add(fn);
    }

    void mouseDragged(MouseEvent event, [bool useCapture=false]) {
        final callbacks = useCapture ? this.mouseDraggedCaptureCallbacks : this.mouseDraggedBubbleCallbacks;
        for (final callback in callbacks) {
            callback(this, event);
        }
    }

    void onMouseDragged(void Function(Box, MouseEvent) fn, [bool useCapture=false]) {
        final callbacks = useCapture ? this.mouseDraggedCaptureCallbacks : this.mouseDraggedBubbleCallbacks;
        callbacks.add(fn);
    }

    void mouseMoved(MouseEvent event, [bool useCapture=false]) {
        final callbacks = useCapture ? this.mouseMovedCaptureCallbacks : this.mouseMovedBubbleCallbacks;
        for (final callback in callbacks) {
            callback(this, event);
        }
    }

    void onMouseMoved(void Function(Box, MouseEvent) fn, [bool useCapture=false]) {
        final callbacks = useCapture ? this.mouseMovedCaptureCallbacks : this.mouseMovedBubbleCallbacks;
        callbacks.add(fn);
    }

    void mouseReleased(MouseEvent event, [bool useCapture=false]) {
        final callbacks = useCapture ? this.mouseReleasedCaptureCallbacks : this.mouseReleasedBubbleCallbacks;
        for (final callback in callbacks) {
            callback(this, event);
        }
    }

    void onMouseReleased(void Function(Box, MouseEvent) fn, [bool useCapture=false]) {
        final callbacks = useCapture ? this.mouseReleasedCaptureCallbacks : this.mouseReleasedBubbleCallbacks;
        callbacks.add(fn);
    }
    
    void mouseScrolled(MouseEvent event, [bool useCapture=false]) {
        final callbacks = useCapture ? this.mouseScrolledCaptureCallbacks : this.mouseScrolledBubbleCallbacks;
        for (final callback in callbacks) {
            callback(this, event);
        }
    }

    void onMouseScrolled(void Function(Box, MouseEvent) fn, [bool useCapture=false]) {
        final callbacks = useCapture ? this.mouseScrolledCaptureCallbacks : this.mouseScrolledBubbleCallbacks;
        callbacks.add(fn);
    }

    void keyPressed(KeyboardEvent event, [bool useCapture=false]) {
        final callbacks = useCapture ? this.keyPressedCaptureCallbacks : this.keyPressedBubbleCallbacks;
        if (!useCapture) {
            if (focusedElement == this) {
                for (int i = this.children.length - 1; i >= 0; i--) {
                    this.children[i].keyPressed(event);
                }
                for (final callback in callbacks) {
                    callback(this, event);
                }
            }
        }
    }

    void onKeyPressed(void Function(Box, KeyboardEvent) fn, [bool useCapture=false]) {
        final callbacks = useCapture ? this.keyPressedCaptureCallbacks : this.keyPressedBubbleCallbacks;
        callbacks.add(fn);
    }

    void onInput(void Function(Box) fn) {
        this.inputCallbacks.add(fn);
    }
}