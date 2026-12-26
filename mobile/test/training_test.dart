import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:apex/training.dart';

void main() {
  test('default and customised programmes retain seven day slots', () {
    final defaults = weeklyProgramme(null);
    expect(defaults.length, 7);
    expect(defaults.first.title, 'Push A');
    expect(defaults.last.rest, true);
    final customised = weeklyProgramme([
      Routine(7, 'Calisthenics', [
        const ExerciseSpec('Pull-up', 'Reps only'),
      ]).toJson(),
    ]);
    expect(customised.first.title, 'Push A');
    expect(customised.last.rest, false);
    expect(customised.last.exercises.single.name, 'Pull-up');
    final roundTrip = weeklyProgramme(
      jsonDecode(jsonEncode(customised.map((r) => r.toJson()).toList())),
    );
    expect(roundTrip.last.exercises.single.unit, 'Reps only');
  });

  test('active session snapshots and legacy active sessions', () {
    final routine = defaultProgramme().first;
    final start = DateTime.utc(2026, 12, 26, 8);
    final session = newWorkout(routine, start);
    routine.exercises.clear();
    expect(sessionExercises(session).length, 6);
    expect(sessionExercises({'title': 'Pull A'}).first.name, 'Assisted pull-up');
    expect(elapsedSeconds(session, start.add(const Duration(minutes: 3))), 180);
    expect(elapsedSeconds({'title': 'Legacy'}, start), isNull);
    session['restUntil'] = start.add(const Duration(seconds: 90)).toIso8601String();
    expect(restRemaining(session, start.add(const Duration(seconds: 20))), 70);
    expect(restRemaining(session, start.add(const Duration(seconds: 120))), 0);
  });

  test('best sets compare like-for-like and use less assistance as better', () {
    const normal = ExerciseSpec('Bench press', 'kg');
    const perHand = ExerciseSpec('Bench press', 'kg per hand');
    const assisted = ExerciseSpec('Assisted pull-up', 'Assistance (kg)');
    const bodyweight = ExerciseSpec('Pull-up', 'Reps only');
    const timed = ExerciseSpec('Plank', 'Seconds');
    final history = [
      {
        'sets': [
          makeSet(normal, 45, 8),
          makeSet(perHand, 60, 3),
          makeSet(assisted, 20, 8),
          makeSet(bodyweight, null, 2),
          makeSet(timed, null, 30),
        ],
      },
      {
        'sets': [
          makeSet(normal, 45, 10),
          makeSet(assisted, 15, 5),
          makeSet(bodyweight, null, 4),
          makeSet(timed, null, 45),
        ],
      },
    ];
    expect(bestSet(history, normal)?['count'], '10');
    expect(bestSet(history, perHand)?['kg'], '60');
    expect(bestSet(history, assisted)?['kg'], '15');
    expect(bestSet(history, bodyweight)?['count'], '4');
    expect(bestSet(history, timed)?['count'], '45');
    expect(previousFor(history, normal).single['count'], '10');
  });

  test('volume excludes assistance, time and bodyweight and reads old sets', () {
    final sets = [
      {'name': 'Flat bench press', 'kg': '10', 'count': '12'},
      makeSet(const ExerciseSpec('Dumbbell bench press', 'kg per hand'), 20, 8),
      makeSet(const ExerciseSpec('Assisted pull-up', 'Assistance (kg)'), 30, 12),
      makeSet(const ExerciseSpec('Plank', 'Seconds'), null, 45),
      makeSet(const ExerciseSpec('Pull-up', 'Reps only'), null, 6),
    ];
    expect(loggedVolume(sets), 280);
    expect(setsFor(sets, const ExerciseSpec('Flat bench press', 'kg')).length, 1);
    expect(readExercises(['Pull-up', 'Pull-up']).length, 1);
    expect(clockLabel(92), '01:32');
  });
}
