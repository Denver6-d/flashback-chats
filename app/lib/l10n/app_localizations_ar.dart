// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get appName => 'فلاش باك';

  @override
  String get wordmark => 'فلاش باك';

  @override
  String get otherLanguage => 'English';

  @override
  String get back => 'رجوع';

  @override
  String get cancel => 'إلغاء';

  @override
  String get close => 'إغلاق';

  @override
  String get homeTagline => 'حكاية محادثتكم… بالأرقام';

  @override
  String get homeQuestion => 'من أين جاءت المحادثة؟';

  @override
  String get instagram => 'إنستغرام';

  @override
  String get whatsapp => 'واتساب';

  @override
  String get homeInstagramSub => 'ملف ‎.zip من «تصدير معلوماتك»';

  @override
  String get homeWhatsappSub => 'ملف ‎.zip أو ‎.txt من «تصدير الدردشة»';

  @override
  String get homeExplain =>
      'محادثتكم في بطاقة واحدة: من يكتب أكثر، ومن يرد أسرع.';

  @override
  String get homeHowTitle => 'كيف يعمل؟';

  @override
  String get homeHow1 => 'صدّر المحادثة من إنستغرام أو واتساب';

  @override
  String get homeHow2 => 'اختر الملف هنا';

  @override
  String get homeHow3 => 'شاهد حكايتكم بالأرقام';

  @override
  String get homeNoFile => 'ما عندك ملف؟ جرّب مثالًا';

  @override
  String get demoInstagram => 'مثال إنستغرام';

  @override
  String get demoWhatsapp => 'مثال واتساب';

  @override
  String get demoUser1 => 'المستخدم 1';

  @override
  String get demoUser2 => 'المستخدم 2';

  @override
  String get homePrivacy =>
      'كل التحليل يتم على جهازك. لا شيء يُرفع إلى أي مكان.';

  @override
  String get igGuideTitle => 'من إنستغرام';

  @override
  String get igGuideSub => 'اطلب ملف رسائلك مرة واحدة، ثم اختره هنا.';

  @override
  String get igOpenExport => 'افتح صفحة التصدير';

  @override
  String get igChooseThree => 'ثم اختر هذه الثلاثة فقط:';

  @override
  String get igStep1 => 'الرسائل فقط';

  @override
  String get igStep2 => 'التنسيق: JSON';

  @override
  String get igStep2Note => 'أهم خطوة، لا تختر HTML';

  @override
  String get igStep3 => 'النطاق الزمني: كل الوقت';

  @override
  String get igStep3Note => 'لا تتركه على سنة واحدة';

  @override
  String get igWait =>
      'سيصلك بريد عندما يجهز الملف، خلال ساعات وأحيانًا يومين.';

  @override
  String get igPickFile => 'وصلني الملف، اختره';

  @override
  String get igOpenFailed =>
      'لم نستطع فتح المتصفح. افتح مركز الحسابات من تطبيق إنستغرام.';

  @override
  String get pickChatTitle => 'اختر المحادثة';

  @override
  String pickChatSub(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'وجدنا $count محادثة في ملفك، مرتبة من الأكثر رسائل.',
      few: 'وجدنا $count محادثات في ملفك، مرتبة من الأكثر رسائل.',
      two: 'وجدنا محادثتين في ملفك، مرتبتين من الأكثر رسائل.',
      one: 'وجدنا محادثة واحدة في ملفك.',
    );
    return '$_temp0';
  }

  @override
  String get pickChatSearch => 'ابحث بالاسم';

  @override
  String get pickChatNone => 'لا توجد محادثة بهذا الاسم.';

  @override
  String get pickChatVeryMany => 'كثيرة جدًا';

  @override
  String get pickChatMany => 'كثيرة';

  @override
  String get pickChatMedium => 'متوسطة';

  @override
  String get pickChatFew => 'قليلة';

  @override
  String get pickChatGroup => 'مجموعة · غير مدعومة';

  @override
  String get pickChatDeleted => 'حساب محذوف';

  @override
  String get pickChatIncomplete => 'جزء ناقص';

  @override
  String get waGuideTitle => 'من واتساب';

  @override
  String get waGuideSub =>
      'صدّر المحادثة من واتساب، ثم اخترها هنا. يأخذ الأمر ثواني.';

  @override
  String get phoneType => 'نوع الهاتف';

  @override
  String get android => 'أندرويد';

  @override
  String get iphone => 'آيفون';

  @override
  String get waAndroid1 => 'افتح المحادثة، ثم ⋮ في الأعلى ← «المزيد»';

  @override
  String get waAndroid2 => 'اختر «نقل الدردشة»';

  @override
  String get waAndroid2Note => 'قد يظهر باسم «تصدير الدردشة» أو Export chat';

  @override
  String get waAndroid3 => 'اختر «بلا وسائط»';

  @override
  String get waNoMediaNote => 'أسرع وأخف، ولا نحتاج صورك';

  @override
  String get waAndroid4 => 'احفظ الملف أو شاركه مباشرة مع فلاش باك';

  @override
  String get waIphone1 => 'افتح المحادثة واضغط اسم الشخص في الأعلى';

  @override
  String get waIphone2 => 'انزل واختر «تصدير الدردشة»';

  @override
  String get waIphone2Note => 'أو Export Chat';

  @override
  String get waIphone3 => 'اختر «بدون وسائط»';

  @override
  String get waIphone4 => '«حفظ في الملفات»، ثم ارجع واختر الملف هنا';

  @override
  String get waPrivacyHint =>
      'لا تجد الخيار؟ قد تكون «خصوصية الدردشة المتقدمة» مفعّلة. أطفئها من معلومات المحادثة، ثم جرّب مرة أخرى.';

  @override
  String get pickFile => 'اختر الملف';

  @override
  String get preparingFile => 'نجهّز الملف…';

  @override
  String get pickNotAvailable => 'اختيار الملف من المتصفح قادم قريبًا.';

  @override
  String get setupTitle => 'قبل أن نبدأ';

  @override
  String get setupShowNames => 'نُظهر الأسماء في البطاقة؟';

  @override
  String get setupNamesFromFile => 'نعم، من الملف';

  @override
  String get setupNicknames => 'لا، ألقاب';

  @override
  String get setupFirst => 'الطرف الأول';

  @override
  String get setupSecond => 'الطرف الثاني';

  @override
  String get setupNicknameHint => 'اكتب لقبًا';

  @override
  String get he => 'هو';

  @override
  String get she => 'هي';

  @override
  String get setupPeriod => 'أي فترة؟';

  @override
  String get periodLastWeek => 'آخر أسبوع';

  @override
  String get periodLastMonth => 'آخر شهر';

  @override
  String get periodLastYear => 'آخر سنة';

  @override
  String get periodWholeChat => 'كل المحادثة';

  @override
  String get setupWord => 'كلمة تريد أن نعدّها؟';

  @override
  String get optional => '(اختياري)';

  @override
  String get setupGo => 'اصنع فلاش باك';

  @override
  String get setupMissing => 'اكتب الاسمين واختر «هو» أو «هي» لكل طرف';

  @override
  String get analyzingTitle => 'نحلل محادثتكم…';

  @override
  String get stepOpening => 'نفتح الملف';

  @override
  String get stepOpened => 'فتحنا الملف';

  @override
  String get stepSorting => 'نرتّب الرسائل';

  @override
  String get stepSorted => 'رتّبنا الرسائل';

  @override
  String get stepCounting => 'نحسب الأرقام';

  @override
  String get stepCounted => 'حسبنا الأرقام';

  @override
  String get onDevice => 'كل هذا يحدث على جهازك';

  @override
  String get errHtmlTitle => 'اخترت ملف HTML';

  @override
  String get errHtmlBody =>
      'نحتاج نسخة JSON من ملف إنستغرام. اطلب التصدير مرة ثانية، واختر «JSON» في خانة التنسيق. باقي الخطوات كما هي.';

  @override
  String get errGroupTitle => 'هذه محادثة جماعية';

  @override
  String get errGroupBody =>
      'فلاش باك يعمل الآن على المحادثات بين شخصين فقط. المجموعات قادمة في نسخة قريبة.';

  @override
  String get errNotChatTitle => 'هذا الملف ليس محادثة';

  @override
  String get errNotChatBody =>
      'لم نجد داخله محادثة من واتساب أو إنستغرام. تأكد أنك اخترت الملف الصحيح، وأنه وصل كاملًا.';

  @override
  String get errOneSidedTitle => 'المحادثة تحتاج شخصين';

  @override
  String get errOneSidedBody =>
      'وجدنا رسائل من طرف واحد فقط، فلا يوجد ما نقارنه. جرّب محادثة يكتب فيها الطرفان.';

  @override
  String get errCalendarTitle => 'تقويم هاتفك مختلف';

  @override
  String get errCalendarBody =>
      'يبدو أن هاتفك يكتب التواريخ بالتقويم الهجري، فلا نستطيع حسابها بدقة. غيّر التقويم إلى الميلادي من إعدادات الهاتف، ثم صدّر المحادثة من جديد.';

  @override
  String get errMissingPartTitle => 'يبدو أن جزءًا ناقصًا';

  @override
  String get errMissingPartBody =>
      'إنستغرام قسّم ملفك إلى عدة أجزاء. اختر كل الأجزاء معًا في المرة نفسها، ولا تحتاج إلى فك ضغطها.';

  @override
  String get errBrowserTitle => 'افتح الموقع في Safari أو Chrome';

  @override
  String get errBrowserBody =>
      'هذا المتصفح لا يستطيع تحليل المحادثة على جهازك. انسخ الرابط وافتحه في Safari أو Chrome، ولن يُرفع شيء.';

  @override
  String get errEmptyTitle => 'لا رسائل في هذه المحادثة';

  @override
  String get errEmptyBody =>
      'لم نجد في هذه المحادثة رسائل يمكن عدّها. جرّب محادثة أخرى.';

  @override
  String get errProtectedTitle => 'الملف مقفل بكلمة سر';

  @override
  String get errProtectedBody =>
      'لا نستطيع فتح ملف مضغوط محمي بكلمة سر. صدّر المحادثة من جديد واختر الملف كما هو.';

  @override
  String get errUnexpectedTitle => 'حدث خطأ غير متوقع';

  @override
  String get errUnexpectedBody =>
      'لم نستطع تحليل هذا الملف. جرّب مرة أخرى، أو اختر ملفًا آخر.';

  @override
  String get errOpenInstagramGuide => 'افتح دليل إنستغرام';

  @override
  String get errPickAnotherFile => 'اختر ملفًا آخر';

  @override
  String get errPickAnotherChat => 'اختر محادثة أخرى';

  @override
  String get errOpenGuide => 'افتح الدليل';

  @override
  String get errCalendarOk => 'فهمت، سأصدّرها مجددًا';

  @override
  String get errPickAllParts => 'اختر كل الأجزاء';

  @override
  String get errCopyLink => 'انسخ الرابط';

  @override
  String get linkCopied => 'نُسخ الرابط';

  @override
  String get resultHint => 'اضغط على أي خانة لترى تفاصيلها';

  @override
  String get paneHint => 'اضغط على أي خانة في البطاقة لترى تفاصيلها هنا';

  @override
  String get share => 'شارك';

  @override
  String get saveImage => 'احفظ الصورة';

  @override
  String get shareToStory => 'شارك في الستوري';

  @override
  String get shareFailed => 'لم نستطع فتح المشاركة. جرّب مرة أخرى.';

  @override
  String get startOver => 'محادثة أخرى';
}
