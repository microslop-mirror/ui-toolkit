import 'package:drawlite_dart/drawlite.dart'
    show KeyboardEvent, MouseEvent, Key, KeyState;
import 'package:drawlite_dart/drawlite-touch.dart';

import 'package:dcanvas/backend/Backend.dart' show sdl;
import 'dart:ffi' as ffi;
import 'package:ffi/ffi.dart';
import 'package:dcanvas/Canvas.dart' show dartStringFromPtr, cStringFromDartString;

import 'dart:math' as Math;

import 'ui-toolkit.dart';
import './state.dart';

bool isCharCodeVarChar(int c) {
    return (c >= 97 && c <= 122) || (c >= 48 && c <= 57) || (c >= 65 && c <= 90) || c == 95 || c == 36;
}

void defaultRenderTextArea(Box b) {
    final t = b as TextArea;
    
    dl.noStroke();
    dl.fill(255);
    dl.rect(b.x, b.y, b.width, b.height);
    
    Coord startCoord = t.getIdxCoords(t.getSelectStartIdx());
    Coord endCoord = t.getIdxCoords(t.getSelectEndIdx());

    dl.font(b.style.font, b.style.fontSize);
    final textAscent = dl.textAscent();
    final textDescent = dl.textDescent();
    final lineHeight = dl.textLeading();
    dl.textAlign(dl.LEFT, dl.BASELINE);

    final startTextX = t.x + t.style.paddingLeft;
    final startTextY = t.y + textAscent + textDescent;
    final boxHeight = t.height;
    final contentHeight = t.lineCount*lineHeight + textDescent;
    final scrollAmt = t.yScrollbar.value * (contentHeight - boxHeight);
    double textY = startTextY - scrollAmt;

    // render text and select range background
    TextAreaLine? currentLine = t.firstLine;
    int row = 0;
    while (currentLine != null) {
        final lineContent = currentLine.text;
        final isSelectedRow = row >= startCoord.row && row <= endCoord.row;

        final lineTextTop = textY - textAscent;
        final lineTextBot = textY + textDescent;

        if (lineTextBot > t.y && lineTextTop < t.y + t.height) {
            // for debugging
            // if (currentLine == t.firstLine) {
            //     dl.fill(0, 255, 0, 100);
            //     dl.noStroke();
            //     dl.rect(startTextX, lineTextTop, 1000, textAscent + textDescent);
            // }
            // if (currentLine == t.lastLine) {
            //     dl.fill(255, 0, 0, 100);
            //     dl.noStroke();
            //     dl.rect(startTextX, lineTextTop, 1000, textAscent + textDescent);
            // }

            if (t.cursorIdx == -1 || t.cursorLen == 0 || !isSelectedRow) {
                dl.fill(0);
                dl.text(lineContent, startTextX, textY);
            } else if (isSelectedRow) {
                final lineSliceStart = row == startCoord.row ? startCoord.col : 0;
                final lineSliceEnd = row == endCoord.row ? endCoord.col : lineContent.length;

                final preSelectContent = lineContent.substring(0, lineSliceStart);
                final selectContent = lineContent.substring(lineSliceStart, lineSliceEnd);
                final postSelectContent = lineContent.substring(lineSliceEnd);

                final preselectContentWidth = dl.textWidth(preSelectContent);
                final selectContentWidth = dl.textWidth(selectContent);

                final selectX = t.x + t.style.paddingLeft + preselectContentWidth;
                final selectY = startTextY - scrollAmt + lineHeight*row;

                dl.fill(0, 120, 215);
                dl.noStroke();
                dl.rect(selectX, selectY - b.style.fontSize, selectContentWidth, b.style.fontSize * 1.3);

                dl.fill(0);
                dl.text(preSelectContent, startTextX, textY);
                dl.text(postSelectContent, selectX + selectContentWidth, textY);

                dl.fill(255);
                dl.text(selectContent, selectX, textY);
            }
        }

        textY += lineHeight;
        currentLine = currentLine.next;
        row++;
    }

    // cursor line
    if (t.cursorIdx != -1 && t.cursorLen == 0) {
        final cursorCoords = t.getIdxCoords(t.cursorIdx);
        // TODO: why does getLineByRow return null sometimes
        final lineCursorIsOn = t.getLineByRow(cursorCoords.row)!;
        final cursorX = t.x + t.style.paddingLeft + dl.textWidth(lineCursorIsOn.text.substring(0, cursorCoords.col));
        final cursorY = startTextY - scrollAmt + lineHeight*cursorCoords.row;

        final now = DateTime.now().millisecondsSinceEpoch;
        if (now - t.cursorBlinkTimer < 600) {
            dl.stroke(1);
            var cursorXAliased = dl.round(cursorX);
            cursorXAliased += cursorX > cursorXAliased ? 0.5 : -0.5;
            dl.line(
                cursorXAliased, cursorY - b.style.fontSize,
                cursorXAliased, cursorY - b.style.fontSize + b.style.fontSize * 1.3
            );
        } else if (now - t.cursorBlinkTimer >= 1000) {
            t.cursorBlinkTimer = now;
        }
    }

    var xScrollbar = t.xScrollbar;
    if (contentHeight < boxHeight) {
        t.yScrollbar.sliderSize = 0;
    } else {
        t.yScrollbar.sliderSize = (boxHeight / contentHeight * t.yScrollbar.sliderAvailSize()).round();
    }
}

