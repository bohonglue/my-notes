import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html;

/// 把 Keep My Notes 的 HTML 內容（Android Html.toHtml 的格式）轉成 Quill Delta。
///
/// 支援：p、br、b/strong、i/em、u、strike/del/s、span style="background-color"、
/// span style="color"、img id="…"（轉成 attachment:… 的圖片）。
/// [imageSource] 把 img 的 id 轉成 Delta 裡的圖片來源；回傳 null 代表略過該圖片。
List<Map<String, dynamic>> htmlToDelta(String source, {String? Function(String imgId)? imageSource}) {
  final ops = <Map<String, dynamic>>[];

  void insert(Object value, Map<String, dynamic> attrs) {
    if (value is String) {
      if (value.isEmpty) return;
      // 跟上一個同樣格式的文字合併
      if (ops.isNotEmpty && ops.last['insert'] is String && _sameAttrs(ops.last['attributes'], attrs)) {
        ops.last['insert'] = (ops.last['insert'] as String) + value;
        return;
      }
    }
    ops.add({'insert': value, if (attrs.isNotEmpty) 'attributes': Map.of(attrs)});
  }

  void newline() => insert('\n', const {});
  var paragraphs = 0;

  void walk(dom.Node node, Map<String, dynamic> attrs) {
    if (node is dom.Text) {
      // Html.toHtml 會在 <br> 後面加真正的換行字元，那只是排版用的，忽略。
      insert(node.text.replaceAll('\n', ''), attrs);
      return;
    }
    if (node is! dom.Element) {
      for (final c in node.nodes) {
        walk(c, attrs);
      }
      return;
    }
    final tag = node.localName;
    final a = Map<String, dynamic>.of(attrs);
    if (tag == 'p') {
      // Android 的 Html.toHtml：文字裡的一個換行是 <br>，兩個換行（也就是中間空一行）
      // 才會分成新的 <p>。所以段落之間要還原成「換行＋空行」。
      if (paragraphs > 0) insert('\n\n', const {});
      paragraphs++;
    }
    switch (tag) {
      case 'br':
        newline();
        return;
      case 'img':
        final id = node.attributes['id'] ?? node.attributes['src'];
        final src = id == null ? null : (imageSource == null ? id : imageSource(id));
        if (src != null) {
          insert({'image': src}, const {});
        }
        return;
      case 'b' || 'strong':
        a['bold'] = true;
      case 'i' || 'em' || 'cite' || 'dfn':
        a['italic'] = true;
      case 'u':
        a['underline'] = true;
      case 'strike' || 'del' || 's':
        a['strike'] = true;
      case 'span' || 'font':
        final style = node.attributes['style'] ?? '';
        final bg = RegExp(r'background-color\s*:\s*(#[0-9a-fA-F]{6})').firstMatch(style);
        if (bg != null) a['background'] = bg.group(1)!.toLowerCase();
        final fg = RegExp(r'(?<![-\w])color\s*:\s*(#[0-9a-fA-F]{6})').firstMatch(style);
        if (fg != null) a['color'] = fg.group(1)!.toLowerCase();
        final fontColor = node.attributes['color'];
        if (fontColor != null && fontColor.startsWith('#')) a['color'] = fontColor.toLowerCase();
    }
    for (final c in node.nodes) {
      walk(c, a);
    }
    if (tag == 'div' || tag == 'li') {
      final last = ops.isEmpty ? null : ops.last['insert'];
      if (!(last is String && last.endsWith('\n'))) newline();
    }
  }

  final doc = html.parseFragment(source);
  walk(doc, const {});

  // 拿掉結尾多餘的換行，再補上 Quill 文件規定的最後一個換行。
  while (ops.isNotEmpty && ops.last['insert'] is String) {
    final t = (ops.last['insert'] as String).replaceFirst(RegExp(r'\n+$'), '');
    if (t.isEmpty) {
      ops.removeLast();
    } else {
      ops.last['insert'] = t;
      break;
    }
  }
  newline();
  return ops;
}

/// Delta 的純文字（給搜尋和卡片預覽用）。
String deltaPlainText(List<Map<String, dynamic>> ops) =>
    ops.map((o) => o['insert'] is String ? o['insert'] as String : '').join().trim();

bool _sameAttrs(Object? a, Map<String, dynamic> b) {
  final m = (a as Map<String, dynamic>?) ?? const {};
  if (m.length != b.length) return false;
  for (final e in b.entries) {
    if (m[e.key] != e.value) return false;
  }
  return true;
}
