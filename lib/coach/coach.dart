import 'dart:async';

import 'package:flutter/foundation.dart';

/// Where answers come from. The app never talks to an AI provider directly;
/// the real version will call FluteLab's own server. See plan.md, section 7.
abstract class Coach {
  /// Streams the answer in pieces as it is written. The last message in
  /// [conversation] is the question.
  Stream<String> ask(List<CoachMessage> conversation);
}

/// A problem with a message that is safe to show, such as a daily limit.
class CoachException implements Exception {
  const CoachException(this.message);
  final String message;
}

/// Returns null until the server exists. Replaced in tests.
Coach? Function() createCoach = () => null;

/// A finished scale that the student can choose to attach to a question.
class PracticeResult {
  const PracticeResult(this.title, this.details);

  final String title;

  /// Measurements only, never sound.
  final String details;
}

final lastPractice = ValueNotifier<PracticeResult?>(null);

class CoachMessage {
  CoachMessage.student(this.text, {this.attachment}) : fromStudent = true;
  CoachMessage.coach() : fromStudent = false, text = '', attachment = null;

  final bool fromStudent;
  final PracticeResult? attachment;
  String text;
}

/// One conversation, kept in memory only.
class CoachChat extends ChangeNotifier {
  static const maxLength = 500;

  final _coach = createCoach();
  final messages = <CoachMessage>[];
  StreamSubscription<String>? _answer;
  String? error;

  bool get connected => _coach != null;
  bool get answering => _answer != null;

  void send(String text, {PracticeResult? attachment}) {
    final question = text.trim();
    if (question.isEmpty || answering) return;
    messages.add(CoachMessage.student(question, attachment: attachment));
    _ask();
  }

  /// Asks the last question again after a failure.
  void retry() {
    if (answering || messages.isEmpty) return;
    if (!messages.last.fromStudent) messages.removeLast();
    _ask();
  }

  void _ask() {
    error = null;
    final coach = _coach;
    if (coach == null) {
      error = 'The coach is not connected yet, so this was not sent.';
      notifyListeners();
      return;
    }
    final conversation = List.of(messages);
    final reply = CoachMessage.coach();
    messages.add(reply);
    _answer = coach
        .ask(conversation)
        .listen(
          (piece) {
            reply.text += piece;
            notifyListeners();
          },
          onError: (Object e) {
            error = e is CoachException
                ? e.message
                : 'The coach could not answer. Check your connection and try '
                      'again.';
            stop();
          },
          onDone: () {
            if (reply.text.isEmpty) error ??= 'The coach sent an empty answer.';
            stop();
          },
          cancelOnError: true,
        );
    notifyListeners();
  }

  /// Ends the current answer and keeps what has arrived.
  void stop() {
    _answer?.cancel();
    _answer = null;
    if (messages.isNotEmpty &&
        !messages.last.fromStudent &&
        messages.last.text.isEmpty) {
      messages.removeLast();
    }
    notifyListeners();
  }

  void clear() {
    _answer?.cancel();
    _answer = null;
    error = null;
    messages.clear();
    notifyListeners();
  }

  @override
  void dispose() {
    _answer?.cancel();
    super.dispose();
  }
}
