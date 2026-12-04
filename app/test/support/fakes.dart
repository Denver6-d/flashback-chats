import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show Locale;

import 'package:flashback/platform/demo_link.dart';
import 'package:flashback/platform/language/language_store.dart';
import 'package:flashback/platform/picker/source_picker.dart';
import 'package:flashback/platform/runner/analysis_runner.dart';
import 'package:flashback/platform/services.dart';
import 'package:flashback/platform/share/card_sharer.dart';
import 'package:flashback/platform/share/incoming_shares.dart';
import 'package:flashback_core/flashback_core.dart';

const String nnbsp = '\u{202F}';

/// An invented 1:1 WhatsApp chat (Android, English): four messages a day for
/// [days] days in March 2026. Sara Test writes first.
///
/// Per day: Sara "good morning Omar", Omar "Good Morning! lol", Sara a media
/// placeholder, Omar "see you tomorrow".
String inventedChat({int days = 12}) {
  final b = StringBuffer()
    ..writeln(
      '3/1/26, 8:59${nnbsp}am - Messages and calls are end-to-end '
      'encrypted. Only people in this chat can read, listen to, or share '
      'them.',
    );
  for (var d = 1; d <= days; d++) {
    b
      ..writeln('3/$d/26, 9:00${nnbsp}am - Sara Test: good morning Omar')
      ..writeln('3/$d/26, 9:02${nnbsp}am - Omar Test: Good Morning! lol')
      ..writeln('3/$d/26, 9:03${nnbsp}am - Sara Test: <Media omitted>')
      ..writeln('3/$d/26, 8:00${nnbsp}pm - Omar Test: see you tomorrow');
  }
  return b.toString();
}

/// A three-person chat: must be rejected as a group.
String inventedGroupChat() {
  final b = StringBuffer();
  for (var d = 1; d <= 3; d++) {
    for (final name in ['Sara Test', 'Omar Test', 'Khalid Test']) {
      b
        ..writeln('4/$d/26, 9:00${nnbsp}am - $name: hello everyone')
        ..writeln('4/$d/26, 9:05${nnbsp}am - $name: how are you');
    }
  }
  return b.toString();
}

/// Only one person wrote.
String inventedOneSidedChat() => [
  for (var d = 1; d <= 3; d++)
    '4/$d/26, 9:00${nnbsp}am - Sara Test: note to self $d',
].join('\n');

/// Dates in a Hijri year: must be rejected as non-Gregorian.
String inventedHijriChat() => [
  '13/6/1448, 10:00 - Sara Test: hello',
  '14/6/1448, 10:00 - Omar Test: hi',
].join('\n');

/// A temporary folder with synthetic files, shaped like the Android picker's
/// cache (`…/cache/file_picker/<id>/name`). Deleted by [dispose].
class SyntheticFiles {
  SyntheticFiles() : root = Directory.systemTemp.createTempSync('flashback_');

  final Directory root;
  int _n = 0;

  PickedFile write(String name, String content) =>
      writeBytes(name, Uint8List.fromList(utf8.encode(content)));

  PickedFile writeBytes(String name, Uint8List bytes) {
    final dir = Directory('${root.path}/cache/file_picker/${_n++}')
      ..createSync(recursive: true);
    final file = File('${dir.path}/$name')..writeAsBytesSync(bytes);
    return PickedFile(name: name, path: file.path);
  }

  void dispose() {
    if (root.existsSync()) root.deleteSync(recursive: true);
  }

  /// Bytes of chat-like files left on disk (none after a clean run).
  int get bytesOnDisk => root.existsSync()
      ? root
            .listSync(recursive: true)
            .whereType<File>()
            .fold(0, (sum, f) => sum + f.lengthSync())
      : 0;
}

/// A picker that returns prepared files, and deletes them on [discard] like
/// the real one deletes its cache copies.
class FakePicker implements SourcePicker {
  FakePicker([List<PickedFile?> files = const []]) : queue = [...files];

  /// What the next calls to [pickChatFile] return; null means "cancelled".
  final List<PickedFile?> queue;
  final List<PickedFile> discarded = [];
  int pickCalls = 0;
  int clearCalls = 0;
  bool supported = true;
  Object? failWith;

