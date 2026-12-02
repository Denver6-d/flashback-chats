import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../phrases/arabic_numbers.dart' show westernDigits;
import '../../theme/colors.dart';
import '../../theme/typography.dart';
import '../../widgets/common.dart';
import '../../widgets/fb_icon.dart';

/// What the background work is doing right now.
enum AnalyzingStage {
  /// The file is being opened; nothing has been parsed yet.
  opening,

  /// The chat text is being parsed; progress is in bytes.
  sorting,

  /// Numbers are being counted; progress is in messages.
  counting,
}

/// Real progress of the running step, as reported by the runner.
@immutable
class AnalyzingProgress {
  const AnalyzingProgress(this.stage, {this.done = 0, this.total = 0});

  final AnalyzingStage stage;
  final int done;
  final int total;

  double get fraction =>
      total <= 0 ? 0 : (done / total).clamp(0.0, 1.0).toDouble();
}

/// How long the ring takes to reach a newly reported value.
const Duration analyzingRingDuration = Duration(milliseconds: 300);

/// Progress while the chat is analysed, with a cancel button. Shows only
/// what is really happening: no filler lines.
class AnalyzingScreen extends StatelessWidget {
  const AnalyzingScreen({
    super.key,
    required this.progress,
    required this.onCancel,
  });

  final ValueListenable<AnalyzingProgress> progress;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) onCancel();
      },
      child: ValueListenableBuilder<AnalyzingProgress>(
        valueListenable: progress,
        builder: (context, p, _) {
          final stage = p.stage;
          return FbPage(
            top: 56,
            bottom: 32,
            children: [
              const Align(
                alignment: AlignmentDirectional.centerStart,
                child: FbWordmark(size: 20),
              ),
              const SizedBox(height: 64),
              Center(child: _Ring(progress: p)),
              const SizedBox(height: 24),
              Text(
                l.analyzingTitle,
                textAlign: TextAlign.center,
                style: rubik(26, weight: FbWeight.black),
              ),
              const SizedBox(height: 24),
              _StepLine(
                done: l.stepOpened,
                active: l.stepOpening,
                state: stage == AnalyzingStage.opening
                    ? _StepState.active
                    : _StepState.done,
              ),
              const SizedBox(height: 8),
              _StepLine(
                done: l.stepSorted,
                active: l.stepSorting,
                state: switch (stage) {
                  AnalyzingStage.opening => _StepState.pending,
                  AnalyzingStage.sorting => _StepState.active,
                  AnalyzingStage.counting => _StepState.done,
                },
              ),
              const SizedBox(height: 8),
              _StepLine(
                done: l.stepCounted,
                active: l.stepCounting,
                state: stage == AnalyzingStage.counting
                    ? _StepState.active
                    : _StepState.pending,
              ),
              const SizedBox(height: 24),
              const Spacer(),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const FbIcon(
                    FbIcons.lock,
                    size: 16,
                    color: FbColors.violetLight,
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      l.onDevice,
                      style: rubik(13, color: FbColors.muted),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              FbButton(
                key: const ValueKey('analyzing-cancel'),
                label: l.cancel,
                outlineColor: FbColors.outline,
                foreground: FbColors.text,
                height: 52,
                radius: 18,
                fontSize: 16,
                weight: FbWeight.bold,
                onPressed: onCancel,
              ),
            ],
          );
        },
      ),
    );
  }
}

enum _StepState { pending, active, done }

class _StepLine extends StatelessWidget {
  const _StepLine({
    required this.done,
    required this.active,
    required this.state,
  });

  final String done;
  final String active;
  final _StepState state;

  @override
  Widget build(BuildContext context) {
    final isActive = state == _StepState.active;
    final dot = switch (state) {
      _StepState.done => FbColors.lime,
      _StepState.active => FbColors.pink,
      _StepState.pending => FbColors.outline,
    };
    return Row(
      children: [
        DecoratedBox(
          decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
          child: const SizedBox(width: 8, height: 8),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            state == _StepState.done ? done : active,
            style: rubik(
              14,
              weight: isActive ? FbWeight.bold : FbWeight.regular,
              color: isActive ? FbColors.text : FbColors.muted,
            ),
          ),
        ),
      ],
    );
  }
}

/// The progress ring: a lime arc for the real percentage and a pink dot that
/// keeps turning while work is running (not with reduced motion).
class _Ring extends StatefulWidget {
  const _Ring({required this.progress});

  final AnalyzingProgress progress;

  @override
  State<_Ring> createState() => _RingState();
}

class _RingState extends State<_Ring> with SingleTickerProviderStateMixin {
  late final AnimationController _spin = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _spin.stop();
    } else if (!_spin.isAnimating) {
      _spin.repeat();
    }
  }

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.progress;
    final still = MediaQuery.disableAnimationsOf(context);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: p.fraction),
      duration: still ? Duration.zero : analyzingRingDuration,
      curve: Curves.easeOut,
      builder: (context, shown, _) {
        final percent = (shown * 100).floor();
        return SizedBox(
          width: 220,
          height: 220,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned.fill(
                child: AnimatedBuilder(
                  animation: _spin,
                  builder: (context, _) => CustomPaint(
                    painter: _RingPainter(
                      fraction: shown,
                      spin: still ? null : _spin.value,
                    ),
                  ),
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '$percent%',
                    key: const ValueKey('analyzing-percent'),
                    textDirection: TextDirection.ltr,
                    style: rubik(52, weight: FbWeight.black, height: 1),
                  ),
                  if (p.stage == AnalyzingStage.counting && p.total > 0) ...[
                    const SizedBox(height: 2),
                    Text(
                      '${westernDigits(p.done)} / ${westernDigits(p.total)}',
                      key: const ValueKey('analyzing-counter'),
                      textDirection: TextDirection.ltr,
                      style: rubik(13, color: FbColors.muted),
                    ),
                  ],
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({required this.fraction, required this.spin});

  final double fraction;

  /// Position of the turning dot, 0 to 1; null hides it.
  final double? spin;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    const radius = 96.0;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 16
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(center, radius, stroke..color = FbColors.surface);
    if (fraction > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        2 * math.pi * fraction,
        false,
        stroke..color = FbColors.lime,
      );
    }
    final s = spin;
    if (s != null) {
      final angle = -math.pi / 2 + 2 * math.pi * s;
      canvas.drawCircle(
        center + Offset(math.cos(angle), math.sin(angle)) * radius,
        7,
        Paint()..color = FbColors.pink,
      );
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.fraction != fraction || old.spin != spin;
}