class TextAreaLine {
    String text;
    TextAreaLine? prev;
    TextAreaLine? next;
    TextAreaLine(this.text, this.prev, this.next);
}

class TextArea extends Box {
    late TextAreaLine firstLine;
    late TextAreaLine lastLine;
    int lineCount = 0;

    TextAreaLine? currLine = null;

    int cursorIdx = -1;
    int cursorLen = 0;
    int cursorBlinkTimer = 0;

    // last, clickBeforeLast
    List<int> lastClicks = [0, 0];

    void Function(Box) renderFn = defaultRenderTextArea;

    late ScrollBar xScrollbar;
    late ScrollBar yScrollbar;

    TextArea(Object x, Object y, Object w, Object h, String initialValue) : super(x, y, w, h) {
        // initialize shift map
        if (shiftMap[48] == -1) {
            shiftMap[44] = 60;
            shiftMap[46] = 62;
            shiftMap[47] = 63;
            shiftMap[48] = 41;
            shiftMap[49] = 33;
            shiftMap[50] = 64;
            shiftMap[51] = 35;
            shiftMap[52] = 36;
            shiftMap[53] = 37;
            shiftMap[54] = 94;
            shiftMap[55] = 38;
            shiftMap[56] = 42;
            shiftMap[57] = 40;
            shiftMap[186] = 58;
            shiftMap[187] = 43;
            shiftMap[188] = 60;
            shiftMap[189] = 95;
            shiftMap[190] = 62;
            shiftMap[191] = 63;
            shiftMap[192] = 126;
            shiftMap[219] = 123;
            shiftMap[220] = 124;
            shiftMap[221] = 125;
            shiftMap[222] = 34;
        }

        this.setValue(initialValue);

        // dummy scrollbars until actual ones are attached
        this.xScrollbar = new ScrollBar(0, 0, 0, 0);
        this.yScrollbar = new ScrollBar(0, 0, 0, 0);
    }

    void setScrollbars(ScrollBar? xScrollbar, ScrollBar? yScrollbar) {
        if (xScrollbar != null) {
            this.xScrollbar = xScrollbar;
        }
        if (yScrollbar != null) {
            this.yScrollbar = yScrollbar;
        }
    }

    void setValue(String initialValue) {
        final strLines = initialValue.split("\n");

        // convert Windows CRLF to Unix LF
        for (int i = 0; i < strLines.length; i++) {
            final line = strLines[i];
            if (line.length > 0 && line[line.length - 1] == '\r') {
                strLines[i] = line.substring(0, line.length - 1);
            }
        }

        this.firstLine = new TextAreaLine(strLines[0], null, null);
        var currentLine = this.firstLine;
        for (int i = 1; i < strLines.length; i++) {
            final line = strLines[i];
            currentLine.next = new TextAreaLine(line, currentLine, null);
            currentLine = currentLine.next!;
        }
        this.lastLine = currentLine;
        this.lineCount = strLines.length;
        this.cursorIdx = -1;
    }

    String valueAsString() {
        String out = "";
        TextAreaLine? currentLine = this.firstLine;
        while (currentLine != null) {
            out += currentLine.text;
            if (currentLine.next != null) {
                out += "\n";
            }
            currentLine = currentLine.next;
        }
        return out;
    }

