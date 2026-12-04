import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('en'),
  ];

  /// App name. Arabic: فلاش باك; English: Flashback Chats.
  ///
  /// In ar, this message translates to:
  /// **'فلاش باك'**
  String get appName;

  /// Short logo text, followed by a pink dot.
  ///
  /// In ar, this message translates to:
  /// **'فلاش باك'**
  String get wordmark;

  /// Label of the language toggle: the name of the OTHER language.
  ///
  /// In ar, this message translates to:
  /// **'English'**
  String get otherLanguage;

  /// No description provided for @back.
  ///
  /// In ar, this message translates to:
  /// **'رجوع'**
  String get back;

  /// No description provided for @cancel.
  ///
  /// In ar, this message translates to:
  /// **'إلغاء'**
  String get cancel;

  /// No description provided for @close.
  ///
  /// In ar, this message translates to:
  /// **'إغلاق'**
  String get close;

  /// No description provided for @homeTagline.
  ///
  /// In ar, this message translates to:
  /// **'حكاية محادثتكم… بالأرقام'**
  String get homeTagline;

  /// No description provided for @homeQuestion.
  ///
  /// In ar, this message translates to:
  /// **'من أين جاءت المحادثة؟'**
  String get homeQuestion;

  /// No description provided for @instagram.
  ///
  /// In ar, this message translates to:
  /// **'إنستغرام'**
  String get instagram;

  /// No description provided for @whatsapp.
  ///
  /// In ar, this message translates to:
  /// **'واتساب'**
  String get whatsapp;

  /// No description provided for @homeInstagramSub.
  ///
  /// In ar, this message translates to:
  /// **'ملف ‎.zip من «تصدير معلوماتك»'**
  String get homeInstagramSub;

  /// No description provided for @homeWhatsappSub.
  ///
  /// In ar, this message translates to:
  /// **'ملف ‎.zip أو ‎.txt من «تصدير الدردشة»'**
  String get homeWhatsappSub;

  /// Desktop home: one line under the tagline.
  ///
  /// In ar, this message translates to:
  /// **'محادثتكم في بطاقة واحدة: من يكتب أكثر، ومن يرد أسرع.'**
  String get homeExplain;

  /// No description provided for @homeHowTitle.
  ///
  /// In ar, this message translates to:
  /// **'كيف يعمل؟'**
  String get homeHowTitle;

  /// No description provided for @homeHow1.
  ///
  /// In ar, this message translates to:
  /// **'صدّر المحادثة من إنستغرام أو واتساب'**
  String get homeHow1;

  /// No description provided for @homeHow2.
  ///
  /// In ar, this message translates to:
  /// **'اختر الملف هنا'**
  String get homeHow2;

  /// No description provided for @homeHow3.
  ///
  /// In ar, this message translates to:
  /// **'شاهد حكايتكم بالأرقام'**
  String get homeHow3;

  /// No description provided for @homeNoFile.
  ///
  /// In ar, this message translates to:
  /// **'ما عندك ملف؟ جرّب مثالًا'**
  String get homeNoFile;

  /// No description provided for @demoInstagram.
  ///
  /// In ar, this message translates to:
  /// **'مثال إنستغرام'**
  String get demoInstagram;

  /// No description provided for @demoWhatsapp.
  ///
  /// In ar, this message translates to:
  /// **'مثال واتساب'**
  String get demoWhatsapp;

  /// No description provided for @demoUser1.
  ///
  /// In ar, this message translates to:
  /// **'المستخدم 1'**
  String get demoUser1;

  /// No description provided for @demoUser2.
  ///
  /// In ar, this message translates to:
  /// **'المستخدم 2'**
  String get demoUser2;

  /// No description provided for @homePrivacy.
  ///
  /// In ar, this message translates to:
  /// **'كل التحليل يتم على جهازك. لا شيء يُرفع إلى أي مكان.'**
  String get homePrivacy;

  /// No description provided for @igGuideTitle.
  ///
  /// In ar, this message translates to:
  /// **'من إنستغرام'**
  String get igGuideTitle;

  /// No description provided for @igGuideSub.
  ///
  /// In ar, this message translates to:
  /// **'اطلب ملف رسائلك مرة واحدة، ثم اختره هنا.'**
  String get igGuideSub;

  /// No description provided for @igOpenExport.
  ///
  /// In ar, this message translates to:
  /// **'افتح صفحة التصدير'**
  String get igOpenExport;

  /// No description provided for @igChooseThree.
  ///
  /// In ar, this message translates to:
  /// **'ثم اختر هذه الثلاثة فقط:'**
  String get igChooseThree;

  /// No description provided for @igStep1.
  ///
  /// In ar, this message translates to:
  /// **'الرسائل فقط'**
  String get igStep1;

  /// No description provided for @igStep2.
  ///
  /// In ar, this message translates to:
  /// **'التنسيق: JSON'**
  String get igStep2;

  /// No description provided for @igStep2Note.
  ///
  /// In ar, this message translates to:
  /// **'أهم خطوة، لا تختر HTML'**
  String get igStep2Note;

  /// No description provided for @igStep3.
  ///
  /// In ar, this message translates to:
  /// **'النطاق الزمني: كل الوقت'**
  String get igStep3;

  /// No description provided for @igStep3Note.
  ///
  /// In ar, this message translates to:
  /// **'لا تتركه على سنة واحدة'**
  String get igStep3Note;

  /// No description provided for @igWait.
  ///
  /// In ar, this message translates to:
  /// **'سيصلك بريد عندما يجهز الملف، خلال ساعات وأحيانًا يومين.'**
  String get igWait;

  /// No description provided for @igPickFile.
  ///
  /// In ar, this message translates to:
  /// **'وصلني الملف، اختره'**
  String get igPickFile;

  /// No description provided for @igOpenFailed.
  ///
  /// In ar, this message translates to:
  /// **'لم نستطع فتح المتصفح. افتح مركز الحسابات من تطبيق إنستغرام.'**
  String get igOpenFailed;

  /// No description provided for @pickChatTitle.
  ///
  /// In ar, this message translates to:
  /// **'اختر المحادثة'**
  String get pickChatTitle;

  /// No description provided for @pickChatSub.
  ///
  /// In ar, this message translates to:
  /// **'{count, plural, =1{وجدنا محادثة واحدة في ملفك.} =2{وجدنا محادثتين في ملفك، مرتبتين من الأكثر رسائل.} few{وجدنا {count} محادثات في ملفك، مرتبة من الأكثر رسائل.} other{وجدنا {count} محادثة في ملفك، مرتبة من الأكثر رسائل.}}'**
  String pickChatSub(int count);

  /// No description provided for @pickChatSearch.
  ///
  /// In ar, this message translates to:
  /// **'ابحث بالاسم'**
  String get pickChatSearch;

  /// No description provided for @pickChatNone.
  ///
  /// In ar, this message translates to:
  /// **'لا توجد محادثة بهذا الاسم.'**
  String get pickChatNone;

  /// No description provided for @pickChatVeryMany.
  ///
  /// In ar, this message translates to:
  /// **'كثيرة جدًا'**
  String get pickChatVeryMany;

  /// No description provided for @pickChatMany.
  ///
  /// In ar, this message translates to:
  /// **'كثيرة'**
  String get pickChatMany;

  /// No description provided for @pickChatMedium.
  ///
  /// In ar, this message translates to:
  /// **'متوسطة'**
  String get pickChatMedium;

  /// No description provided for @pickChatFew.
  ///
  /// In ar, this message translates to:
  /// **'قليلة'**
  String get pickChatFew;

  /// No description provided for @pickChatGroup.
  ///
  /// In ar, this message translates to:
  /// **'مجموعة · غير مدعومة'**
  String get pickChatGroup;

  /// No description provided for @pickChatDeleted.
  ///
  /// In ar, this message translates to:
  /// **'حساب محذوف'**
  String get pickChatDeleted;

  /// No description provided for @pickChatIncomplete.
  ///
  /// In ar, this message translates to:
  /// **'جزء ناقص'**
  String get pickChatIncomplete;

  /// No description provided for @waGuideTitle.
  ///
  /// In ar, this message translates to:
  /// **'من واتساب'**
  String get waGuideTitle;

  /// No description provided for @waGuideSub.
  ///
  /// In ar, this message translates to:
  /// **'صدّر المحادثة من واتساب، ثم اخترها هنا. يأخذ الأمر ثواني.'**
  String get waGuideSub;

  /// No description provided for @phoneType.
  ///
  /// In ar, this message translates to:
  /// **'نوع الهاتف'**
  String get phoneType;

  /// No description provided for @android.
  ///
  /// In ar, this message translates to:
  /// **'أندرويد'**
  String get android;

  /// No description provided for @iphone.
  ///
  /// In ar, this message translates to:
  /// **'آيفون'**
  String get iphone;

  /// No description provided for @waAndroid1.
  ///
  /// In ar, this message translates to:
  /// **'افتح المحادثة، ثم ⋮ في الأعلى ← «المزيد»'**
  String get waAndroid1;

  /// No description provided for @waAndroid2.
  ///
  /// In ar, this message translates to:
  /// **'اختر «نقل الدردشة»'**
  String get waAndroid2;

  /// No description provided for @waAndroid2Note.
  ///
  /// In ar, this message translates to:
  /// **'قد يظهر باسم «تصدير الدردشة» أو Export chat'**
  String get waAndroid2Note;

  /// No description provided for @waAndroid3.
  ///
  /// In ar, this message translates to:
  /// **'اختر «بلا وسائط»'**
  String get waAndroid3;

  /// No description provided for @waNoMediaNote.
  ///
  /// In ar, this message translates to:
  /// **'أسرع وأخف، ولا نحتاج صورك'**
  String get waNoMediaNote;

  /// No description provided for @waAndroid4.
  ///
  /// In ar, this message translates to:
  /// **'احفظ الملف أو شاركه مباشرة مع فلاش باك'**
  String get waAndroid4;

  /// No description provided for @waIphone1.
  ///
  /// In ar, this message translates to:
  /// **'افتح المحادثة واضغط اسم الشخص في الأعلى'**
  String get waIphone1;

  /// No description provided for @waIphone2.
  ///
  /// In ar, this message translates to:
  /// **'انزل واختر «تصدير الدردشة»'**
  String get waIphone2;

  /// No description provided for @waIphone2Note.
  ///
  /// In ar, this message translates to:
  /// **'أو Export Chat'**
  String get waIphone2Note;

  /// No description provided for @waIphone3.
  ///
  /// In ar, this message translates to:
  /// **'اختر «بدون وسائط»'**
  String get waIphone3;

  /// No description provided for @waIphone4.
  ///
  /// In ar, this message translates to:
  /// **'«حفظ في الملفات»، ثم ارجع واختر الملف هنا'**
  String get waIphone4;

  /// No description provided for @waPrivacyHint.
  ///
  /// In ar, this message translates to:
  /// **'لا تجد الخيار؟ قد تكون «خصوصية الدردشة المتقدمة» مفعّلة. أطفئها من معلومات المحادثة، ثم جرّب مرة أخرى.'**
  String get waPrivacyHint;

  /// No description provided for @pickFile.
  ///
  /// In ar, this message translates to:
  /// **'اختر الملف'**
  String get pickFile;

  /// No description provided for @preparingFile.
  ///
  /// In ar, this message translates to:
  /// **'نجهّز الملف…'**
  String get preparingFile;

  /// No description provided for @pickNotAvailable.
  ///
  /// In ar, this message translates to:
  /// **'اختيار الملف من المتصفح قادم قريبًا.'**
  String get pickNotAvailable;

  /// No description provided for @setupTitle.
  ///
  /// In ar, this message translates to:
  /// **'قبل أن نبدأ'**
  String get setupTitle;

  /// No description provided for @setupShowNames.
  ///
  /// In ar, this message translates to:
  /// **'نُظهر الأسماء في البطاقة؟'**
  String get setupShowNames;

  /// No description provided for @setupNamesFromFile.
  ///
  /// In ar, this message translates to:
  /// **'نعم، من الملف'**
  String get setupNamesFromFile;

  /// No description provided for @setupNicknames.
  ///
  /// In ar, this message translates to:
  /// **'لا، ألقاب'**
  String get setupNicknames;

  /// No description provided for @setupFirst.
  ///
  /// In ar, this message translates to:
  /// **'الطرف الأول'**
  String get setupFirst;

  /// No description provided for @setupSecond.
  ///
  /// In ar, this message translates to:
  /// **'الطرف الثاني'**
  String get setupSecond;

  /// No description provided for @setupNicknameHint.
  ///
  /// In ar, this message translates to:
  /// **'اكتب لقبًا'**
  String get setupNicknameHint;

  /// No description provided for @he.
  ///
  /// In ar, this message translates to:
  /// **'هو'**
  String get he;

  /// No description provided for @she.
  ///
  /// In ar, this message translates to:
  /// **'هي'**
  String get she;

  /// No description provided for @setupPeriod.
  ///
  /// In ar, this message translates to:
  /// **'أي فترة؟'**
  String get setupPeriod;

  /// No description provided for @periodLastWeek.
  ///
  /// In ar, this message translates to:
  /// **'آخر أسبوع'**
  String get periodLastWeek;

  /// No description provided for @periodLastMonth.
  ///
  /// In ar, this message translates to:
  /// **'آخر شهر'**
  String get periodLastMonth;

  /// No description provided for @periodLastYear.
  ///
  /// In ar, this message translates to:
  /// **'آخر سنة'**
  String get periodLastYear;

  /// No description provided for @periodWholeChat.
  ///
  /// In ar, this message translates to:
  /// **'كل المحادثة'**
  String get periodWholeChat;

  /// No description provided for @setupWord.
  ///
  /// In ar, this message translates to:
  /// **'كلمة تريد أن نعدّها؟'**
  String get setupWord;

  /// No description provided for @optional.
  ///
  /// In ar, this message translates to:
  /// **'(اختياري)'**
  String get optional;

  /// No description provided for @setupGo.
  ///
  /// In ar, this message translates to:
  /// **'اصنع فلاش باك'**
  String get setupGo;

  /// No description provided for @setupMissing.
  ///
  /// In ar, this message translates to:
  /// **'اكتب الاسمين واختر «هو» أو «هي» لكل طرف'**
  String get setupMissing;

  /// No description provided for @analyzingTitle.
  ///
  /// In ar, this message translates to:
  /// **'نحلل محادثتكم…'**
  String get analyzingTitle;

  /// No description provided for @stepOpening.
  ///
  /// In ar, this message translates to:
  /// **'نفتح الملف'**
  String get stepOpening;

  /// No description provided for @stepOpened.
  ///
  /// In ar, this message translates to:
  /// **'فتحنا الملف'**
  String get stepOpened;

  /// No description provided for @stepSorting.
  ///
  /// In ar, this message translates to:
  /// **'نرتّب الرسائل'**
  String get stepSorting;

  /// No description provided for @stepSorted.
  ///
  /// In ar, this message translates to:
  /// **'رتّبنا الرسائل'**
  String get stepSorted;

  /// No description provided for @stepCounting.
  ///
  /// In ar, this message translates to:
  /// **'نحسب الأرقام'**
  String get stepCounting;

  /// No description provided for @stepCounted.
  ///
  /// In ar, this message translates to:
  /// **'حسبنا الأرقام'**
  String get stepCounted;

  /// No description provided for @onDevice.
  ///
  /// In ar, this message translates to:
  /// **'كل هذا يحدث على جهازك'**
  String get onDevice;

  /// No description provided for @errHtmlTitle.
  ///
  /// In ar, this message translates to:
  /// **'اخترت ملف HTML'**
  String get errHtmlTitle;

  /// No description provided for @errHtmlBody.
  ///
  /// In ar, this message translates to:
  /// **'نحتاج نسخة JSON من ملف إنستغرام. اطلب التصدير مرة ثانية، واختر «JSON» في خانة التنسيق. باقي الخطوات كما هي.'**
  String get errHtmlBody;

  /// No description provided for @errGroupTitle.
  ///
  /// In ar, this message translates to:
  /// **'هذه محادثة جماعية'**
  String get errGroupTitle;

  /// No description provided for @errGroupBody.
  ///
  /// In ar, this message translates to:
  /// **'فلاش باك يعمل الآن على المحادثات بين شخصين فقط. المجموعات قادمة في نسخة قريبة.'**
  String get errGroupBody;

  /// No description provided for @errNotChatTitle.
  ///
  /// In ar, this message translates to:
  /// **'هذا الملف ليس محادثة'**
  String get errNotChatTitle;

  /// No description provided for @errNotChatBody.
  ///
  /// In ar, this message translates to:
  /// **'لم نجد داخله محادثة من واتساب أو إنستغرام. تأكد أنك اخترت الملف الصحيح، وأنه وصل كاملًا.'**
  String get errNotChatBody;

  /// No description provided for @errOneSidedTitle.
  ///
  /// In ar, this message translates to:
  /// **'المحادثة تحتاج شخصين'**
  String get errOneSidedTitle;

  /// No description provided for @errOneSidedBody.
  ///
  /// In ar, this message translates to:
  /// **'وجدنا رسائل من طرف واحد فقط، فلا يوجد ما نقارنه. جرّب محادثة يكتب فيها الطرفان.'**
  String get errOneSidedBody;

  /// No description provided for @errCalendarTitle.
  ///
  /// In ar, this message translates to:
  /// **'تقويم هاتفك مختلف'**
  String get errCalendarTitle;

  /// No description provided for @errCalendarBody.
  ///
  /// In ar, this message translates to:
  /// **'يبدو أن هاتفك يكتب التواريخ بالتقويم الهجري، فلا نستطيع حسابها بدقة. غيّر التقويم إلى الميلادي من إعدادات الهاتف، ثم صدّر المحادثة من جديد.'**
  String get errCalendarBody;

  /// No description provided for @errMissingPartTitle.
  ///
  /// In ar, this message translates to:
  /// **'يبدو أن جزءًا ناقصًا'**
  String get errMissingPartTitle;

  /// No description provided for @errMissingPartBody.
  ///
  /// In ar, this message translates to:
  /// **'إنستغرام قسّم ملفك إلى عدة أجزاء. اختر كل الأجزاء معًا في المرة نفسها، ولا تحتاج إلى فك ضغطها.'**
  String get errMissingPartBody;

  /// No description provided for @errBrowserTitle.
  ///
  /// In ar, this message translates to:
  /// **'افتح الموقع في Safari أو Chrome'**
  String get errBrowserTitle;

  /// No description provided for @errBrowserBody.
  ///
  /// In ar, this message translates to:
  /// **'هذا المتصفح لا يستطيع تحليل المحادثة على جهازك. انسخ الرابط وافتحه في Safari أو Chrome، ولن يُرفع شيء.'**
  String get errBrowserBody;

  /// No description provided for @errEmptyTitle.
  ///
  /// In ar, this message translates to:
  /// **'لا رسائل في هذه المحادثة'**
  String get errEmptyTitle;

  /// No description provided for @errEmptyBody.
  ///
  /// In ar, this message translates to:
  /// **'لم نجد في هذه المحادثة رسائل يمكن عدّها. جرّب محادثة أخرى.'**
  String get errEmptyBody;

  /// No description provided for @errProtectedTitle.
  ///
  /// In ar, this message translates to:
  /// **'الملف مقفل بكلمة سر'**
  String get errProtectedTitle;

  /// No description provided for @errProtectedBody.
  ///
  /// In ar, this message translates to:
  /// **'لا نستطيع فتح ملف مضغوط محمي بكلمة سر. صدّر المحادثة من جديد واختر الملف كما هو.'**
  String get errProtectedBody;

  /// No description provided for @errUnexpectedTitle.
  ///
  /// In ar, this message translates to:
  /// **'حدث خطأ غير متوقع'**
  String get errUnexpectedTitle;

  /// No description provided for @errUnexpectedBody.
  ///
  /// In ar, this message translates to:
  /// **'لم نستطع تحليل هذا الملف. جرّب مرة أخرى، أو اختر ملفًا آخر.'**
  String get errUnexpectedBody;

  /// No description provided for @errOpenInstagramGuide.
  ///
  /// In ar, this message translates to:
  /// **'افتح دليل إنستغرام'**
  String get errOpenInstagramGuide;

  /// No description provided for @errPickAnotherFile.
  ///
  /// In ar, this message translates to:
  /// **'اختر ملفًا آخر'**
  String get errPickAnotherFile;

  /// No description provided for @errPickAnotherChat.
  ///
  /// In ar, this message translates to:
  /// **'اختر محادثة أخرى'**
  String get errPickAnotherChat;

  /// No description provided for @errOpenGuide.
  ///
  /// In ar, this message translates to:
  /// **'افتح الدليل'**
  String get errOpenGuide;

  /// No description provided for @errCalendarOk.
  ///
  /// In ar, this message translates to:
  /// **'فهمت، سأصدّرها مجددًا'**
  String get errCalendarOk;

  /// No description provided for @errPickAllParts.
  ///
  /// In ar, this message translates to:
  /// **'اختر كل الأجزاء'**
  String get errPickAllParts;

  /// No description provided for @errCopyLink.
  ///
  /// In ar, this message translates to:
  /// **'انسخ الرابط'**
  String get errCopyLink;

  /// No description provided for @linkCopied.
  ///
  /// In ar, this message translates to:
  /// **'نُسخ الرابط'**
  String get linkCopied;

  /// No description provided for @resultHint.
  ///
  /// In ar, this message translates to:
  /// **'اضغط على أي خانة لترى تفاصيلها'**
  String get resultHint;

  /// Desktop: in the empty details pane beside the card.
  ///
  /// In ar, this message translates to:
  /// **'اضغط على أي خانة في البطاقة لترى تفاصيلها هنا'**
  String get paneHint;

  /// Desktop: secondary button, only where the browser can share files.
  ///
  /// In ar, this message translates to:
  /// **'شارك'**
  String get share;

  /// No description provided for @saveImage.
  ///
  /// In ar, this message translates to:
  /// **'احفظ الصورة'**
  String get saveImage;

  /// No description provided for @shareToStory.
  ///
  /// In ar, this message translates to:
  /// **'شارك في الستوري'**
  String get shareToStory;

  /// No description provided for @shareFailed.
  ///
  /// In ar, this message translates to:
  /// **'لم نستطع فتح المشاركة. جرّب مرة أخرى.'**
  String get shareFailed;

  /// No description provided for @startOver.
  ///
  /// In ar, this message translates to:
  /// **'محادثة أخرى'**
  String get startOver;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['ar', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
