import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_octicons/flutter_octicons.dart';
import 'package:ghclient/theme/theme.dart';

enum ToastType { success, error, info, warning }

class ToastUtils {
  static const int _maxVisibleCount = 3;

  static OverlayEntry? _hostEntry;
  static GlobalKey<_TopToastHostState>? _hostKey;
  static int _nextId = 0;

  static void show(
    BuildContext context, {
    required String message,
    ToastType type = ToastType.info,
    Duration duration = const Duration(seconds: 2),
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;

    switch (type) {
      case ToastType.success:
        HapticFeedback.selectionClick();
      case ToastType.error:
      case ToastType.warning:
        HapticFeedback.lightImpact();
      case ToastType.info:
        break;
    }

    final item = _ToastItemData(
      id: ++_nextId,
      message: message,
      type: type,
      duration: duration,
      actionLabel: actionLabel,
      onAction: onAction,
    );

    if (_hostEntry == null ||
        !_hostEntry!.mounted ||
        _hostKey?.currentState == null) {
      _removeHost();
      final key = GlobalKey<_TopToastHostState>();
      _hostKey = key;
      _hostEntry = OverlayEntry(
        builder: (_) => _TopToastHost(
          key: key,
          initialItem: item,
          maxVisibleCount: _maxVisibleCount,
          onAllDismissed: _removeHost,
          onHostDisposed: (disposedKey) {
            if (_hostKey == disposedKey) {
              _hostKey = null;
              _hostEntry = null;
            }
          },
        ),
      );
      overlay.insert(_hostEntry!);
    } else {
      _hostKey!.currentState!.enqueue(item);
    }
  }

  /// 平滑关闭当前展示中的全部 Toast
  static void clear() {
    _hostKey?.currentState?.dismissAll();
  }

  static void _removeHost() {
    final entry = _hostEntry;
    _hostEntry = null;
    _hostKey = null;
    if (entry != null && entry.mounted) {
      entry.remove();
    }
  }
}

class _ToastItemData {
  final int id;
  final String message;
  final ToastType type;
  final Duration duration;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _ToastItemData({
    required this.id,
    required this.message,
    required this.type,
    required this.duration,
    this.actionLabel,
    this.onAction,
  });
}

class _TopToastHost extends StatefulWidget {
  final _ToastItemData initialItem;
  final int maxVisibleCount;
  final VoidCallback onAllDismissed;
  final ValueChanged<Key?> onHostDisposed;

  const _TopToastHost({
    super.key,
    required this.initialItem,
    required this.maxVisibleCount,
    required this.onAllDismissed,
    required this.onHostDisposed,
  });

  @override
  State<_TopToastHost> createState() => _TopToastHostState();
}

class _TopToastHostState extends State<_TopToastHost> {
  // 索引 0 为最新弹出的 Toast（绘制在最上层）
  final List<_ToastItemData> _items = [];
  final Set<int> _dismissingIds = {};
  bool _isHovered = false;

  @override
  void initState() {
    super.initState();
    _items.add(widget.initialItem);
  }

  void enqueue(_ToastItemData item) {
    if (!mounted) return;
    setState(() {
      _items.insert(0, item);
      final active = _items
          .where((e) => !_dismissingIds.contains(e.id))
          .toList();
      if (active.length > widget.maxVisibleCount) {
        _dismissingIds.add(active.last.id);
      }
    });
  }

  void dismissAll() {
    if (!mounted) return;
    setState(() {
      for (final item in _items) {
        _dismissingIds.add(item.id);
      }
    });
  }

  void _requestDismiss(int id) {
    if (!mounted || _dismissingIds.contains(id)) return;
    setState(() {
      _dismissingIds.add(id);
    });
  }

  void _onExitComplete(int id) {
    if (!mounted) return;
    setState(() {
      _items.removeWhere((e) => e.id == id);
      _dismissingIds.remove(id);
    });
    if (_items.isEmpty) {
      widget.onAllDismissed();
    }
  }