    TextAreaLine? getLineByRow(int targetRow) {
        int row = 0;
        TextAreaLine? currentLine = this.firstLine;
        while (currentLine != null) {
            if (row == targetRow) {
                return currentLine;
            }
            currentLine = currentLine.next;
            row++;
        }
        return null;
    }

    Coord getIdxCoords(int idx) {
        int row = 0;
        TextAreaLine? currentLine = this.firstLine;
        while (currentLine != null && idx > currentLine.text.length) {
            idx -= currentLine.text.length + 1;
            currentLine = currentLine.next;
            row++;
        }
        int col = idx;
        return new Coord(row, col);
    }

    int getSelectStartIdx() {
        if (this.cursorLen >= 0) {
            return this.cursorIdx;
        } else {
            return this.cursorIdx + this.cursorLen;
        }
    }

    int getSelectEndIdx() {
        if (this.cursorLen < 0) {
            return this.cursorIdx;
        } else {
            return this.cursorIdx + this.cursorLen;
        }
    }

    String getPreSelectContent() {
        final content = this.valueAsString();
        if (this.cursorIdx != -1) {
            return content.substring(0, this.getSelectStartIdx());
        }
        return content;
    }

    String getSelectContent() {
        final content = this.valueAsString();
        if (this.cursorIdx != -1) {
            return content.substring(this.getSelectStartIdx(), this.getSelectEndIdx());
        }
        return "";
    }
    
    String getPostSelectContent() {
        final content = this.valueAsString();
        if (this.cursorIdx != -1) {
            return content.substring(this.getSelectEndIdx());
        }
        return "";
    }

    int getIdxOfRow(int targetRow) {
        int idx = 0;
        int row = 0;
        TextAreaLine? currentLine = this.firstLine;
        while (currentLine != null) {
            if (row == targetRow) {
                return idx;
            }
            idx += currentLine.text.length;
            if (currentLine.next != null) {
                idx += 1;
            }
            currentLine = currentLine.next;
            row++;
        }
        return idx;
    }

    void insert(String str) {
        final startIdx = this.getSelectStartIdx();
        Coord startCoord = this.getIdxCoords(startIdx);
        Coord endCoord = this.getIdxCoords(this.getSelectEndIdx());
        final isSingleLine = startCoord.row == endCoord.row;
        final startLine = this.getLineByRow(startCoord.row)!;
        final endLine = isSingleLine ? startLine : this.getLineByRow(endCoord.row)!;
        String prefix = startLine.text.substring(0, startCoord.col);
        String postfix = endLine.text.substring(endCoord.col);
        final strLines = str.split("\n");
        final nodeAfterEnd = endLine.next;

        startLine.text = prefix + strLines[0];
        var currentLine = startLine;
        for (int i = 1; i < strLines.length; i++) {
            final line = strLines[i];
            currentLine.next = new TextAreaLine(line, currentLine, null);
            currentLine = currentLine.next!;
        }
        // currentLine is now end
        currentLine.text += postfix;
        currentLine.next = nodeAfterEnd;
        if (nodeAfterEnd != null) {
            nodeAfterEnd.prev = currentLine;
        }
        
        this.cursorIdx = Math.min(this.valueAsString().length, startIdx + str.length);
        this.currLine = this.getLineByRow(this.getIdxCoords(this.cursorIdx).row);
        this.cursorLen = 0;

        // TODO: calculate the new line count more efficiently
        {
            this.lineCount = 0;
            TextAreaLine? currentLine = this.firstLine;
            while (currentLine != null) {
                this.lineCount++;
                if (currentLine.next == null) {
                    this.lastLine = currentLine;
                }
                currentLine = currentLine.next;
            }
        }
    }

