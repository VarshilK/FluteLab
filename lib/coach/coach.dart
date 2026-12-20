import 'dart:async';

import 'package:flutter/foundation.dart';

abstract class Coach {
  /// Streams the answer in pieces as it is written. The last message in
  /// [conversation] is the question.
  Stream<String> ask(List<CoachMessage> conversation);
}

class CoachException implements Exception {
  const CoachException(this.message, {this.canRetry = true, this.rest});
  final String message;
  final bool canRetry;

  /// Set when the daily limit was reached before the question was answered.
  final CoachRest? rest;
}

class CoachRest {
  const CoachRest(this.until, this.message);
  final DateTime until;
  final String message;

  bool get active => DateTime.now().isBefore(until);
}

/// No questions can be sent until this has passed.
final coachRest = ValueNotifier<CoachRest?>(null);

const usedUp = 'You have used today\'s questions. The coach is back tomorrow.';

Coach? Function() createCoach = () => null;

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

class CoachChat extends ChangeNotifier {
  static const maxLength = 500;

  final _coach = createCoach();
  final messages = <CoachMessage>[];
  StreamSubscription<String>? _answer;
  String? error;
  bool canRetry = false;

  bool get connected => _coach != null;
  bool get answering => _answer != null;
  bool get resting => coachRest.value?.active ?? false;

  void send(String text, {PracticeResult? attachment}) {
    final question = text.trim();
    if (question.isEmpty || answering || resting) return;
    messages.add(CoachMessage.student(question, attachment: attachment));
    _ask();
  }

  void retry() {
    if (answering || resting || messages.isEmpty) return;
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
            if (e is CoachException && e.rest != null) {
              coachRest.value = e.rest;
              stop();
              if (messages.lastOrNull == conversation.last) {
                messages.removeLast();
              }
              notifyListeners();
              return;
            }
            canRetry = e is! CoachException || e.canRetry;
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
