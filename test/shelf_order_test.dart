import 'package:flutter_test/flutter_test.dart';
import 'package:jarly/domain/domain.dart';

import 'helpers.dart';

void main() {
  final now = DateTime(2026, 6, 15, 12);

  group('shelfTag', () {
    test('returns null for archived and funded jars', () {
      expect(
        shelfTag(jar(archived: true, deadline: '2026-06-10'), now),
        isNull,
      );
      expect(
        shelfTag(jar(balance: 10000, deadline: '2026-06-10'), now),
        isNull,
      );
      expect(shelfTag(jar(balance: 12000), now), isNull);
    });

    test('never tags or finishes-funds habit jars as goals', () {
      final habit = jar(
        kind: kindHabit,
        habitCadence: 'daily',
        balance: 10000,
        deadline: '2026-06-10',
      );
      expect(shelfTag(habit, now), isNull);
      expect(isGoalFunded(habit), isFalse);
      expect(shelfOrder([habit], now), [habit]);
    });

    test('tags past-deadline unfunded jars as overdue', () {
      final tag = shelfTag(jar(deadline: '2026-06-14'), now);
      expect(tag, isNotNull);
      expect(tag!.kind, shelfOverdue);
      expect(tag.at, DateTime(2026, 6, 14));
    });

    test('tags recurring deposits due within 2 days and ignores 3+ days', () {
      final dueInTwo = jar(
        recurring: const RecurringRule(
          amount: 500,
          cadence: 'weekly',
          paused: false,
          nextDate: '2026-06-17T09:00:00.000',
        ),
      );
      final dueInThree = jar(
        recurring: const RecurringRule(
          amount: 500,
          cadence: 'weekly',
          paused: false,
          nextDate: '2026-06-18T09:00:00.000',
        ),
      );
      final paused = jar(
        recurring: const RecurringRule(
          amount: 500,
          cadence: 'weekly',
          paused: true,
          nextDate: '2026-06-15T09:00:00.000',
        ),
      );
      final pastDue = jar(
        recurring: const RecurringRule(
          amount: 500,
          cadence: 'weekly',
          paused: false,
          nextDate: '2026-06-12T09:00:00.000',
        ),
      );

      expect(shelfTag(dueInTwo, now)?.kind, shelfDue);
      expect(shelfTag(dueInThree, now), isNull);
      expect(shelfTag(paused, now), isNull);
      final pastTag = shelfTag(pastDue, now);
      expect(pastTag?.kind, shelfDue);
      expect(calendarDayNumber(pastTag!.at!), calendarDayNumber(now));
    });

    test('tags deadlines within 7 days as due', () {
      expect(shelfTag(jar(deadline: '2026-06-22'), now)?.kind, shelfDue);
      expect(shelfTag(jar(deadline: '2026-06-23'), now), isNull);
    });

    test('tags behind-pace jars when no due or overdue date applies', () {
      final behind = jar(
        balance: 0,
        target: 100000,
        deadline: '2026-07-15',
        entries: [dep(400, DateTime(2026, 6, 10, 12).toIso8601String())],
      );
      expect(paceProjection(behind, now).status, paceBehind);
      expect(shelfTag(behind, now)?.kind, shelfBehind);
    });
  });

  group('shelfOrder', () {
    test('excludes archived jars and orders tiers with stable ties', () {
      final archived = jar(id: 'archived', archived: true, balance: 500);
      final funded = jar(id: 'funded', balance: 10000);
      final overdue = jar(id: 'overdue', deadline: '2026-06-12');
      final dueToday = jar(id: 'dueToday', deadline: '2026-06-15');
      final dueSoon = jar(id: 'dueSoon', deadline: '2026-06-20');
      final behind = jar(
        id: 'behind',
        balance: 0,
        target: 100000,
        deadline: '2026-07-15',
        entries: [dep(400, DateTime(2026, 6, 10, 12).toIso8601String())],
      );
      final plainHigh = jar(id: 'plainHigh', balance: 7000);
      final plainLowA = jar(id: 'plainLowA', balance: 2000);
      final plainLowB = jar(id: 'plainLowB', balance: 2000);

      final ordered = shelfOrder([
        funded,
        plainLowA,
        archived,
        plainHigh,
        dueSoon,
        behind,
        dueToday,
        plainLowB,
        overdue,
      ], now);

      expect(ordered.map((j) => j.id).toList(), [
        'overdue',
        'dueToday',
        'dueSoon',
        'behind',
        'plainHigh',
        'plainLowA',
        'plainLowB',
        'funded',
      ]);
    });
  });
}
