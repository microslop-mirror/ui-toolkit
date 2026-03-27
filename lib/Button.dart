import './Box.dart';

class Button extends Box {
    // UI element that is modified when button is pressed
    Box? target = null;
    
    Button(Object x, Object y, Object w, Object h, {Object? content}) : super(x, y, w, h, content: content) {
        
    }
}
