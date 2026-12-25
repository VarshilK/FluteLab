import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

Stream<String> postLines(
  Uri url,
  String body, [
  Map<String, String> headers = const {},
]) {
  final abort = web.AbortController();
  late final StreamController<String> lines;
  lines = StreamController(
    onListen: () async {
      try {
        final response = await web.window
            .fetch(
              url.toString().toJS,
              web.RequestInit(
                method: 'POST',
                headers:
                    {'content-type': 'application/json', ...headers}.jsify()!
                        as web.HeadersInit,
                body: body.toJS,
                signal: abort.signal,
              ),
            )
            .toDart;
        final reader =
            response.body!.getReader() as web.ReadableStreamDefaultReader;
        final decoder = web.TextDecoder();
        var pending = '';
        while (true) {
          final chunk = await reader.read().toDart;
          if (chunk.done) break;
          pending += decoder.decode(
            chunk.value as JSUint8Array,
            web.TextDecodeOptions(stream: true),
          );
          final parts = pending.split('\n');
          pending = parts.removeLast();
          parts.forEach(lines.add);
        }
        if (pending.isNotEmpty) lines.add(pending);
      } catch (e) {
        if (!abort.signal.aborted) lines.addError(e);
      }
      await lines.close();
    },
    onCancel: () => abort.abort(),
  );
  return lines.stream;
}