  @override
  void dispose() {
    widget.onHostDisposed(widget.key);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final activeIds = _items
        .where((e) => !_dismissingIds.contains(e.id))
        .map((e) => e.id)
        .toList();

    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.only(top: 10, left: 16, right: 16),
          child: MouseRegion(
            opaque: false,
            onEnter: (_) => setState(() => _isHovered = true),
            onExit: (_) => setState(() => _isHovered = false),
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.topCenter,
              children: [
                for (final item in _items.reversed)
                  _SonnerToastCard(
                    key: ValueKey(item.id),
                    data: item,
                    stackIndex: activeIds.indexOf(item.id),
                    expanded: _isHovered && activeIds.length > 1,
                    pauseAutoDismiss: _isHovered,
                    isDismissing: _dismissingIds.contains(item.id),
                    onRequestDismiss: () => _requestDismiss(item.id),
                    onExitComplete: () => _onExitComplete(item.id),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SonnerToastCard extends StatefulWidget {
  final _ToastItemData data;

  /// 在活跃叠层中的深度序号
  final int stackIndex;
  final bool expanded;
  final bool pauseAutoDismiss;
  final bool isDismissing;
  final VoidCallback onRequestDismiss;
  final VoidCallback onExitComplete;

  const _SonnerToastCard({
    super.key,
    required this.data,
    required this.stackIndex,
    required this.expanded,
    required this.pauseAutoDismiss,
    required this.isDismissing,
    required this.onRequestDismiss,
    required this.onExitComplete,
  });

  @override
  State<_SonnerToastCard> createState() => _SonnerToastCardState();
}

class _SonnerToastCardState extends State<_SonnerToastCard>
    with TickerProviderStateMixin {
  // 轻盈过冲，干脆收束
  static const _enterSpring = SpringDescription(
    mass: 1.0,
    stiffness: 380.0,
    damping: 24.0,
  );
  static const _reboundSpring = SpringDescription(
    mass: 1.0,
    stiffness: 420.0,
    damping: 28.0,
  );
  static const _exitDuration = Duration(milliseconds: 180);

  late final AnimationController _enterController;
  late final AnimationController _exitController;
  late final AnimationController _reboundController;
  late final Listenable _motionListenable;

  Timer? _dismissTimer;
  late Duration _remainingDuration;
  DateTime? _timerStartedAt;

  late int _effectiveStackIndex;
  double _rawDragY = 0;
  double _dragOffsetY = 0;
  bool _isDragging = false;
  bool _exitedBySwipe = false;
  bool _exitStarted = false;

  @override
  void initState() {
    super.initState();
    _effectiveStackIndex = widget.stackIndex < 0 ? 0 : widget.stackIndex;
    _remainingDuration = widget.data.duration;

    _enterController = AnimationController.unbounded(vsync: this, value: 0.0)
      ..animateWith(SpringSimulation(_enterSpring, 0.0, 1.0, 0.0));

    _exitController = AnimationController(vsync: this, duration: _exitDuration);
    _reboundController = AnimationController.unbounded(vsync: this, value: 0.0)
      ..addListener(() {
        if (!_isDragging && mounted) {
          setState(() => _dragOffsetY = _reboundController.value);
        }
      });

    _motionListenable = Listenable.merge([_enterController, _exitController]);

    if (!widget.pauseAutoDismiss) {
      _startDismissTimer();
    }
    if (widget.isDismissing) {
      _beginExit();
    }
  }

  @override
  void didUpdateWidget(covariant _SonnerToastCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.isDismissing && widget.stackIndex >= 0) {
      _effectiveStackIndex = widget.stackIndex;
    }

    if (widget.isDismissing && !_exitStarted) {
      _beginExit();
    } else if (!widget.isDismissing &&
        widget.pauseAutoDismiss != oldWidget.pauseAutoDismiss) {
      if (widget.pauseAutoDismiss) {
        _pauseDismissTimer();
      } else if (!_isDragging) {
        _startDismissTimer();
      }
    }
  }

  void _startDismissTimer() {
    _dismissTimer?.cancel();
    if (_exitStarted) return;
    if (_remainingDuration <= Duration.zero) {
      widget.onRequestDismiss();
      return;
    }
    _timerStartedAt = DateTime.now();
    _dismissTimer = Timer(_remainingDuration, () {
      if (mounted && !_exitStarted) {
        widget.onRequestDismiss();
      }
    });
  }

  void _pauseDismissTimer() {
    if (_dismissTimer != null && _timerStartedAt != null) {
      final elapsed = DateTime.now().difference(_timerStartedAt!);
      final next = _remainingDuration - elapsed;
      _remainingDuration = next.isNegative ? Duration.zero : next;
    }
    _dismissTimer?.cancel();
    _dismissTimer = null;
    _timerStartedAt = null;
  }

  void _beginExit() {
    if (_exitStarted) return;
    _exitStarted = true;
    _dismissTimer?.cancel();
    _dismissTimer = null;
    _exitController.forward().whenComplete(() {
      if (mounted) {
        widget.onExitComplete();
      }
    });
  }

  void _onVerticalDragStart(DragStartDetails details) {
    if (_exitStarted) return;
    _isDragging = true;
    _reboundController.stop();
    _rawDragY = _dragOffsetY;
    _pauseDismissTimer();
  }

  void _onVerticalDragUpdate(DragUpdateDetails details) {
    if (!_isDragging || _exitStarted) return;
    _rawDragY += details.delta.dy;
    setState(() {
      // 向上 1:1 跟手，向下施加柔和阻尼
      _dragOffsetY = _rawDragY < 0
          ? _rawDragY
          : (_rawDragY * 0.25).clamp(0.0, 22.0);
    });
  }

  void _onVerticalDragEnd(DragEndDetails details) {
    if (!_isDragging || _exitStarted) return;
    _isDragging = false;
    final velocity = details.primaryVelocity ?? 0;
    if (_dragOffsetY <= -22.0 || velocity < -300.0) {
      _exitedBySwipe = true;
      widget.onRequestDismiss();
      return;
    }

    _reboundController.value = _dragOffsetY;
    _reboundController.animateWith(
      SpringSimulation(_reboundSpring, _dragOffsetY, 0.0, 0.0),
    );
    if (!widget.pauseAutoDismiss) {
      _startDismissTimer();
    }
  }

  void _onVerticalDragCancel() {
    if (!_isDragging || _exitStarted) return;
    _isDragging = false;
    _reboundController.value = _dragOffsetY;
    _reboundController.animateWith(
      SpringSimulation(_reboundSpring, _dragOffsetY, 0.0, 0.0),
    );
    if (!widget.pauseAutoDismiss) {
      _startDismissTimer();
    }
  }

  @override
  void dispose() {
    _dismissTimer?.cancel();
    _enterController.dispose();
    _exitController.dispose();
    _reboundController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final colorScheme = theme.colorScheme;
    final semantic = theme.semanticColors;
    final data = widget.data;

    final (Color accentTone, IconData icon) = switch (data.type) {
      ToastType.success => (semantic.open, OctIcons.check_circle_fill_16),
      ToastType.error => (semantic.closed, OctIcons.x_circle_fill_16),
      ToastType.warning => (semantic.attention, OctIcons.alert_fill_16),
      ToastType.info => (semantic.link, OctIcons.info_16),
    };

    final hasAction = data.actionLabel != null && data.onAction != null;
    final isCompactPill =
        !hasAction && data.message.length <= 16 && !data.message.contains('\n');

    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.12)
        : colorScheme.outlineVariant;
    final shape = isCompactPill
        ? StadiumBorder(side: BorderSide(color: borderColor, width: 1.0))
        : RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: borderColor, width: 1.0),
          );

    final targetOffsetY = widget.expanded
        ? _effectiveStackIndex * 54.0
        : _effectiveStackIndex * 10.0;
    final targetScale = widget.expanded
        ? 1.0
        : (1.0 - _effectiveStackIndex * 0.055).clamp(0.84, 1.0);
    final targetOpacity = widget.expanded
        ? 1.0
        : (1.0 - _effectiveStackIndex * 0.22).clamp(0.45, 1.0);

    return IgnorePointer(
      ignoring: widget.isDismissing,
      child: Semantics(
        liveRegion: true,
        container: true,
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(end: targetOffsetY),
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          builder: (context, stackY, _) {
            return TweenAnimationBuilder<double>(
              tween: Tween<double>(end: targetScale),
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              builder: (context, stackScale, _) {
                return TweenAnimationBuilder<double>(
                  tween: Tween<double>(end: targetOpacity),
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  builder: (context, stackOpacity, _) {
                    return AnimatedBuilder(
                      animation: _motionListenable,
                      builder: (context, _) {
                        final enterVal = _enterController.value;
                        final exitProgress = Curves.easeOutCubic.transform(
                          _exitController.value,
                        );

                        final enterOffsetY = (1.0 - enterVal) * -26.0;
                        final exitOffsetY =
                            (_exitedBySwipe ? -36.0 : -20.0) * exitProgress;
                        final transientOffsetY =
                            enterOffsetY + _dragOffsetY + exitOffsetY;

                        final enterScale = 0.90 + 0.10 * enterVal;
                        final exitScale = 1.0 - 0.08 * exitProgress;
                        final totalScale = stackScale * enterScale * exitScale;

                        final enterOpacity = (enterVal * 1.4).clamp(0.0, 1.0);
                        final dragFade = _dragOffsetY < 0
                            ? (1.0 + _dragOffsetY / 72.0).clamp(0.35, 1.0)
                            : 1.0;
                        final totalOpacity =
                            (stackOpacity *
                                    enterOpacity *
                                    dragFade *
                                    (1.0 - exitProgress))
                                .clamp(0.0, 1.0);

                        final iconScale = (0.55 + 0.45 * enterVal).clamp(
                          0.5,
                          1.15,
                        );

                        return Padding(
                          padding: EdgeInsets.only(
                            top: stackY.clamp(0.0, double.infinity),
                          ),
                          child: Transform.translate(
                            offset: Offset(0, transientOffsetY),
                            child: Transform.scale(
                              scale: totalScale,
                              alignment: Alignment.topCenter,
                              child: Opacity(
                                opacity: totalOpacity,
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onVerticalDragStart: _onVerticalDragStart,
                                  onVerticalDragUpdate: _onVerticalDragUpdate,
                                  onVerticalDragEnd: _onVerticalDragEnd,
                                  onVerticalDragCancel: _onVerticalDragCancel,
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth: 420,
                                    ),
                                    child: DecoratedBox(
                                      decoration: ShapeDecoration(
                                        color: isDark
                                            ? colorScheme
                                                  .surfaceContainerHighest
                                            : colorScheme.surface,
                                        shape: shape,
                                        shadows: [
                                          BoxShadow(
                                            color: Colors.black.withValues(
                                              alpha: isDark ? 0.45 : 0.12,
                                            ),
                                            blurRadius: 24,
                                            offset: const Offset(0, 10),
                                          ),
                                          BoxShadow(
                                            color: Colors.black.withValues(
                                              alpha: isDark ? 0.25 : 0.06,
                                            ),
                                            blurRadius: 6,
                                            offset: const Offset(0, 2),
                                          ),
                                        ],
                                      ),
                                      child: Material(
                                        type: MaterialType.transparency,
                                        child: Padding(
                                          padding: EdgeInsets.fromLTRB(
                                            10,
                                            9,
                                            hasAction ? 10 : 15,
                                            9,
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Transform.scale(
                                                scale: iconScale,
                                                child: Container(
                                                  width: 26,
                                                  height: 26,
                                                  decoration: BoxDecoration(
                                                    color: accentTone
                                                        .withValues(
                                                          alpha: isDark
                                                              ? 0.18
                                                              : 0.14,
                                                        ),
                                                    shape: BoxShape.circle,
                                                  ),
                                                  alignment: Alignment.center,
                                                  child: Icon(
                                                    icon,
                                                    size: 15,
                                                    color: accentTone,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 10),
                                              Flexible(
                                                child: Text(
                                                  data.message,
                                                  maxLines: 3,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: theme
                                                      .textTheme
                                                      .bodyMedium
                                                      ?.copyWith(
                                                        fontSize: 13.5,
                                                        fontWeight:
                                                            FontWeight.w500,
                                                        height: 1.35,
                                                        color: colorScheme
                                                            .onSurface,
                                                      ),
                                                ),
                                              ),
                                              if (hasAction) ...[
                                                const SizedBox(width: 10),
                                                TextButton(
                                                  onPressed: () {
                                                    widget.onRequestDismiss();
                                                    data.onAction!();
                                                  },
                                                  style: TextButton.styleFrom(
                                                    foregroundColor: accentTone,
                                                    backgroundColor: accentTone
                                                        .withValues(
                                                          alpha: isDark
                                                              ? 0.18
                                                              : 0.12,
                                                        ),
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          horizontal: 12,
                                                          vertical: 6,
                                                        ),
                                                    minimumSize: Size.zero,
                                                    tapTargetSize:
                                                        MaterialTapTargetSize
                                                            .shrinkWrap,
                                                    shape:
                                                        const StadiumBorder(),
                                                  ),
                                                  child: Text(
                                                    data.actionLabel!,
                                                    style: const TextStyle(
                                                      fontSize: 13,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    );
                  },
                );
              },
            );
          },
        ),
      ),
    );
  }
}