    void delete(int dir) {
        late int start;
        late int end;

        if (this.cursorLen == 0) {
            if (dir < 0) {
                start = Math.max(0, this.getSelectStartIdx() - 1);
                end = this.getSelectEndIdx();
            } else /* if (dir > 0) */ {
                start = this.getSelectStartIdx();
                end = Math.min(this.valueAsString().length, this.getSelectEndIdx() + 1);
            }
        } else {
            start = this.getSelectStartIdx();
            end = this.getSelectEndIdx();
        }

        Coord startCoord = this.getIdxCoords(start);
        Coord endCoord = this.getIdxCoords(end);
        final isSingleLine = startCoord.row == endCoord.row;
        final startLine = this.getLineByRow(startCoord.row)!;
        final endLine = isSingleLine ? startLine : this.getLineByRow(endCoord.row)!;
        String prefix = startLine.text.substring(0, startCoord.col);
        String postfix = endLine.text.substring(endCoord.col);
        final nodeAfterEnd = endLine.next;

        startLine.text = prefix + postfix;
        startLine.next = nodeAfterEnd;
        if (nodeAfterEnd != null) {
            nodeAfterEnd.prev = startLine;
        }
        
        // if (
        //     (dir < 0 && this.cursorLen < 0) ||
        //     (dir > 0 && this.cursorLen < 0)
        // ) {
        //     this.cursorIdx -= end - start;
        //     this.cursorIdx = Math.min(this.valueAsString().length, this.cursorIdx);
        // }
        // if (dir < 0 && this.cursorLen == 0) {
        //     this.cursorIdx--;
        // }
        // this.cursorIdx = Math.max(0, this.cursorIdx);
        
        // way simplified of the above
        this.cursorIdx = start;
        this.currLine = startLine;

        this.cursorLen = 0;

        // TODO: calculate the new line count more efficiently
        {
            this.lineCount = 0;
            TextAreaLine? currentLine = this.firstLine;
            while (currentLine != null) {
                this.lineCount++;
                if (currentLine.next == null) {
                    this.lastLine = currentLine;
                }
                currentLine = currentLine.next;
            }
        }
    }

    int getCursorIndexAtMouse(int mouseX, int mouseY) {
        dl.font(this.style.font, this.style.fontSize);

        final textAscent = dl.textAscent();
        final textDescent = dl.textDescent();
        final lineHeight = dl.textLeading();

        final textX = this.x + this.style.paddingLeft;
        final startTextY = this.y + textAscent + textDescent;
        final boxHeight = this.height;
        final contentHeight = this.lineCount*lineHeight + textDescent;
        final scrollAmt = this.yScrollbar.value * (contentHeight - boxHeight);
        var baselineY = startTextY - scrollAmt;

        int globalIdxOfRow = 0;
        int rowIdx = 0;
        
        int closestRowIdx = -1;
        late TextAreaLine closestLine;
        TextAreaLine? currentLine = this.firstLine;
        while (currentLine != null) {
            final content = currentLine.text;
            final prevRowIdx = rowIdx - 1; // allowed go out of bounds
            final nextRowIdx = rowIdx + 1; // allowed go out of bounds
            final bottomOfPrevRow = startTextY - scrollAmt + lineHeight*prevRowIdx + textDescent;
            final topOfNextRow = startTextY - scrollAmt + lineHeight*nextRowIdx - textAscent;

            if (mouseY > bottomOfPrevRow && mouseY < topOfNextRow) {
                if (mouseY < baselineY) {
                    final topOfCurrRow = startTextY - scrollAmt + lineHeight*rowIdx - textAscent;
                    final middle = (bottomOfPrevRow + topOfCurrRow) / 2;
                    if (mouseY < middle) {
                        closestRowIdx = prevRowIdx;
                        if (prevRowIdx >= 0) {
                            closestLine = currentLine.prev!;
                            globalIdxOfRow -= currentLine.prev!.text.length + 1;
                        } else {
                            closestLine = currentLine;
                            // globalIdxOfRow = 0;
                        }
                    } else {
                        closestRowIdx = rowIdx;
                        closestLine = currentLine;
                    }
                } else {
                    final bottomOfCurrRow = startTextY - scrollAmt + lineHeight*rowIdx + textDescent;
                    final middle = (bottomOfCurrRow + topOfNextRow) / 2;

                    if (mouseY < middle) {
                        closestRowIdx = rowIdx;
                        closestLine = currentLine;
                    } else {
                        closestRowIdx = nextRowIdx;
                        if (nextRowIdx < this.lineCount) {
                            closestLine = currentLine.next!;
                            globalIdxOfRow += content.length + 1;
                        } else {
                            closestLine = currentLine;
                            globalIdxOfRow += content.length;
                        }
                    }
                }

                break;
            }

            // add string length plus newline
            if (currentLine.next != null) {
                globalIdxOfRow += content.length + 1;
            }
            baselineY += lineHeight;
            currentLine = currentLine.next;
            rowIdx++;
        }

        // if cursor is out of bounds then it hasn't moved
        if (closestRowIdx == -1) {
            if (mouseY < startTextY - scrollAmt) {
                return 0;
            } else {
                // TODO: optimize
                return this.valueAsString().length;
            }
        }

        // calc cursor index
        final closestLineWidth = dl.textWidth(closestLine.text);
        if (mouseX < textX) {
            return globalIdxOfRow;
        } else if (mouseX > textX + closestLineWidth) {
            return globalIdxOfRow + closestLine.text.length;
        }
        
        var lastX = textX;
        for (int i = 0; i < closestLine.text.length; i++) {
            final currentX = textX + dl.textWidth(closestLine.text.substring(0, i+1));
            final chWidth = currentX - lastX;
            final chCenterX = lastX + chWidth/2;
            if (mouseX < chCenterX) {
                return globalIdxOfRow + i;
            } else if (mouseX >= chCenterX && mouseX <= lastX + chWidth) {
                return globalIdxOfRow + i + 1;
            }
            lastX = currentX;
        }

        // handles zero width lines where mouseX == textX
        return globalIdxOfRow;
    }

