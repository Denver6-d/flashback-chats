// Entry point of the analysis Web Worker. Compiled with
//   dart compile js -O2 -o build/web/flashback_worker.js \
//       packages/flashback_worker/web/worker.dart
// by tool/build_web.dart. It imports flashback_core and nothing that talks
// to the network.
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:flashback_worker/protocol.dart';
import 'package:flashback_worker/worker_host.dart';
import 'package:web/web.dart' as web;

@JS('self')
external web.DedicatedWorkerGlobalScope get _self;

void main() {
  final host = WorkerHost((json) => _self.postMessage(json.toJS));
  _self.onmessage = ((web.MessageEvent event) {
    final data = event.data;
    if (data.isA<JSString>()) {
      host.command((data! as JSString).toDart);
      return;
    }
    if (data.isA<JSObject>()) {
      final message = data! as JSObject;
      final type = message.getProperty<JSAny?>('t'.toJS);
      final file = message.getProperty<JSAny?>('file'.toJS);
      if (type.isA<JSString>() &&
          (type! as JSString).toDart == WorkerMessage.inspect &&
          file.isA<web.Blob>()) {
        host.inspect(file! as web.Blob);
      }
    }
  }).toJS;
  host.sendReady();
}
