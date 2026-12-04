// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'Flashback Chats';

  @override
  String get wordmark => 'Flashback';

  @override
  String get otherLanguage => 'العربية';

  @override
  String get back => 'Back';

  @override
  String get cancel => 'Cancel';

  @override
  String get close => 'Close';

  @override
  String get homeTagline => 'The story of your chat… in numbers';

  @override
  String get homeQuestion => 'Where is the chat from?';

  @override
  String get instagram => 'Instagram';

  @override
  String get whatsapp => 'WhatsApp';

  @override
  String get homeInstagramSub => 'The .zip from “Export your information”';

  @override
  String get homeWhatsappSub => 'The .zip or .txt from “Export chat”';

  @override
  String get homeExplain =>
      'Your chat on one card: who writes more, and who replies faster.';

  @override
  String get homeHowTitle => 'How it works';

  @override
  String get homeHow1 => 'Export the chat from Instagram or WhatsApp';

  @override
  String get homeHow2 => 'Pick the file here';

  @override
  String get homeHow3 => 'See your story in numbers';

  @override
  String get homeNoFile => 'No file? Try a sample';

  @override
  String get demoInstagram => 'Instagram sample';

  @override
  String get demoWhatsapp => 'WhatsApp sample';

  @override
  String get demoUser1 => 'User 1';

  @override
  String get demoUser2 => 'User 2';

  @override
  String get homePrivacy =>
      'All the analysis happens on your device. Nothing is uploaded anywhere.';

  @override
  String get igGuideTitle => 'From Instagram';

  @override
  String get igGuideSub =>
      'Request your messages file once, then pick it here.';

  @override
  String get igOpenExport => 'Open the export page';

  @override
  String get igChooseThree => 'Then choose just these three:';

  @override
  String get igStep1 => 'Messages only';

  @override
  String get igStep2 => 'Format: JSON';

  @override
  String get igStep2Note => 'The key step: do not choose HTML';

  @override
  String get igStep3 => 'Date range: All time';

  @override
  String get igStep3Note => 'Do not leave it at one year';

  @override
  String get igWait =>
      'You will get an email when the file is ready, within hours and sometimes two days.';

  @override
  String get igPickFile => 'I have the file, pick it';

  @override
  String get igOpenFailed =>
      'We could not open the browser. Open Accounts Center from the Instagram app.';

  @override
  String get pickChatTitle => 'Pick the conversation';

  @override
  String pickChatSub(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          'We found $count conversations in your file, from most messages to fewest.',
      one: 'We found 1 conversation in your file.',
    );
    return '$_temp0';
  }

  @override
  String get pickChatSearch => 'Search by name';

  @override
  String get pickChatNone => 'No conversation with that name.';

  @override
  String get pickChatVeryMany => 'Very many';

  @override
  String get pickChatMany => 'Many';

  @override
  String get pickChatMedium => 'Medium';

  @override
  String get pickChatFew => 'Few';

  @override
  String get pickChatGroup => 'Group · not supported';

  @override
  String get pickChatDeleted => 'Deleted account';

  @override
  String get pickChatIncomplete => 'Part missing';

  @override
  String get waGuideTitle => 'From WhatsApp';

  @override
  String get waGuideSub =>
      'Export the chat from WhatsApp, then pick it here. It takes seconds.';

  @override
  String get phoneType => 'Phone type';

  @override
  String get android => 'Android';

  @override
  String get iphone => 'iPhone';

  @override
  String get waAndroid1 => 'Open the chat, then ⋮ at the top → “More”';

  @override
  String get waAndroid2 => 'Choose “Export chat”';

  @override
  String get waAndroid2Note => 'In Arabic it is called «نقل الدردشة»';

  @override
  String get waAndroid3 => 'Choose “Without media”';

  @override
  String get waNoMediaNote =>
      'Faster and lighter, and we do not need your photos';

  @override
  String get waAndroid4 => 'Save the file, or share it straight to Flashback';

  @override
  String get waIphone1 => 'Open the chat and tap the person\'s name at the top';

  @override
  String get waIphone2 => 'Scroll down and choose “Export Chat”';

  @override
  String get waIphone2Note => 'In Arabic: «تصدير الدردشة»';

  @override
  String get waIphone3 => 'Choose “Without Media”';

  @override
  String get waIphone4 =>
      '“Save to Files”, then come back and pick the file here';

  @override
  String get waPrivacyHint =>
      'Can\'t find the option? “Advanced chat privacy” may be on. Turn it off in the chat info, then try again.';

  @override
  String get pickFile => 'Pick the file';

  @override
  String get preparingFile => 'Preparing the file…';

  @override
  String get pickNotAvailable =>
      'Picking a file in the browser is coming soon.';

  @override
  String get setupTitle => 'Before we start';

  @override
  String get setupShowNames => 'Show names on the card?';

  @override
  String get setupNamesFromFile => 'Yes, from the file';

  @override
  String get setupNicknames => 'No, nicknames';

  @override
  String get setupFirst => 'First person';

  @override
  String get setupSecond => 'Second person';

  @override
  String get setupNicknameHint => 'Type a nickname';

  @override
  String get he => 'He';

  @override
  String get she => 'She';

  @override
  String get setupPeriod => 'Which period?';

  @override
  String get periodLastWeek => 'Last week';

  @override
  String get periodLastMonth => 'Last month';

  @override
  String get periodLastYear => 'Last year';

  @override
  String get periodWholeChat => 'Whole chat';

  @override
  String get setupWord => 'A word you want us to count?';

  @override
  String get optional => '(optional)';

  @override
  String get setupGo => 'Make my Flashback';

  @override
  String get setupMissing =>
      'Enter both names and choose “He” or “She” for each person';

  @override
  String get analyzingTitle => 'Analysing your chat…';

  @override
  String get stepOpening => 'Opening the file';

  @override
  String get stepOpened => 'File opened';

  @override
  String get stepSorting => 'Sorting the messages';

  @override
  String get stepSorted => 'Messages sorted';

  @override
  String get stepCounting => 'Counting the numbers';

  @override
  String get stepCounted => 'Numbers counted';

  @override
  String get onDevice => 'All of this happens on your device';

  @override
  String get errHtmlTitle => 'You picked an HTML file';

  @override
  String get errHtmlBody =>
      'We need the JSON version of the Instagram file. Request the export again and choose “JSON” as the format. The other steps stay the same.';

  @override
  String get errGroupTitle => 'This is a group chat';

  @override
  String get errGroupBody =>
      'Flashback currently works on chats between two people only. Groups are coming in a later version.';

  @override
  String get errNotChatTitle => 'This file is not a chat';

  @override
  String get errNotChatBody =>
      'We did not find a WhatsApp or Instagram chat inside it. Check that you picked the right file and that it arrived complete.';

  @override
  String get errOneSidedTitle => 'The chat needs two people';

  @override
  String get errOneSidedBody =>
      'We found messages from one side only, so there is nothing to compare. Try a chat where both people write.';

  @override
  String get errCalendarTitle => 'Your phone uses a different calendar';

  @override
  String get errCalendarBody =>
      'Your phone seems to write dates in the Hijri calendar, so we cannot count them accurately. Switch the calendar to Gregorian in the phone settings, then export the chat again.';

  @override
  String get errMissingPartTitle => 'A part seems to be missing';

  @override
  String get errMissingPartBody =>
      'Instagram split your file into several parts. Pick all the parts together in one go; there is no need to unzip them.';

  @override
  String get errBrowserTitle => 'Open the site in Safari or Chrome';

  @override
  String get errBrowserBody =>
      'This browser cannot analyse the chat on your device. Copy the link and open it in Safari or Chrome. Nothing will be uploaded.';

  @override
  String get errEmptyTitle => 'No messages in this chat';

  @override
  String get errEmptyBody =>
      'We found no messages to count in this chat. Try another one.';

  @override
  String get errProtectedTitle => 'The file is password-protected';

  @override
  String get errProtectedBody =>
      'We cannot open a password-protected zip. Export the chat again and pick the file as it is.';

  @override
  String get errUnexpectedTitle => 'Something unexpected happened';

  @override
  String get errUnexpectedBody =>
      'We could not analyse this file. Try again, or pick another file.';

  @override
  String get errOpenInstagramGuide => 'Open the Instagram guide';

  @override
  String get errPickAnotherFile => 'Pick another file';

  @override
  String get errPickAnotherChat => 'Pick another chat';

  @override
  String get errOpenGuide => 'Open the guide';

  @override
  String get errCalendarOk => 'Got it, I will export it again';

  @override
  String get errPickAllParts => 'Pick all the parts';

  @override
  String get errCopyLink => 'Copy the link';

  @override
  String get linkCopied => 'Link copied';

  @override
  String get resultHint => 'Tap any tile to see its details';

  @override
  String get paneHint => 'Click any tile on the card to see its details here';

  @override
  String get share => 'Share';

  @override
  String get saveImage => 'Save the image';

  @override
  String get shareToStory => 'Share to story';

  @override
  String get shareFailed => 'We could not open sharing. Try again.';

  @override
  String get startOver => 'Another chat';
}
