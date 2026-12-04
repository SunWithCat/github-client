import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ghclient/common/widgets/skeleton_loader.dart';

Finder _firstSkeletonBox() => find
    .descendant(
      of: find.byType(SkeletonLoader),
      matching: find.byWidgetPredicate(
        (w) => w is Container && w.decoration is BoxDecoration,
      ),
    )
    .first;

Widget _app(Widget child) => MaterialApp(home: Scaffold(body: child));

void main() {
  for (final type in SkeletonType.values) {
    testWidgets('$type 动画推进时不重建骨架子树，动画仍在运行', (tester) async {
      await tester.pumpWidget(_app(SkeletonLoader(type: type, itemCount: 3)));
      final boxBefore = tester.widget(_firstSkeletonBox());

      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 500));

      expect(identical(boxBefore, tester.widget(_firstSkeletonBox())), isTrue);
      expect(tester.binding.hasScheduledFrame, isTrue);
    });
  }

  testWidgets('透明度从 0.55 起步并随时间在 0.85 内变化', (tester) async {
    await tester.pumpWidget(_app(const SkeletonLoader(type: SkeletonType.card)));
    final fade = tester.widget<FadeTransition>(
      find
          .descendant(
            of: find.byType(SkeletonLoader),
            matching: find.byType(FadeTransition),
          )
          .first,
    );
    final start = fade.opacity.value;
    expect(start, closeTo(0.55, 1e-9));

    await tester.pump(const Duration(milliseconds: 750));
    final mid = fade.opacity.value;
    expect(mid, greaterThan(start));
    expect(mid, lessThanOrEqualTo(0.85));
  });

  testWidgets('TickerMode 关闭时后台不重建、不请求帧', (tester) async {
    await tester.pumpWidget(
      _app(
        const TickerMode(
          enabled: false,
          child: SkeletonLoader(type: SkeletonType.overview),
        ),
      ),
    );
    await tester.pump();
    final boxBefore = tester.widget(_firstSkeletonBox());
    expect(tester.binding.hasScheduledFrame, isFalse);

    await tester.binding.delayed(const Duration(seconds: 2));
    expect(tester.binding.hasScheduledFrame, isFalse);

    await tester.pump(const Duration(seconds: 2));
    expect(identical(boxBefore, tester.widget(_firstSkeletonBox())), isTrue);
  });
}
