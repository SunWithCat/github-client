import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:material_new_shapes/material_new_shapes.dart';

class ExpressiveLoadingIndicator extends StatefulWidget {
  /// 整体尺寸
  final double size;

  /// 变形图形颜色（默认取主题色）
  final Color? color;

  /// 是否显示圆形底托
  final bool contained;

  /// 底托背景色
  final Color? containerColor;

  const ExpressiveLoadingIndicator({
    super.key,
    this.size = 44.0,
    this.color,
    this.contained = false,
    this.containerColor,
  });

  @override
  State<ExpressiveLoadingIndicator> createState() =>
      _ExpressiveLoadingIndicatorState();
}

class _ExpressiveLoadingIndicatorState extends State<ExpressiveLoadingIndicator>
    with TickerProviderStateMixin {
  static final List<RoundedPolygon> _shapes = [
    MaterialShapes.softBurst,
    MaterialShapes.cookie9Sided,
    MaterialShapes.pentagon,
    MaterialShapes.pill,
    MaterialShapes.sunny,
    MaterialShapes.cookie4Sided,
    MaterialShapes.oval,
  ];

  static final List<Morph> _morphs = [
    for (int i = 0; i < _shapes.length; i++)
      Morph(_shapes[i], _shapes[(i + 1) % _shapes.length]),
  ];

  static const _morphSpring = SpringDescription(
    mass: 1.0,
    stiffness: 200.0,
    damping: 17.0,
  );

  late final AnimationController _rotationController;
  late final AnimationController _morphController;
  late final Listenable _mergedAnimation;
  final Path _reusablePath = Path();

  Timer? _stepTimer;
  int _stepCount = 0;

  @override
  void initState() {
    super.initState();
    _rotationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4666),
    )..repeat();

    _morphController = AnimationController.unbounded(vsync: this, value: 0.0);
    _mergedAnimation = Listenable.merge([
      _rotationController,
      _morphController,
    ]);

    _startMorph();
    _stepTimer = Timer.periodic(const Duration(milliseconds: 650), (_) {
      if (!mounted) return;
      _stepCount++;
      _startMorph();
    });
  }

  void _startMorph() {
    _morphController.value = 0.0;
    _morphController.animateWith(SpringSimulation(_morphSpring, 0.0, 1.0, 0.0));
  }

  @override
  void dispose() {
    _stepTimer?.cancel();
    _rotationController.dispose();
    _morphController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final activeColor =
        widget.color ??
        (widget.contained
            ? colorScheme.onPrimaryContainer
            : colorScheme.primary);
    final shapeSize = widget.contained ? widget.size * 0.72 : widget.size;

    final morphWidget = RepaintBoundary(
      child: AnimatedBuilder(
        animation: _mergedAnimation,
        builder: (context, _) {
          final progress = _morphController.value;
          final morph = _morphs[_stepCount % _morphs.length];
          final totalRotation =
              _rotationController.value * 2 * math.pi +
              ((_stepCount % 4) + progress) * (math.pi / 2);

          return CustomPaint(
            size: Size.square(shapeSize),
            painter: _MorphLoadingPainter(
              morph: morph,
              progress: progress,
              rotation: totalRotation,
              color: activeColor,
              path: _reusablePath,
            ),
          );
        },
      ),
    );

    return Semantics(
      label: '加载中',
      child: widget.contained
          ? Container(
              width: widget.size,
              height: widget.size,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: widget.containerColor ?? colorScheme.primaryContainer,
                shape: BoxShape.circle,
              ),
              child: morphWidget,
            )
          : morphWidget,
    );
  }
}

class _MorphLoadingPainter extends CustomPainter {
  final Morph morph;
  final double progress;
  final double rotation;
  final Color color;
  final Path path;

  _MorphLoadingPainter({
    required this.morph,
    required this.progress,
    required this.rotation,
    required this.color,
    required this.path,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final side = math.min(size.width, size.height);
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.rotate(rotation);
    canvas.scale(side, side);
    // 把圆心移到原点再绘制
    canvas.translate(-0.5, -0.5);

    morph.toPath(progress: progress.clamp(-0.15, 1.15), path: path);

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    canvas.drawPath(path, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _MorphLoadingPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.rotation != rotation ||
        oldDelegate.color != color ||
        oldDelegate.morph != morph;
  }
}
