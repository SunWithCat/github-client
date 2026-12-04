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

  static const _stepDuration = Duration(milliseconds: 650);
  static final double _stepSeconds =
      _stepDuration.inMicroseconds / Duration.microsecondsPerSecond;

  static final _morphSimulation = SpringSimulation(_morphSpring, 0.0, 1.0, 0.0);

  late final AnimationController _rotationController;
  late final AnimationController _morphController;
  late final Listenable _mergedAnimation;
  final Path _reusablePath = Path();

  int _stepCount = 0;

  @override
  void initState() {
    super.initState();
    _rotationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4666),
    )..repeat();

    _morphController = AnimationController(
      vsync: this,
      duration: _stepDuration,
      animationBehavior: AnimationBehavior.preserve,
    )..addStatusListener(_onMorphStatus);
    _mergedAnimation = Listenable.merge([
      _rotationController,
      _morphController,
    ]);

    _morphController.forward();
  }

  void _onMorphStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    _stepCount++;
    _morphController.forward(from: 0.0);
  }

  double _morphProgress() =>
      _morphSimulation.x(_morphController.value * _stepSeconds);

  Morph _currentMorph() => _morphs[_stepCount % _morphs.length];

  double _currentRotation(double progress) =>
      _rotationController.value * 2 * math.pi +
      ((_stepCount % 4) + progress) * (math.pi / 2);

  @override
  void dispose() {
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
      child: CustomPaint(
        size: Size.square(shapeSize),
        painter: _MorphLoadingPainter(
          repaint: _mergedAnimation,
          morph: _currentMorph,
          progress: _morphProgress,
          rotation: _currentRotation,
          color: activeColor,
          path: _reusablePath,
        ),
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
  final ValueGetter<Morph> morph;
  final ValueGetter<double> progress;
  final double Function(double progress) rotation;
  final Color color;
  final Path path;
  final Paint _paint;

  _MorphLoadingPainter({
    required Listenable repaint,
    required this.morph,
    required this.progress,
    required this.rotation,
    required this.color,
    required this.path,
  }) : _paint = Paint()
         ..color = color
         ..style = PaintingStyle.fill
         ..isAntiAlias = true,
       super(repaint: repaint);

  @override
  void paint(Canvas canvas, Size size) {
    final side = math.min(size.width, size.height);
    final t = progress();
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.rotate(rotation(t));
    canvas.scale(side, side);
    // 把圆心移到原点再绘制
    canvas.translate(-0.5, -0.5);

    morph().toPath(progress: t.clamp(-0.15, 1.15), path: path);

    canvas.drawPath(path, _paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _MorphLoadingPainter oldDelegate) {
    return oldDelegate.color != color ||
        oldDelegate.path != path ||
        oldDelegate.morph != morph ||
        oldDelegate.progress != progress ||
        oldDelegate.rotation != rotation;
  }
}
