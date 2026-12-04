import 'package:flashback_core/flashback_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../../theme/colors.dart';
import '../../theme/typography.dart';
import '../../theme/user_text.dart';
import '../../widgets/app_layout.dart';
import '../../widgets/common.dart';
import '../../widgets/fb_icon.dart';

/// How long a conversation is, in words: the export does not say how many
/// messages it holds, only how large its files are.
enum ConversationSize {
  veryMany,
  many,
  medium,
  few;

  /// A message takes about 300 bytes: the limits are about 5,000, 1,000 and
  /// 200 messages.
  static ConversationSize of(int bytes) => bytes >= 1500000
      ? veryMany
      : bytes >= 300000
      ? many
      : bytes >= 60000
      ? medium
      : few;
}

/// Colours of the avatars and bars, taken in turn.
const List<Color> _colors = [
  FbColors.pink,
  FbColors.lime,
  FbColors.violetLight,
];

/// The widest the list gets on a desktop page.
const double desktopListWidth = 760;

/// Pick one Instagram conversation (docs/design/06): search, largest first.
/// Groups, and conversations of which a part is missing, are shown dimmed and
/// open the error that fits.
class PickConversationScreen extends StatefulWidget {
  const PickConversationScreen({
    super.key,
    required this.conversations,
    required this.onSelect,
    this.onClosed,
  });

  /// Largest first.
  final List<IgConversation> conversations;

  /// Opens a conversation. [progress] is shown in its row until the returned
  /// future completes.
  final Future<void> Function(
    BuildContext context,
    IgConversation conversation,
    void Function(double fraction) progress,
  )
  onSelect;

  /// The screen is gone: the picked files are not needed any more.
  final VoidCallback? onClosed;

  @override
  State<PickConversationScreen> createState() => _PickConversationScreenState();
}