    void scrollToCursor() {
        final cursorActiveEndIdx = this.cursorIdx + this.cursorLen;
        final cursorCoords = this.getIdxCoords(cursorActiveEndIdx);
        
        dl.font(this.style.font, this.style.fontSize);
        final textAscent = dl.textAscent();
        final textDescent = dl.textDescent();
        final lineHeight = dl.textLeading();

        final startTextX = this.x + this.style.paddingLeft;
        final startTextY = this.y + textAscent + textDescent;
        final boxHeight = this.height;
        final contentHeight = this.lineCount*lineHeight + textDescent;

        if (contentHeight < boxHeight) {
            return;
        }

        final scrollableDistance = contentHeight - boxHeight;
        final scrollTop = scrollableDistance * this.yScrollbar.targetValue;
        final scrollBottom = scrollTop + boxHeight;
        
        final lineCursorIsOn = this.getLineByRow(cursorCoords.row)!;
        final cursorX = this.x + this.style.paddingLeft + dl.textWidth(lineCursorIsOn.text.substring(0, cursorCoords.col));
        final cursorY = startTextY - scrollTop + lineHeight*cursorCoords.row;
        final cursorTop = cursorY - this.style.fontSize;
        final cursorBottom = cursorY - this.style.fontSize + this.style.fontSize * 1.3;

        
        double textY = startTextY - scrollTop;
    }

    void mousePressed(MouseEvent event, [bool useCapture=false]) {
        super.mousePressed(event, useCapture);

        if (!useCapture) {
            final mouseX = event.mouseX;
            final mouseY = event.mouseY;

            if (this.isPointInside(mouseX, mouseY)) {
                final now = DateTime.now().millisecondsSinceEpoch;            
                final prevCursorIdx = this.cursorIdx;

                final content = this.valueAsString();
                this.cursorIdx = getCursorIndexAtMouse(mouseX, mouseY);
                final row = this.getIdxCoords(this.cursorIdx).row;
                this.currLine = this.getLineByRow(row);

                this.cursorLen = 0;
                this.cursorBlinkTimer = now;

                // click in same spot as last
                if (this.cursorIdx != -1 && this.cursorIdx == prevCursorIdx) {
                    if (now - this.lastClicks[0] < 300 && this.lastClicks[0] - this.lastClicks[1] < 400) {
                        // triple click
                        if (this.currLine!.text.length > this.lineCount) {
                            // if there is more characters than lines, calculate index based on line
                            this.cursorIdx = this.getIdxOfRow(row);
                            this.cursorLen = this.currLine!.text.length;
                        } else {
                            // if there is more lines than characters, calculate index based on characters
                            final originalIdx = this.cursorIdx;
                            while (this.cursorIdx > 0) {
                                final c = content.codeUnitAt(this.cursorIdx-1);
                                if (c != 10) {
                                    this.cursorIdx--;
                                } else {
                                    break;
                                }
                            }
                            this.cursorLen = originalIdx - this.cursorIdx;
                            while (this.cursorIdx+this.cursorLen < content.length) {
                                final c = content.codeUnitAt(this.cursorIdx+this.cursorLen);
                                if (c != 10) {
                                    this.cursorLen++;
                                } else {
                                    break;
                                }
                            }
                        }
                    } else if (now - this.lastClicks[0] < 300) {
                        // double click
                        final originalIdx = this.cursorIdx;
                        while (this.cursorIdx > 0) {
                            final c = content.codeUnitAt(this.cursorIdx-1);
                            if (isCharCodeVarChar(c)) {
                                this.cursorIdx--;
                            } else {
                                break;
                            }
                        }
                        this.cursorLen = originalIdx - this.cursorIdx;
                        while (this.cursorIdx+this.cursorLen < content.length) {
                            final c = content.codeUnitAt(this.cursorIdx+this.cursorLen);
                            if (isCharCodeVarChar(c)) {
                                this.cursorLen++;
                            } else {
                                break;
                            }
                        }
                    }
                }

                this.lastClicks[1] = this.lastClicks[0];
                this.lastClicks[0] = now;
            } else {
                this.cursorIdx = -1;
                this.currLine = null;
                this.cursorLen = 0;
            }
        }
    }
    