  @override
  bool get isSupported => supported;

  @override
  Future<PickedFile?> pickChatFile() async {
    pickCalls++;
    final failure = failWith;
    if (failure != null) throw failure;
    return queue.isEmpty ? null : queue.removeAt(0);
  }

  /// What the next calls to [pickZipFiles] return; empty means "cancelled".
  final List<List<PickedFile>> zipQueue = [];
  int zipCalls = 0;

  /// When set, the files are "being copied" until it completes.
  Completer<void>? holdZips;

  @override
  Future<List<PickedFile>> pickZipFiles({void Function()? onPreparing}) async {
    zipCalls++;
    final failure = failWith;
    if (failure != null) throw failure;
    final files = zipQueue.isEmpty ? <PickedFile>[] : zipQueue.removeAt(0);
    final hold = holdZips;
    if (hold != null) {
      onPreparing?.call();
      await hold.future;
    }
    return files;
  }

  @override
  Future<void> discard(PickedFile file) async {
    discarded.add(file);
    final f = File(file.path);
    if (f.existsSync()) f.deleteSync();
  }

  @override
  Future<void> clearLeftovers() async {
    clearCalls++;
  }
}

/// Runs the real analysis session on the test's own isolate, with file reads
/// done synchronously, so widget tests can drive the whole pipeline with
/// `pump`. The app itself always analyses in a background isolate.
class InProcessRunner implements AnalysisRunner {
  InProcessRunner({this.holdInspect, this.holdSelect, this.holdAnalyze});

  /// When set, the call waits for it: lets a test look at the progress screen.
  final Completer<void>? holdInspect;
  final Completer<void>? holdSelect;
  final Completer<void>? holdAnalyze;

  final AnalysisSession _session = AnalysisSession();
  final Completer<void> _cancelSignal = Completer<void>();

  bool cancelled = false;
  int inspectCalls = 0;
  int selectCalls = 0;
  int analyzeCalls = 0;
  Period? lastPeriod;
  String? lastWord;

  /// True if the picked file still existed when the inspection finished.
  bool? fileExistedAfterInspect;

  Future<T> _guard<T>(Future<T> Function() body) {
    if (cancelled) return Future.error(const AnalysisCancelled());
    return Future.any([
      body(),
      _cancelSignal.future.then<T>((_) => throw const AnalysisCancelled()),
    ]);
  }

  @override
  Future<ChatInspection> inspect(
    PickedFile file, {
    RunnerProgress? onProgress,
  }) {
    final path = file.path;
    inspectCalls++;
    return _guard(() async {
      await holdInspect?.future;
      final Uint8List bytes;
      try {
        // A bundled sample comes as bytes, a picked file as a path.
        bytes = file.bytes ?? File(path).readAsBytesSync();
      } on FileSystemException {
        throw const AnalysisFailure('FileSystemException');
      }
      final info = await _session.inspect(
        MemoryByteSource(bytes),
        onProgress: onProgress,
      );
      fileExistedAfterInspect = File(path).existsSync();
      return info;
    });
  }

  @override
  Future<List<IgConversation>> openInstagram(
    List<PickedFile> parts, {
    RunnerProgress? onProgress,
  }) {
    inspectCalls++;
    return _guard(() async {
      await holdInspect?.future;
      final list = await _session.openInstagram([
        for (final part in parts)
          MemoryByteSource(part.bytes ?? File(part.path).readAsBytesSync()),
      ], onProgress: onProgress);
      // The same trip through JSON the isolate boundary makes.
      return [
        for (final c in list)
          IgConversation.fromJson(
            jsonDecode(jsonEncode(c.toJson())) as Map<String, Object?>,
          ),
      ];
    });
  }

  @override
  Future<ChatInspection> selectConversation(
    int id, {
    RunnerProgress? onProgress,
  }) {
    selectCalls++;
    return _guard(() async {
      await holdSelect?.future;
      return _session.selectConversation(
        id,
        localTime: (utcMs) => utcMs,
        onProgress: onProgress,
      );
    });
  }

