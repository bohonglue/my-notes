import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/settings_store.dart';

/// 依設定的倍率放大／縮小整個 app 的文字（乘在系統字級上）。
class AppTextScale extends StatelessWidget {
  const AppTextScale({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scale = context.select<SettingsStore, double>((s) => s.textScale);
    final mq = MediaQuery.of(context);
    // 系統字級若是非線性的，取一般內文大小的倍率來近似。
    final system = mq.textScaler.scale(14) / 14;
    return MediaQuery(
      data: mq.copyWith(textScaler: TextScaler.linear(system * scale)),
      child: child,
    );
  }
}

/// 「文字大小」滑桿：拖動時即時預覽，放開才存檔。
class TextSizeSlider extends StatelessWidget {
  const TextSizeSlider({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<SettingsStore>();
    return Row(children: [
      IconButton(
        tooltip: '縮小',
        icon: const Icon(Icons.text_decrease),
        onPressed: () => s.setTextScale(s.textScale - 0.1),
      ),
      Expanded(
        child: Slider(
          value: s.textScale,
          min: SettingsStore.minTextScale,
          max: SettingsStore.maxTextScale,
          divisions: 12,
          label: '${(s.textScale * 100).round()}%',
          onChanged: (v) => s.setTextScale(v, persist: false),
          onChangeEnd: (v) => s.setTextScale(v),
        ),
      ),
      IconButton(
        tooltip: '放大',
        icon: const Icon(Icons.text_increase),
        onPressed: () => s.setTextScale(s.textScale + 0.1),
      ),
      SizedBox(
        width: 56,
        child: Text('${(s.textScale * 100).round()}%', textAlign: TextAlign.center),
      ),
    ]);
  }
}

/// 從編輯畫面叫出的文字大小調整面板。
Future<void> showTextSizeSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('文字大小', style: Theme.of(ctx).textTheme.titleMedium),
          const SizedBox(height: 8),
          const TextSizeSlider(),
          TextButton(
            onPressed: () => ctx.read<SettingsStore>().setTextScale(1.0),
            child: const Text('恢復預設'),
          ),
        ]),
      ),
    ),
  );
}
