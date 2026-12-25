import 'dart:convert';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import '../account/account.dart';
import '../app/settings.dart';
import 'coach.dart';
import 'post_lines.dart';

/// The server's address. --dart-define=COACH_URL=... overrides the Supabase
/// coach function, for example to use the local test server.
const coachUrl = String.fromEnvironment('COACH_URL');

String get coachAddress => coachUrl.isNotEmpty
    ? coachUrl
    : supabaseConfigured
    ? '$supabaseUrl/functions/v1/coach'
    : '';

Future<void> connectCoach() async {
  if (coachAddress.isEmpty) return;
  final saved = await SharedPreferences.getInstance();
  var device = saved.getString('coachDevice');
  if (device == null) {
    final random = Random.secure();
    device = [
      for (var i = 0; i < 16; i++)
        random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ].join();
    await saved.setString('coachDevice', device);
  }
  final until = DateTime.tryParse(saved.getString('coachRestUntil') ?? '');
  if (until != null && DateTime.now().isBefore(until)) {
    coachRest.value = CoachRest(
      until,
      saved.getString('coachRestMessage') ?? usedUp,
    );
  }
  coachRest.addListener(() async {
    final rest = coachRest.value;
    if (rest == null) {
      await saved.remove('coachRestUntil');
      await saved.remove('coachRestMessage');
      return;
    }
    await saved.setString('coachRestUntil', rest.until.toIso8601String());
    await saved.setString('coachRestMessage', rest.message);
  });
  final coach = HttpCoach(Uri.parse(coachAddress), device);
  createCoach = () => coach;
}

/// Talks to the coach server. Each reply line is one JSON object:
/// {"text": ...} pieces, then {"done": true}, or {"error": ...} at any point.
/// An error with "retry": false hides Try again. "until", on an error or on
/// a "done" with "left": 0, blocks new questions until that time.
class HttpCoach implements Coach {
  HttpCoach(this.url, this.device, {this.post = postLines});

  final Uri url;
  final String device;
  final Stream<String> Function(
    Uri url,
    String body,
    Map<String, String> headers,
  )
  post;

  @override
  Stream<String> ask(List<CoachMessage> conversation) async* {
    final body = jsonEncode({
      'device': device,
      'instrument': settings.instrument.value.label,
      'messages': [
        for (final m in conversation)
          {
            'role': m.fromStudent ? 'student' : 'coach',
            'text': m.text,
            if (m.attachment case final a?)
              'attachment': {'title': a.title, 'details': a.details},
          },
      ],
    });
    var done = false;
    final token = accounts.accessToken;
    final headers = {
      if (supabaseConfigured) 'apikey': supabaseKey,
      if (token != null) 'authorization': 'Bearer $token',
    };
    await for (final line in post(url, body, headers)) {
      if (line.trim().isEmpty) continue;
      final event = jsonDecode(line);
      if (event is! Map) continue;
      final until = DateTime.tryParse('${event['until']}');
      if (event['error'] case final String message) {
        throw CoachException(
          message,
          canRetry: event['retry'] != false,
          rest: until == null ? null : CoachRest(until, message),
        );
      }
      if (event['text'] case final String text) yield text;
      if (event['done'] == true) {
        done = true;
        if (event['left'] == 0 && until != null) {
          final more = accounts.connected && !signedIn;
          coachRest.value = CoachRest(until, more ? usedUpSignIn : usedUp);
        }
      }
    }
    if (!done) {
      throw const CoachException('The answer was cut off. Try again.');
    }
  }
}
