import 'package:flutelab/coach/coach.dart';
import 'package:flutelab/coach/http_coach.dart';
import 'package:flutter_test/flutter_test.dart';

final later = DateTime.now().add(const Duration(hours: 2)).toIso8601String();

HttpCoach serverSays(List<String> lines, {List<String>? sent}) => HttpCoach(
  Uri.parse('http://test/coach/chat'),
  'a' * 32,
  post: (_, body, _) {
    sent?.add(body);
    return Stream.fromIterable(lines);
  },
);

final question = [
  CoachMessage.student(
    'Why?',
    attachment: const PracticeResult('G major', 'F#5: sharp'),
  ),
];

void main() {
  setUp(() => coachRest.value = null);

  test('sends the conversation and streams the answer', () async {
    final sent = <String>[];
    final coach = serverSays([
      '{"text":"Use "}',
      '',
      '{"text":"your thumb."}',
      '{"done":true}',
    ], sent: sent);
    expect(await coach.ask(question).toList(), ['Use ', 'your thumb.']);
    expect(sent.single, contains('"role":"student"'));
    expect(sent.single, contains('"details":"F#5: sharp"'));
    expect(sent.single, contains('"device":"${'a' * 32}"'));
  });

  test('shows the server\'s own message for limits', () async {
    final coach = serverSays([
      '{"error":"The coach is resting.","retry":false,"until":"$later"}',
    ]);
    await expectLater(
      coach.ask(question).toList(),
      throwsA(
        isA<CoachException>()
            .having((e) => e.message, 'message', 'The coach is resting.')
            .having((e) => e.canRetry, 'canRetry', isFalse)
            .having((e) => e.rest?.active, 'rest', isTrue),
      ),
    );
  });

  test('the last allowed answer blocks the next question', () async {
    await serverSays([
      '{"text":"Hi"}',
      '{"done":true,"left":1,"until":"$later"}',
    ]).ask(question).toList();
    expect(coachRest.value, isNull);
    await serverSays([
      '{"text":"Hi"}',
      '{"done":true,"left":0,"until":"$later"}',
    ]).ask(question).toList();
    expect(coachRest.value?.active, isTrue);
    expect(coachRest.value?.message, usedUp);
  });

  test('an answer without an end was cut off', () async {
    final coach = serverSays(['{"text":"Use "}']);
    final pieces = <String>[];
    await expectLater(
      coach.ask(question).forEach(pieces.add),
      throwsA(isA<CoachException>()),
    );
    expect(pieces, ['Use ']);
  });
}