    void mouseDragged(MouseEvent event, [bool useCapture=false]) {
        super.mouseDragged(event, useCapture);

        if (!useCapture) {
            final mouseX = event.mouseX;
            final mouseY = event.mouseY;

            if (this.isPointInside(mouseX, mouseY)) {
                final now = DateTime.now().millisecondsSinceEpoch;
                
                // so that the full select works even if the user slightly drags their mouse after
                // clicking on the text box 
                if (now - this.lastClicks[0] > 100) {
                    final selectTo = getCursorIndexAtMouse(mouseX, mouseY);
                    this.cursorLen = selectTo - this.cursorIdx;
                    this.cursorBlinkTimer = now;
                }
            }
        }
    }

    void mouseScrolled(MouseEvent event, [bool useCapture=false]) {
        super.mouseScrolled(event, useCapture);

        if (!useCapture) {
            if (this.isPointInside(event.mouseX, event.mouseY)) {
                this.xScrollbar.targetValue = dl.constrain(this.xScrollbar.targetValue + event.scrollX / this.lineCount, 0, 1).toDouble();
                this.yScrollbar.targetValue = dl.constrain(this.yScrollbar.targetValue - event.scrollY / this.lineCount, 0, 1).toDouble();
            }
        }
    }

    void keyPressed(KeyboardEvent event, [bool useCapture=false]) {
        super.keyPressed(event, useCapture);

        if (!useCapture) {
            const MAX_CHAR_CODE = 1114111;
            
            // calc substrings
            if (this.cursorIdx != -1) {
                final now = DateTime.now().millisecondsSinceEpoch;
                
                final isCtrlPressed = KeyState.isCtrlPressed();
                final isShiftPressed = KeyState.isShiftPressed();
    // print(event.keyCode);
                if (event.keyCode == 120 && isCtrlPressed) {
                    // cut
                    final cString = cStringFromDartString(this.getSelectContent());
                    sdl.SDL_SetClipboardText(cString);
                    malloc.free(cString);
                    this.delete(-1);
                } else if (event.keyCode == 99 && isCtrlPressed) {
                    // copy
                    final cString = cStringFromDartString(this.getSelectContent());
                    sdl.SDL_SetClipboardText(cString);
                    malloc.free(cString);
                } else if (event.keyCode == 118 && isCtrlPressed) {
                    // paste
                    final hasClipboardText = sdl.SDL_HasClipboardText().value == 1;
                    if (hasClipboardText) {
                        ffi.Pointer<ffi.Char> charPtr = sdl.SDL_GetClipboardText();
                        String dartString = dartStringFromPtr(charPtr);
                        this.insert(dartString);
                        sdl.SDL_free(charPtr.cast());
                    }
                } else if (event.keyCode == 97 && isCtrlPressed) {
                    // select all
                    this.cursorIdx = 0;
                    this.cursorLen = this.valueAsString().length;
                    this.currLine = this.firstLine;
                } else if (event.keyCode == Key.LeftArrow && isCtrlPressed) {
                    if (this.currLine != null) {
                        final oldCursorActiveEndIdx = this.cursorIdx + this.cursorLen;
                        final cursorCoords = this.getIdxCoords(oldCursorActiveEndIdx);
                        final content = this.currLine!.text;

                        int col = cursorCoords.col;
                        if (col > 0) {
                            col--;
                        }

                        // skip whitespace
                        while (true) {
                            if (col-1 < 0) {
                                break;
                            }
                            final c = content[col - 1];
                            if (c != ' ' && c != '\t') {
                                break;
                            }
                            col--;
                        }

                        // skip to beginning of word
                        while (true) {
                            if (col-1 < 0) {
                                break;
                            }
                            final c = content.codeUnitAt(col - 1);
                            if (!isCharCodeVarChar(c)) {
                                break;
                            }
                            col--;
                        }

                        final delta = col - cursorCoords.col;
                        if (isShiftPressed) {
                            final newCursorActiveEndIdx = oldCursorActiveEndIdx + delta;
                            this.cursorLen = newCursorActiveEndIdx - this.cursorIdx;
                        } else {
                            this.cursorIdx += delta;
                            this.cursorLen = 0;
                        }
                    }
                    this.cursorBlinkTimer = now;
                } else if (event.keyCode == Key.RightArrow && isCtrlPressed) {
                    if (this.currLine != null) {
                        final oldCursorActiveEndIdx = this.cursorIdx + this.cursorLen;
                        final cursorCoords = this.getIdxCoords(oldCursorActiveEndIdx);
                        final content = this.currLine!.text;

                        int col = cursorCoords.col;
                        if (col < content.length) {
                            col++;
                        }

                        // skip whitespace
                        while (true) {
                            if (col >= content.length) {
                                break;
                            }
                            final c = content[col];
                            if (c != ' ' && c != '\t') {
                                break;
                            }
                            col++;
                        }

                        // skip to beginning of word
                        while (true) {
                            if (col >= content.length) {
                                break;
                            }
                            final c = content.codeUnitAt(col);
                            if (!isCharCodeVarChar(c)) {
                                break;
                            }
                            col++;
                        }

                        final delta = col - cursorCoords.col;
                        if (isShiftPressed) {
                            final newCursorActiveEndIdx = oldCursorActiveEndIdx + delta;
                            this.cursorLen = newCursorActiveEndIdx - this.cursorIdx;
                        } else {
                            this.cursorIdx += delta;
                            this.cursorLen = 0;
                        }
                    }
                    this.cursorBlinkTimer = now;
                } else if (!isCtrlPressed) {
                    if (event.keyCode == Key.Backspace) {
                        this.delete(-1);
                    } else if (event.keyCode == Key.Delete) {
                        this.delete(1);
                    } else if (event.keyCode == Key.Home) {
                        // Home
                        if (this.currLine != null) {
                            final coords = this.getIdxCoords(this.cursorIdx);
                            final content = this.currLine!.text;
                            int padding = 0;
                            while (padding < content.length && (content[padding] == ' ' || content[padding] == '\t')) {
                                padding++;
                            }
                            final change = coords.col - padding;
                            if (change > 0) {
                                this.cursorIdx -= change;
                            } else {
                                this.cursorIdx -= coords.col;
                            }
                        }
                    } else if (event.keyCode == Key.End) {
                        // End
                        if (this.currLine != null) {
                            final coords = this.getIdxCoords(this.cursorIdx);
                            final change = this.currLine!.text.length - coords.col;
                            this.cursorIdx += change;
                        }
                    } else if (event.keyCode == Key.LeftArrow) {
                        if (isShiftPressed) {
                            this.cursorLen--;
                            if (this.cursorIdx + this.cursorLen < 0) {
                                this.cursorLen = -this.cursorIdx;
                            }
                        } else {
                            if (this.cursorLen == 0) {
                                this.cursorIdx = Math.max(0, this.cursorIdx - 1);
                                this.currLine = this.getLineByRow(this.getIdxCoords(this.cursorIdx).row);
                            } else {
                                this.cursorIdx = this.getSelectStartIdx();
                                this.currLine = this.getLineByRow(this.getIdxCoords(this.cursorIdx).row);
                                this.cursorLen = 0;
                            }
                        }
                    } else if (event.keyCode == Key.RightArrow) {
                        if (isShiftPressed) {
                            this.cursorLen++;
                            if (this.cursorIdx + this.cursorLen > this.valueAsString().length) {
                                this.cursorLen = this.valueAsString().length - this.cursorIdx;
                            }
                        } else {
                            if (this.cursorLen == 0) {
                                this.cursorIdx = Math.min(this.valueAsString().length, this.cursorIdx + 1);
                                this.currLine = this.getLineByRow(this.getIdxCoords(this.cursorIdx).row);
                            } else {
                                this.cursorIdx = this.getSelectEndIdx();
                                this.currLine = this.getLineByRow(this.getIdxCoords(this.cursorIdx).row);
                                this.cursorLen = 0;
                            }
                        }
                    } else if (event.keyCode == Key.UpArrow) {
                        final oldCursorActiveEndIdx = this.cursorIdx + this.cursorLen;
                        final cursorCoords = this.getIdxCoords(oldCursorActiveEndIdx);
                        final prevLine = this.getLineByRow(cursorCoords.row - 1);
                        
                        // this only works for monospace fonts
                        int newCursorActiveEndIdx;
                        if (prevLine != null /* checks if new cursor row is in bounds*/) {
                            // +1 for newline char
                            newCursorActiveEndIdx = oldCursorActiveEndIdx - (cursorCoords.col + 1 + prevLine.text.length);
                            newCursorActiveEndIdx += Math.min(cursorCoords.col, prevLine.text.length);
                        } else {
                            newCursorActiveEndIdx = 0;
                        }

                        if (isShiftPressed) {
                            this.cursorLen -= oldCursorActiveEndIdx - newCursorActiveEndIdx;
                            if (this.cursorIdx + this.cursorLen < 0) {
                                this.cursorLen = -this.cursorIdx;
                            }
                        } else {
                            if (cursorCoords.row > 0) {
                                this.currLine = prevLine;
                            } else {
                                this.currLine = this.firstLine;
                            }
                            this.cursorIdx = newCursorActiveEndIdx;
                            this.cursorLen = 0;
                        }
                    } else if (event.keyCode == Key.DownArrow) {
                        final oldCursorActiveEndIdx = this.cursorIdx + this.cursorLen;
                        final cursorCoords = this.getIdxCoords(oldCursorActiveEndIdx);
                        final nextLine = this.getLineByRow(cursorCoords.row + 1);
                        
                        // this only works for monospace fonts
                        int newCursorActiveEndIdx;
                        if (nextLine != null /* checks if new cursor row is in bounds*/) {
                            // +1 for newline char
                            newCursorActiveEndIdx = oldCursorActiveEndIdx + (this.getLineByRow(cursorCoords.row)!.text.length - cursorCoords.col) + 1;
                            newCursorActiveEndIdx += Math.min(cursorCoords.col, nextLine.text.length);
                        } else {
                            newCursorActiveEndIdx = this.valueAsString().length;
                        }

                        if (isShiftPressed) {
                            this.cursorLen = newCursorActiveEndIdx - this.cursorIdx;
                            if (this.cursorIdx + this.cursorLen > this.valueAsString().length) {
                                this.cursorLen = this.valueAsString().length - this.cursorIdx;
                            }
                        } else {
                            if (cursorCoords.row < this.lineCount - 1) {
                                this.currLine = nextLine;
                            } else {
                                this.currLine = this.lastLine;
                            }
                            this.cursorIdx = newCursorActiveEndIdx;
                            this.cursorLen = 0;
                        }
                    } else if (event.keyCode == Key.Enter) {
                        this.insert("\n");
                    } else if (event.keyCode <= MAX_CHAR_CODE) {
                        late String key;
                        if (isShiftPressed) {
                            if (event.keyCode >= 97 && event.keyCode <= 122) {
                                key = String.fromCharCode(event.keyCode - 32);
                            } else {
                                final shiftedKeyCode = shiftMap[event.keyCode];
                                key = String.fromCharCode(shiftedKeyCode == -1 ? event.keyCode : shiftedKeyCode);
                            }
                        } else {
                            key = String.fromCharCode(event.keyCode);
                        }
                        this.insert(key);
                    }
                    this.cursorBlinkTimer = now;
                }
            }
        }
    }

    // void update(Object? options) {
    //     super.update(null);

        
    // }
}