import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghclient/common/widgets/expressive_loading_indicator.dart';

Finder _indicatorPaint() => find.descendant(
  of: find.byType(ExpressiveLoadingIndicator),
  matching: find.byWidgetPredicate(
    (w) => w is CustomPaint && w.painter != null,
  ),
);

void main() {
  testWidgets('TickerMode 关闭时后台不再唤醒帧调度', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: TickerMode(
          enabled: false,
          child: Center(child: ExpressiveLoadingIndicator()),
        ),
      ),
    );
    await tester.pump();
    expect(tester.binding.hasScheduledFrame, isFalse);

    // 只推进假时钟、不主动 pump 帧，观察是否有东西在后台请求新帧
    await tester.binding.delayed(const Duration(seconds: 2));
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('动画推进时不重建 CustomPaint / Painter', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Center(child: ExpressiveLoadingIndicator())),
    );
    final before = tester.widget<CustomPaint>(_indicatorPaint()).painter;

    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 700));

    final after = tester.widget<CustomPaint>(_indicatorPaint()).painter;
    expect(identical(before, after), isTrue);
    // 动画本身仍在运行
    expect(tester.binding.hasScheduledFrame, isTrue);
  });
}
