import 'package:flashback_core/flashback_core.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../phrases/phrases.dart';
import '../../theme/colors.dart';
import '../../theme/typography.dart';
import '../../theme/user_text.dart';
import '../../widgets/app_layout.dart';
import '../../widgets/common.dart';
import '../../widgets/guide_widgets.dart';
import '../flow/chat_session.dart';

/// Longest name or nickname shown on the card.
const int maxNameLength = 24;

/// «قبل أن نبدأ»: names from the file or nicknames, he/she for each side
/// (always asked, never guessed), the period and an optional word to count.
class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key, required this.session, required this.onSubmit});

  final ChatSession session;

  /// Runs the analysis and shows the result.
  final Future<void> Function(
    BuildContext context,
    ChatSession session,
    SetupChoices choices,
  )
  onSubmit;

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  late final List<TextEditingController> _fileNames;
  final List<TextEditingController> _nicknames = [
    UserTextController(),
    UserTextController(),
  ];
  final TextEditingController _word = UserTextController();
  final List<Gender?> _genders = [null, null];
  bool _fromFile = true;
  Period _period = Period.lastYear;
  bool _showMissing = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _fileNames = [
      for (final name in widget.session.inspection.participants)
        UserTextController(text: _fit(name)),
    ];
  }

  static String _fit(String name) {
    final chars = name.trim().characters;
    return chars.length <= maxNameLength
        ? chars.toString()
        : chars.take(maxNameLength).toString();
  }

  @override
  void dispose() {
    for (final c in [..._fileNames, ..._nicknames, _word]) {
      c.dispose();
    }
    widget.session.dispose();
    super.dispose();
  }

  List<TextEditingController> get _names => _fromFile ? _fileNames : _nicknames;

  bool get _complete =>
      _names.every((c) => c.text.trim().isNotEmpty) &&
      _genders.every((g) => g != null);

  Future<void> _submit() async {
    if (_busy) return;
    if (!_complete) {
      setState(() => _showMissing = true);
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    final word = _word.text.trim();
    final choices = SetupChoices(
      people: [
        for (var i = 0; i < 2; i++) Person(_names[i].text.trim(), _genders[i]!),
      ],
      period: _period,
      customWord: word.isEmpty ? null : word,
    );
    setState(() {
      _busy = true;
      _showMissing = false;
    });
    try {
      await widget.onSubmit(context, widget.session, choices);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final periods = {
      Period.lastWeek: l.periodLastWeek,
      Period.lastMonth: l.periodLastMonth,
      Period.lastYear: l.periodLastYear,
      Period.wholeChat: l.periodWholeChat,
    };
    // A desktop page has room for two people and four periods side by side.
    final desktop = AppLayout.of(context).isDesktop;
    final people = [
      for (var i = 0; i < 2; i++)
        _PersonCard(
          index: i,
          label: i == 0 ? l.setupFirst : l.setupSecond,
          controller: _names[i],
          hint: _fromFile ? null : l.setupNicknameHint,
          gender: _genders[i],
          onGender: (g) => setState(() => _genders[i] = g),
          onChanged: () => setState(() {}),
        ),
    ];
    return FbPage(
      gap: 22,
      desktopWidth: 760,
      children: [
        Text(l.setupTitle, style: rubik(32, weight: FbWeight.black)),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l.setupShowNames, style: rubik(15, weight: FbWeight.bold)),
            const SizedBox(height: 10),
            FbSegmented<bool>(
              values: const [true, false],
              labels: [l.setupNamesFromFile, l.setupNicknames],
              selected: _fromFile,
              semanticLabel: l.setupShowNames,
              selectedColor: FbColors.lime,
              radius: 18,
              padding: 6,
              gap: 8,
              onChanged: (v) => setState(() => _fromFile = v),
            ),
          ],
        ),
        if (desktop)
          Row(
            children: [
              Expanded(child: people.first),
              const SizedBox(width: 12),
              Expanded(child: people.last),
            ],
          )
        else
          Column(
            children: [people.first, const SizedBox(height: 10), people.last],
          ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l.setupPeriod, style: rubik(15, weight: FbWeight.bold)),
            const SizedBox(height: 10),
            for (final row in [
              if (desktop)
                periods.keys
              else ...[
                [Period.lastWeek, Period.lastMonth],
                [Period.lastYear, Period.wholeChat],
              ],
            ]) ...[
              if (row.first == Period.lastYear) const SizedBox(height: 8),
              Row(
                children: [
                  for (final p in row) ...[
                    if (p != row.first) const SizedBox(width: 8),
                    Expanded(
                      child: _ChoiceButton(
                        key: ValueKey('period-${p.name}'),
                        label: periods[p]!,
                        selected: _period == p,
                        onTap: () => setState(() => _period = p),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ],
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text.rich(
              TextSpan(
                text: '${l.setupWord} ',
                children: [
                  TextSpan(
                    text: l.optional,
                    style: rubik(15, color: FbColors.muted),
                  ),
                ],
              ),
              style: rubik(15, weight: FbWeight.bold),
            ),
            const SizedBox(height: 8),
            TextField(
              key: const ValueKey('setup-word'),
              controller: _word,
              style: rubik(17, weight: FbWeight.bold),
              maxLines: 1,
              textInputAction: TextInputAction.done,
              inputFormatters: [
                LengthLimitingTextInputFormatter(CustomWordMatcher.maxChars),
              ],
              decoration: InputDecoration(
                filled: true,
                fillColor: FbColors.surface,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 14,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(color: FbColors.outline),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(
                    color: FbColors.violetLight,
                    width: 2,
                  ),
                ),
              ),
            ),
          ],
        ),
        const Spacer(),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_showMissing && !_complete) ...[
              Text(
                l.setupMissing,
                key: const ValueKey('setup-missing'),
                textAlign: TextAlign.center,
                style: rubik(13, weight: FbWeight.medium, color: FbColors.pink),
              ),
              const SizedBox(height: 10),
            ],
            FbButton(
              key: const ValueKey('setup-go'),
              label: l.setupGo,
              height: 64,
              radius: 22,
              fontSize: 20,
              onPressed: _busy ? null : _submit,
            ),
          ],
        ),
      ],
    );
  }
}

