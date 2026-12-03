import 'package:material_ui/material_ui.dart';

import '../theme/colors.dart';
import '../theme/typography.dart';

/// The pick button while the picked file is inspected: the same size and
/// place, filled from the start side as the work progresses.
class PreparingButton extends StatelessWidget {
  const PreparingButton({
    super.key,
    required this.keyPrefix,
    required this.label,
    required this.fraction,
    this.height = 58,
  });

  /// `wa` or `ig`: the start of the widget keys.
  final String keyPrefix;
  final double height;

  final String label;
  final double fraction;

  @override
  Widget build(BuildContext context) {
    final percent = (fraction * 100).floor();
    return Semantics(
      key: ValueKey('$keyPrefix-preparing'),
      label: label,
      value: '$percent%',
      liveRegion: true,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: SizedBox(
          height: height,
          child: Stack(
            fit: StackFit.expand,
            children: [
              const ColoredBox(color: FbColors.surface),
              FractionallySizedBox(
                key: ValueKey('$keyPrefix-preparing-bar'),
                alignment: AlignmentDirectional.centerStart,
                widthFactor: fraction.clamp(0.0, 1.0).toDouble(),
                child: const ColoredBox(color: Color(0x66C8F560)),
              ),
              Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(label, style: rubik(17, weight: FbWeight.bold)),
                    const SizedBox(width: 8),
                    Text(
                      '$percent%',
                      key: ValueKey('$keyPrefix-preparing-percent'),
                      textDirection: TextDirection.ltr,
                      style: rubik(15, color: FbColors.textSoft),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
