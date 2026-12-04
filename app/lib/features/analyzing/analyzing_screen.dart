import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../phrases/arabic_numbers.dart' show westernDigits;
import '../../theme/colors.dart';
import '../../theme/typography.dart';
import '../../widgets/app_layout.dart';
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

/// The analysing screen stays at least this long (owner decision, 2 Dec
/// 2026): long enough to be read, and the ring has time to fill smoothly.
const Duration analyzingMinimum = Duration(seconds: 3);

/// The progress shown at [elapsed]: it climbs evenly to 100 % over
/// [analyzingMinimum], but is never ahead of the [real] progress. With
/// reduced motion it is simply the real progress.
double shownProgress(
  double real,
  Duration elapsed, {
  bool reducedMotion = false,
}) {
  final r = real.clamp(0.0, 1.0).toDouble();
  if (reducedMotion) return r;
  final ramp = elapsed.inMicroseconds / analyzingMinimum.inMicroseconds;
  return math.min(r, ramp.clamp(0.0, 1.0).toDouble());
}

/// Progress of the final analysis, shown once before the card, with a cancel
/// button. Shows only what is really happening: no filler lines.
class AnalyzingScreen extends StatefulWidget {
  const AnalyzingScreen({
    super.key,
    required this.progress,
    required this.onCancel,
  });

  final ValueListenable<AnalyzingProgress> progress;
  final VoidCallback onCancel;

  @override
  State<AnalyzingScreen> createState() => _AnalyzingScreenState();
}

class _AnalyzingScreenState extends State<AnalyzingScreen>
    with TickerProviderStateMixin {
  late final Ticker _clock = createTicker(_onTick);
  late final AnimationController _spin = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );
  Duration _elapsed = Duration.zero;
  bool _still = false;

  void _onTick(Duration elapsed) {
    setState(() => _elapsed = elapsed);
    if (elapsed >= analyzingMinimum) _clock.stop();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.disableAnimationsOf(context);
    if (_still) {
      _clock.stop();
      _spin.stop();
    } else {
      if (!_clock.isActive && _elapsed < analyzingMinimum) _clock.start();
      if (!_spin.isAnimating) _spin.repeat();
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final desktop = AppLayout.of(context).isDesktop;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) widget.onCancel();
      },
      child: ValueListenableBuilder<AnalyzingProgress>(
        valueListenable: widget.progress,
        builder: (context, p, _) {
          final stage = p.stage;
          final shown = shownProgress(
            p.fraction,
            _elapsed,
            reducedMotion: _still,
          );
          return FbPage(
            top: 56,
            bottom: 32,
            desktopWidth: 340,
            children: [
              Align(
                alignment: desktop
                    ? AlignmentDirectional.center
                    : AlignmentDirectional.centerStart,
                child: const FbWordmark(size: 20),
              ),
              SizedBox(height: desktop ? 40 : 64),
              Center(
                child: _Ring(
                  shown: shown,
                  total: stage == AnalyzingStage.counting ? p.total : 0,
                  spin: _still ? null : _spin,
                ),
              ),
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
                onPressed: widget.onCancel,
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

/// The progress ring: a lime arc for the shown percentage and a pink dot
/// that keeps turning while work is running (not with reduced motion).
class _Ring extends StatelessWidget {
  const _Ring({required this.shown, required this.total, required this.spin});

  final double shown;

  /// Messages being counted; 0 hides the counter.
  final int total;
  final Animation<double>? spin;

  @override
  Widget build(BuildContext context) {
    final percent = (shown * 100).floor();
    final spin = this.spin;
    return SizedBox(
      width: 220,
      height: 220,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: spin == null
                ? CustomPaint(
                    painter: _RingPainter(fraction: shown, spin: null),
                  )
                : AnimatedBuilder(
                    animation: spin,
                    builder: (context, _) => CustomPaint(
                      painter: _RingPainter(fraction: shown, spin: spin.value),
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
              if (total > 0) ...[
                const SizedBox(height: 2),
                Text(
                  '${westernDigits((shown * total).round())} / '
                  '${westernDigits(total)}',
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