class _PickConversationScreenState extends State<PickConversationScreen> {
  final TextEditingController _search = UserTextController();
  final ValueNotifier<double> _progress = ValueNotifier(0);
  int? _busy;
  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    _search.dispose();
    _progress.dispose();
    widget.onClosed?.call();
    super.dispose();
  }

  Future<void> _select(IgConversation conversation) async {
    if (_busy != null) return;
    FocusManager.instance.primaryFocus?.unfocus();
    _progress.value = 0;
    setState(() => _busy = conversation.id);
    try {
      await widget.onSelect(context, conversation, (fraction) {
        if (!_disposed) _progress.value = fraction;
      });
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final safe = MediaQuery.paddingOf(context);
    final layout = AppLayout.of(context);
    final side = layout.isWide
        ? layout.sideMargin(
            MediaQuery.sizeOf(context).width,
            desktopWidth: desktopListWidth,
          )
        : 24.0;
    final query = _fold(_search.text);
    final all = widget.conversations;
    final shown = query.isEmpty
        ? all
        : [
            for (final c in all)
              if (_fold(c.name).contains(query)) c,
          ];
    final largest = all.fold(1, (m, c) => c.bytes > m ? c.bytes : m);
    // Colours go with the conversation, not with its place in a search.
    final color = <int, Color>{};
    var turn = 0;
    for (final c in all) {
      color[c.id] = c.isGroup || c.isIncomplete
          ? FbColors.outline
          : c.isDeletedAccount
          ? FbColors.muted
          : _colors[turn++ % _colors.length];
    }

    return Scaffold(
      backgroundColor: FbColors.background,
      body: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              side,
              safe.top + 12 > 48 ? safe.top + 12 : 48,
              side,
              layout.isDesktop ? 24 : 16,
            ),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const FbBackButton(),
                  const SizedBox(height: 16),
                  Text(
                    l.pickChatTitle,
                    style: rubik(32, weight: FbWeight.black),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l.pickChatSub(all.length),
                    key: const ValueKey('pick-chat-sub'),
                    style: rubik(15, color: FbColors.muted),
                  ),
                  const SizedBox(height: 16),
                  _SearchField(
                    controller: _search,
                    hint: l.pickChatSearch,
                    onChanged: (_) => setState(() {}),
                  ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              side,
              0,
              side,
              safe.bottom + 12 > 24 ? safe.bottom + 12 : 24,
            ),
            sliver: shown.isEmpty
                ? SliverToBoxAdapter(
                    child: Text(
                      l.pickChatNone,
                      key: const ValueKey('pick-chat-none'),
                      style: rubik(15, color: FbColors.muted),
                    ),
                  )
                : SliverList.separated(
                    itemCount: shown.length,
                    separatorBuilder: (_, _) =>
                        SizedBox(height: layout.isDesktop ? 12 : 8),
                    itemBuilder: (context, i) => _Row(
                      key: ValueKey('chat-${shown[i].id}'),
                      conversation: shown[i],
                      color: color[shown[i].id]!,
                      fraction: shown[i].bytes / largest,
                      progress: _busy == shown[i].id ? _progress : null,
                      onTap: () => _select(shown[i]),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

/// For the search: letters that people mix up are the same, as in the custom
/// word («احمد» finds «أحمد»).
String _fold(String s) => normalizeForWords(s).trim();

class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.hint,
    required this.onChanged,
  });

  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: FbColors.surface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Row(
          children: [
            const FbIcon(FbIcons.search, size: 20, color: FbColors.muted),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                key: const ValueKey('pick-chat-search'),
                controller: controller,
                onChanged: onChanged,
                style: rubik(16),
                maxLines: 1,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  isDense: true,
                  border: InputBorder.none,
                  hintText: hint,
                  hintStyle: rubik(16, color: FbColors.placeholder),
                  contentPadding: const EdgeInsets.symmetric(vertical: 15),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    super.key,
    required this.conversation,
    required this.color,
    required this.fraction,
    required this.progress,
    required this.onTap,
  });

  final IgConversation conversation;
  final Color color;

  /// Length of the bar, 0 to 1.
  final double fraction;

  /// Set while this conversation is being opened.
  final ValueNotifier<double>? progress;
  final VoidCallback onTap;

  String _meta(AppLocalizations l) {
    final c = conversation;
    if (c.isGroup) return l.pickChatGroup;
    if (c.isIncomplete) return l.pickChatIncomplete;
    if (c.isDeletedAccount) return l.pickChatDeleted;
    return switch (ConversationSize.of(c.bytes)) {
      ConversationSize.veryMany => l.pickChatVeryMany,
      ConversationSize.many => l.pickChatMany,
      ConversationSize.medium => l.pickChatMedium,
      ConversationSize.few => l.pickChatFew,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final c = conversation;
    final dimmed = c.isGroup || c.isIncomplete;
    final name = c.name.trim();
    final initial = name.isEmpty ? '' : name.characters.first.toUpperCase();
    final running = progress;
    // Comfortable rows on a desktop page.
    final desktop = AppLayout.of(context).isDesktop;
    final metaStyle = rubik(desktop ? 14 : 12, color: FbColors.muted);

    return Semantics(
      button: true,
      enabled: !dimmed,
      child: Opacity(
        opacity: dimmed ? 0.7 : 1,
        child: FbPressable(
          color: FbColors.surface,
          radius: 18,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: desktop ? 84 : 64),
            child: Padding(
              padding: desktop
                  ? const EdgeInsets.symmetric(horizontal: 20, vertical: 16)
                  : const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  ExcludeSemantics(
                    child: CircleAvatar(
                      radius: desktop ? 24 : 20,
                      backgroundColor: color,
                      child: Text(
                        initial,
                        style: userTextStyle(
                          initial,
                          rubik(
                            17,
                            weight: FbWeight.black,
                            color: FbColors.background,
                          ),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: desktop ? 18 : 12),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Expanded(
                              child: Text(
                                name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: userTextStyle(
                                  name,
                                  rubik(
                                    desktop ? 18 : 16,
                                    weight: FbWeight.bold,
                                    color: dimmed
                                        ? FbColors.muted
                                        : FbColors.text,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            if (running == null)
                              Text(
                                _meta(l),
                                key: ValueKey('chat-meta-${c.id}'),
                                maxLines: 1,
                                style: metaStyle,
                              )
                            else
                              ValueListenableBuilder<double>(
                                valueListenable: running,
                                builder: (context, value, _) => Text(
                                  '${(value * 100).floor()}%',
                                  key: const ValueKey('chat-opening'),
                                  textDirection: TextDirection.ltr,
                                  style: metaStyle,
                                ),
                              ),
                          ],
                        ),
                        SizedBox(height: desktop ? 10 : 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(3),
                          child: SizedBox(
                            height: 6,
                            child: ColoredBox(
                              color: FbColors.background,
                              child: FractionallySizedBox(
                                key: ValueKey('chat-bar-${c.id}'),
                                alignment: AlignmentDirectional.centerStart,
                                widthFactor: fraction
                                    .clamp(0.0, 1.0)
                                    .toDouble(),
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: color,
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                  child: const SizedBox.expand(),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
