import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_notes/ui/caret_handle.dart';

void main() {
  testWidgets('拖曳游標把手可以把游標移到最前面', (tester) async {
    final controller = QuillController(
      document: Document()..insert(0, '希望能有文字放大的功能'),
      selection: const TextSelection.collapsed(offset: 0),
    );
    final focus = FocusNode();
    final scroll = ScrollController();
    final key = GlobalKey<EditorState>();
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: const [FlutterQuillLocalizations.delegate],
      home: Scaffold(
        body: DraggableCaretHandle(
          controller: controller,
          editorKey: key,
          focusNode: focus,
          scrollController: scroll,
          child: QuillEditor(
            controller: controller,
            focusNode: focus,
            scrollController: scroll,
            config: QuillEditorConfig(editorKey: key, expands: true),
          ),
        ),
      ),
    ));

    // 點在文字中間附近。
    final render = key.currentState!.renderEditor;
    final mid = render.localToGlobal(render.getLocalRectForCaret(const TextPosition(offset: 6)).center);
    await tester.tapAt(mid);
    await tester.pumpAndSettle(const Duration(milliseconds: 500));
    expect(controller.selection.isCollapsed, isTrue);
    expect(controller.selection.baseOffset, greaterThan(2));

    final handle = find.descendant(of: find.byType(DraggableCaretHandle), matching: find.byType(GestureDetector)).last;
    expect(handle, findsOneWidget);

    // 把把手往左拖到最前面。
    await tester.drag(handle, const Offset(-600, 0));
    await tester.pump();
    expect(controller.selection, const TextSelection.collapsed(offset: 0));

    // 打字後把手收起來。
    controller.replaceText(0, 0, 'A', const TextSelection.collapsed(offset: 1));
    await tester.pump();
    await tester.pump();
    expect(find.descendant(of: find.byType(DraggableCaretHandle), matching: find.byType(GestureDetector)), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 6));
  });
}
