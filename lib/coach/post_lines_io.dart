import 'dart:convert';
import 'dart:io';

Stream<String> postLines(
  Uri url,
  String body, [
  Map<String, String> headers = const {},
]) async* {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
  try {
    final request = await client.postUrl(url);
    request.headers.contentType = ContentType.json;
    headers.forEach(request.headers.set);
    request.add(utf8.encode(body));
    final response = await request.close();
    yield* response.transform(utf8.decoder).transform(const LineSplitter());
  } finally {
    client.close(force: true);
  }
}
