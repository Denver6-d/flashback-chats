import '../../l10n/app_localizations.dart';
import '../../phrases/phrases.dart';

/// The sample chats that ship with the app, for people who have no export of
/// their own (docs/plan.md, 3.7). They are invented (tool/gen_demo.dart) and
/// go through the same analysis as a picked file.
enum DemoChat {
  instagram('assets/demo/instagram_demo.zip'),
  whatsapp('assets/demo/whatsapp_demo.zip');

  const DemoChat(this.asset);

  /// The export file among the app's assets.
  final String asset;

  /// The sample that `?demo=<value>` on the website asks for; null for
  /// anything else.
  static DemoChat? fromQuery(String? value) => switch (value) {
    'instagram' => instagram,
    'whatsapp' => whatsapp,
    _ => null,
  };
}

/// The two people of both samples, as written in the files.
const List<String> demoNames = ['المستخدم 1', 'المستخدم 2'];

/// The word a sample's result counts.
const String demoWord = 'أسطورة';

/// The people of a sample as the card shows them: in the app's language
/// instead of the names in the file. [fileNames] gives the order.
List<Person> demoPeople(List<String> fileNames, AppLocalizations l) => [
  for (final name in fileNames)
    Person(name == demoNames.last ? l.demoUser2 : l.demoUser1, Gender.he),
];