  @override
  Future<AnalysisResult> analyze({
    required Period period,
    String? customWord,
    RunnerProgress? onProgress,
  }) {
    analyzeCalls++;
    lastPeriod = period;
    lastWord = customWord;
    return _guard(() async {
      await holdAnalyze?.future;
      final result = await _session.analyze(
        period: period,
        customWord: customWord,
        onProgress: onProgress,
      );
      // The same trip through JSON the isolate boundary makes.
      return AnalysisResult.fromJson(
        jsonDecode(jsonEncode(result.toJson())) as Map<String, Object?>,
      );
    });
  }

  @override
  void cancel() {
    cancelled = true;
    _session.dispose();
    if (!_cancelSignal.isCompleted) _cancelSignal.complete();
  }

  @override
  void dispose() => cancel();
}

/// Records what would have been shared.
class FakeSharer implements CardSharer {
  final List<Uint8List> shared = [];
  bool succeed = true;

  @override
  bool canShare = true;

  @override
  Future<bool> sharePng(Uint8List png) async {
    shared.add(png);
    return succeed;
  }

  final List<Uint8List> saved = [];

  @override
  Future<void> savePng(Uint8List png) async => saved.add(png);
}

/// Shares "from another app", sent by the test.
class FakeShares implements IncomingShares {
  final StreamController<IncomingShare> _controller =
      StreamController<IncomingShare>.broadcast();

  /// The share that "started the app".
  IncomingShare? initial;

  void send(PickedFile? file) => _controller.add(IncomingShare(file));

  @override
  Future<IncomingShare?> takeInitial() async {
    final share = initial;
    initial = null;
    return share;
  }

  @override
  Stream<IncomingShare> get incoming => _controller.stream;
}

/// A language store like the website's, in memory.
class FakeLanguage implements LanguageStore {
  FakeLanguage({this.initial = const Locale('ar')});

  @override
  final Locale initial;
  final List<Locale> saved = [];

  @override
  void save(Locale chosen) => saved.add(chosen);
}

/// The website's `?demo=` link, in memory.
class FakeDemoLink implements DemoLink {
  FakeDemoLink([this.requested]);

  @override
  String? requested;
  int cleared = 0;

  @override
  void clear() {
    cleared++;
    requested = null;
  }
}

/// The app's real sample chats, read from the source tree (`flutter test`
/// runs in app/). Synchronous, so a widget test can drive it with `pump`.
Future<Uint8List> loadSampleFromDisk(String asset) async =>
    File(asset).readAsBytesSync();

/// Fake platform services for one test.
class FakeServices {
  FakeServices({
    List<PickedFile?> files = const [],
    this.runnerFactory,
    this.language = const DeviceLanguage(),
    this.website = false,
    String? demoLink,
    this.loadSample = loadSampleFromDisk,
  }) : picker = FakePicker(files),
       demoLink = FakeDemoLink(demoLink);

  /// What the app was "opened with": the value of `?demo=`.
  final FakeDemoLink demoLink;

  /// Assets asked for, in order.
  final List<String> samplesLoaded = [];
  final Future<Uint8List> Function(String asset) loadSample;

  final LanguageStore language;

  /// The website has layouts of its own on wide windows.
  final bool website;

  final FakePicker picker;
  final FakeSharer sharer = FakeSharer();
  final FakeShares shares = FakeShares();
  final List<InProcessRunner> runners = [];
  final List<Uri> openedUrls = [];

  /// Answers of the next `openUrl` calls; true when empty.
  final List<bool> openUrlAnswers = [];
  final InProcessRunner Function()? runnerFactory;

  InProcessRunner get runner => runners.last;

  late final AppServices services = AppServices(
    picker: picker,
    newRunner: () {
      final r = runnerFactory?.call() ?? InProcessRunner();
      runners.add(r);
      return r;
    },
    sharer: sharer,
    openUrl: (url) async {
      openedUrls.add(url);
      return openUrlAnswers.isEmpty ? true : openUrlAnswers.removeAt(0);
    },
    shares: shares,
    language: language,
    wideLayouts: website,
    loadSample: (asset) {
      samplesLoaded.add(asset);
      return loadSample(asset);
    },
    demoLink: demoLink,
  );
}
