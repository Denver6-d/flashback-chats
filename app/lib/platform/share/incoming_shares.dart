import 'dart:async';

import 'package:flutter/services.dart';

import '../picker/source_picker.dart';

/// A file another app shared with Flashback (Android: WhatsApp → Export chat
/// → Flashback). [file] is null when the share carried no usable file.
class IncomingShare {
  const IncomingShare(this.file);

  final PickedFile? file;
}

/// Files shared with the app, from the system share sheet.
abstract class IncomingShares {
  /// The share that started the app, if any. Called once, at startup.
  Future<IncomingShare?> takeInitial();

  /// Shares that arrive while the app is running.
  Stream<IncomingShare> get incoming;
}

/// No share target (web, desktop, tests that do not need one).
class NoIncomingShares implements IncomingShares {
  const NoIncomingShares();

  @override
  Future<IncomingShare?> takeInitial() async => null;

  @override
  Stream<IncomingShare> get incoming => const Stream.empty();
}

/// Android: shares received by `MainActivity`, which copies the shared stream
/// into the app's cache (`cache/shared_import/`) and passes its path here.
class ChannelIncomingShares implements IncomingShares {
  ChannelIncomingShares() {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'incoming') {
        _controller.add(_decode(call.arguments));
      }
    });
  }

  static const MethodChannel _channel = MethodChannel(
    'io.github.denver6d.flashback/share',
  );

  final StreamController<IncomingShare> _controller =
      StreamController<IncomingShare>.broadcast();

  static IncomingShare _decode(Object? arguments) {
    if (arguments is Map) {
      final path = arguments['path'];
      final name = arguments['name'];
      if (path is String && path.isNotEmpty) {
        return IncomingShare(
          PickedFile(name: name is String ? name : 'shared', path: path),
        );
      }
    }
    return const IncomingShare(null);
  }

  @override
  Future<IncomingShare?> takeInitial() async {
    try {
      final initial = await _channel.invokeMethod<Object?>('takeInitial');
      return initial == null ? null : _decode(initial);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  @override
  Stream<IncomingShare> get incoming => _controller.stream;
}