class _PersonCard extends StatelessWidget {
  const _PersonCard({
    required this.index,
    required this.label,
    required this.controller,
    required this.hint,
    required this.gender,
    required this.onGender,
    required this.onChanged,
  });

  final int index;
  final String label;
  final TextEditingController controller;
  final String? hint;
  final Gender? gender;
  final ValueChanged<Gender> onGender;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: FbColors.surface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: rubik(13, color: FbColors.muted)),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    key: ValueKey('setup-name-$index'),
                    controller: controller,
                    onChanged: (_) => onChanged(),
                    style: rubik(18, weight: FbWeight.bold),
                    maxLines: 1,
                    textInputAction: TextInputAction.next,
                    inputFormatters: [
                      LengthLimitingTextInputFormatter(maxNameLength),
                    ],
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: hint,
                      hintStyle: rubik(
                        18,
                        weight: FbWeight.medium,
                        color: FbColors.placeholder,
                      ),
                      contentPadding: const EdgeInsets.symmetric(vertical: 6),
                      enabledBorder: const UnderlineInputBorder(
                        borderSide: BorderSide(color: FbColors.outline),
                      ),
                      focusedBorder: const UnderlineInputBorder(
                        borderSide: BorderSide(
                          color: FbColors.violetLight,
                          width: 2,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                _GenderButton(
                  key: ValueKey('setup-he-$index'),
                  label: l.he,
                  selected: gender == Gender.he,
                  color: FbColors.violetLight,
                  foreground: FbColors.background,
                  onTap: () => onGender(Gender.he),
                ),
                const SizedBox(width: 8),
                _GenderButton(
                  key: ValueKey('setup-she-$index'),
                  label: l.she,
                  selected: gender == Gender.she,
                  color: FbColors.pink,
                  foreground: FbColors.onPink,
                  onTap: () => onGender(Gender.she),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _GenderButton extends StatelessWidget {
  const _GenderButton({
    super.key,
    required this.label,
    required this.selected,
    required this.color,
    required this.foreground,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color color;
  final Color foreground;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: FbPressable(
        color: selected ? color : const Color(0x00000000),
        radius: 12,
        border: selected ? null : const BorderSide(color: FbColors.outline),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 52, minHeight: 44),
          child: Center(
            widthFactor: 1,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                label,
                style: rubik(
                  15,
                  weight: selected ? FbWeight.bold : FbWeight.regular,
                  color: selected ? foreground : FbColors.textSoft,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ChoiceButton extends StatelessWidget {
  const _ChoiceButton({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: FbPressable(
        color: selected ? FbColors.text : const Color(0x00000000),
        radius: 16,
        border: selected ? null : const BorderSide(color: FbColors.outline),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: rubik(
                  15,
                  weight: selected ? FbWeight.bold : FbWeight.regular,
                  color: selected ? FbColors.background : FbColors.textSoft,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
