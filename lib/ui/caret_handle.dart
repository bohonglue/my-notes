import 'dart:async';

import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';

/// 在 Quill 編輯器的游標下方加一個可以拖曳的水滴把手（像 Android 一般輸入框那樣），
/// 按住拖動就能把游標移到任何位置，例如拉到最前面打字。
///
/// flutter_quill 只有在「選取文字」時才有把手，游標本身沒有，所以這裡自己畫一個。
class DraggableCaretHandle extends StatefulWidget {
  const DraggableCaretHandle({
    super.key,
    required this.controller,
    required this.editorKey,
    required this.focusNode,
    required this.scrollController,
    required this.child,
  });

  final QuillController controller;
  final GlobalKey<EditorState> editorKey;
  final FocusNode focusNode;
  final ScrollController scrollController;

  /// 編輯器本體。
  final Widget child;

  @override
  State<DraggableCaretHandle> createState() => _DraggableCaretHandleState();
}

class _DraggableCaretHandleState extends State<DraggableCaretHandle> with WidgetsBindingObserver {
  /// 沒有動作多久後把手自動收起來（跟 Android 一樣）。
  static const _autoHide = Duration(seconds: 5);

  bool _visible = false;
  bool _dragging = false;

  /// 游標底部中央，相對於這個 widget 的座標。
  Offset? _caretBottom;
  double _lineHeight = 20;

  /// 拖曳時手指和游標底部的距離，讓游標不會被手指擋住。
  Offset _dragDelta = Offset.zero;

  late int _lastLength;
  late TextSelection _lastSelection;
  Timer? _hideTimer;

  QuillController get _c => widget.controller;

  @override
  void initState() {
    super.initState();
    _lastLength = _c.document.length;
    _lastSelection = _c.selection;
    _c.addListener(_onControllerChanged);
    widget.focusNode.addListener(_onFocusChanged);
    widget.scrollController.addListener(_scheduleUpdate);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    _c.removeListener(_onControllerChanged);
    widget.focusNode.removeListener(_onFocusChanged);
    widget.scrollController.removeListener(_scheduleUpdate);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeMetrics() => _scheduleUpdate(); // 鍵盤彈出／收起、視窗大小改變

  bool get _canShow =>
      !_c.readOnly && widget.focusNode.hasFocus && _c.selection.isValid && _c.selection.isCollapsed;

  void _onControllerChanged() {
    final length = _c.document.length;
    final typed = length != _lastLength;
    final moved = _c.selection != _lastSelection;
    _lastLength = length;
    _lastSelection = _c.selection;
    if (_dragging) {
      _scheduleUpdate();
    } else if (typed) {
      // 打字時先收起來，避免擋住正在輸入的字。
      _setVisible(false);
    } else if (moved) {
      // 點一下換位置 → 顯示把手。
      _setVisible(_canShow);
    }
  }

  void _onFocusChanged() => _setVisible(_canShow);

  void _setVisible(bool v) {
    _hideTimer?.cancel();
    if (v) _hideTimer = Timer(_autoHide, () => _setVisible(false));
    if (_visible != v) setState(() => _visible = v);
    _scheduleUpdate();
  }

  void _scheduleUpdate() {
    WidgetsBinding.instance.addPostFrameCallback((_) => _updatePosition());
  }

  RenderEditor? get _render => widget.editorKey.currentState?.renderEditor;

  void _updatePosition() {
    if (!mounted) return;
    Offset? pos;
    var lineHeight = _lineHeight;
    final render = _render;
    final box = context.findRenderObject() as RenderBox?;
    if (_visible && _canShow && render != null && render.attached && box != null && box.hasSize) {
      final position = TextPosition(offset: _c.selection.baseOffset);
      final caret = render.getLocalRectForCaret(position);
      lineHeight = render.preferredLineHeight(position);
      final local = box.globalToLocal(render.localToGlobal(caret.bottomCenter));
      // 游標被捲到看不到的地方就不畫把手。
      if (local.dy >= 0 && local.dy <= box.size.height + 1) pos = local;
    }
    if (pos != _caretBottom || lineHeight != _lineHeight) {
      setState(() {
        _caretBottom = pos;
        _lineHeight = lineHeight;
      });
    }
  }

  void _onDragStart(DragStartDetails d) {
    _hideTimer?.cancel();
    _dragging = true;
    final box = context.findRenderObject() as RenderBox;
    _dragDelta = box.localToGlobal(_caretBottom!) - d.globalPosition;
  }

  void _onDragUpdate(DragUpdateDetails d) {
    final render = _render;
    if (render == null) return;
    // 對準游標那一行的中間，比較不會跳到上下行。
    final target = d.globalPosition + _dragDelta - Offset(0, _lineHeight / 2);
    final pos = render.getPositionForOffset(target);
    if (pos.offset != _c.selection.baseOffset || !_c.selection.isCollapsed) {
      _c.updateSelection(TextSelection.collapsed(offset: pos.offset), ChangeSource.local);
    }
  }

  void _onDragEnd([Object? _]) {
    _dragging = false;
    _setVisible(_canShow);
  }

  @override
  Widget build(BuildContext context) {
    final caret = _caretBottom;
    final controls = materialTextSelectionControls;
    final size = controls.getHandleSize(_lineHeight);
    final anchor = controls.getHandleAnchor(TextSelectionHandleType.collapsed, _lineHeight);
    // 觸控範圍至少 48x48，手指比較好抓。
    const touch = 48.0;
    final padX = (touch - size.width).clamp(0.0, touch) / 2;
    final padY = (touch - size.height).clamp(0.0, touch) / 2;

    return Stack(
      clipBehavior: Clip.hardEdge,
      children: [
        widget.child,
        if (_visible && caret != null)
          Positioned(
            left: caret.dx - anchor.dx - padX,
            top: caret.dy - anchor.dy - padY,
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              dragStartBehavior: DragStartBehavior.down,
              onPanStart: _onDragStart,
              onPanUpdate: _onDragUpdate,
              onPanEnd: _onDragEnd,
              onPanCancel: _onDragEnd,
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: padX, vertical: padY),
                child: SizedBox.fromSize(
                  size: size,
                  child: controls.buildHandle(context, TextSelectionHandleType.collapsed, _lineHeight),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
