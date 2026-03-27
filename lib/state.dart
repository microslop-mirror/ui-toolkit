import 'package:drawlite_dart/drawlite.dart'
    show Drawlite, KeyboardEvent, MouseEvent;
import './Box.dart';

late Drawlite dl;

Map<String, Box> idTable = {};

List<int> shiftMap = new List.filled(223, -1);

Box? focusedElement = null;
