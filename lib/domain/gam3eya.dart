/// Gam3eya (rotating savings circle) domain model and pure math.
///
/// All money stays integer minor units. Dates use local calendar days so DST
/// and timezone shifts never move a payout or instalment date by a day.
library;

import 'jar.dart';
import 'time.dart';

const int minGam3eyaMembers = 2;
const int maxGam3eyaMembers = 100;
const List<String> gam3eyaCadences = ['weekly', 'biweekly', 'monthly'];

/// Configuration for a Gam3eya rotating savings jar.
class Gam3eyaConfig {
  const Gam3eyaConfig({
    required this.memberCount,
    required this.yourTurn,
    required this.instalmentAmount,
    required this.cadence,
    required this.startDate,
  });

  final int memberCount;

  /// 1-indexed payout turn (1..[memberCount]).
  final int yourTurn;

  /// Fixed instalment per round, in positive integer minor units.
  final int instalmentAmount;

  /// Cadence in [gam3eyaCadences] (`weekly`, `biweekly`, or `monthly`).
  final String cadence;

  /// First instalment date in local `YYYY-MM-DD` format.
  final String startDate;

  int get totalPoolMinor => memberCount * instalmentAmount;

  Gam3eyaConfig copyWith({
    int? memberCount,
    int? yourTurn,
    int? instalmentAmount,
    String? cadence,
    String? startDate,
  }) => Gam3eyaConfig(
    memberCount: memberCount ?? this.memberCount,
    yourTurn: yourTurn ?? this.yourTurn,
    instalmentAmount: instalmentAmount ?? this.instalmentAmount,
    cadence: cadence ?? this.cadence,
    startDate: startDate ?? this.startDate,
  );

  @override
  bool operator ==(Object other) =>
      other is Gam3eyaConfig &&
      other.memberCount == memberCount &&
      other.yourTurn == yourTurn &&
      other.instalmentAmount == instalmentAmount &&
      other.cadence == cadence &&
      other.startDate == startDate;

  @override
  int get hashCode =>
      Object.hash(memberCount, yourTurn, instalmentAmount, cadence, startDate);

  Map<String, dynamic> toJson() => {
    'memberCount': memberCount,
    'yourTurn': yourTurn,
    'instalmentAmount': instalmentAmount,
    'cadence': cadence,
    'startDate': startDate,
  };

  static Gam3eyaConfig fromJson(Map<String, dynamic> json) => Gam3eyaConfig(
    memberCount: (json['memberCount'] as num?)?.toInt() ?? 0,
    yourTurn: (json['yourTurn'] as num?)?.toInt() ?? 0,
    instalmentAmount: (json['instalmentAmount'] as num?)?.toInt() ?? 0,
    cadence: json['cadence'] as String? ?? 'monthly',
    startDate: json['startDate'] as String? ?? '',
  );
}

DateTime? _parseCalendarDate(String value) {
  final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(value.trim());
  if (match == null) return null;
  final year = int.parse(match.group(1)!);
  final month = int.parse(match.group(2)!);
  final day = int.parse(match.group(3)!);
  final date = DateTime(year, month, day);
  if (date.year != year || date.month != month || date.day != day) return null;
  return date;
}

/// Format a local calendar date as `YYYY-MM-DD`.
String formatCalendarDate(DateTime date) {
  final y = date.year.toString().padLeft(4, '0');
  final m = date.month.toString().padLeft(2, '0');
  final d = date.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

bool _isWholeInt(Object? value) =>
    value is int || (value is double && value == value.roundToDouble());

int? _toWholeInt(Object? value) =>
    _isWholeInt(value) ? (value as num).toInt() : null;

/// Validates a [Gam3eyaConfig] or raw JSON map before persistence or import.
bool isValidGam3eyaConfig(Object? value) {
  final Map<String, dynamic> raw;
  if (value is Gam3eyaConfig) {
    raw = value.toJson();
  } else if (value is Map) {
    raw = value.cast<String, dynamic>();
  } else {
    return false;
  }
  final memberCount = _toWholeInt(raw['memberCount']);
  final yourTurn = _toWholeInt(raw['yourTurn']);
  final instalmentAmount = _toWholeInt(raw['instalmentAmount']);
  final cadence = raw['cadence'];
  final startDate = raw['startDate'];
  if (memberCount == null ||
      memberCount < minGam3eyaMembers ||
      memberCount > maxGam3eyaMembers) {
    return false;
  }
  if (yourTurn == null || yourTurn < 1 || yourTurn > memberCount) return false;
  if (instalmentAmount == null ||
      !isSafeInteger(instalmentAmount) ||
      instalmentAmount <= 0) {
    return false;
  }
  final pool = BigInt.from(instalmentAmount) * BigInt.from(memberCount);
  if (pool > BigInt.from(maxSafeInteger)) return false;
  if (cadence is! String || !gam3eyaCadences.contains(cadence)) return false;
  if (startDate is! String || _parseCalendarDate(startDate) == null) {
    return false;
  }
  return true;
}

/// Due date for a 1-indexed [round] of a Gam3eya circle.
///
/// Monthly dates anchor to the original start day-of-month so Jan 31 steps
/// through Feb 28 -> Mar 31 -> Apr 30 without permanently drifting to the 28th.
DateTime? gam3eyaDateForRound(Gam3eyaConfig config, int round) {
  final start = _parseCalendarDate(config.startDate);
  if (start == null || round < 1) return null;
  final offset = round - 1;
  switch (config.cadence) {
    case 'weekly':
      return addCalendarDays(start, offset * 7);
    case 'biweekly':
      return addCalendarDays(start, offset * 14);
    case 'monthly':
      final targetMonth = DateTime(start.year, start.month + offset, 1);
      final lastDay = DateTime(targetMonth.year, targetMonth.month + 1, 0).day;
      return DateTime(
        targetMonth.year,
        targetMonth.month,
        start.day.clamp(1, lastDay),
      );
    default:
      return null;
  }
}

/// Derived schedule and payment status for a Gam3eya jar.
class Gam3eyaStatus {
  const Gam3eyaStatus({
    required this.config,
    required this.totalPoolMinor,
    required this.dueRounds,
    required this.currentRound,
    required this.paidRounds,
    required this.expectedPaidMinor,
    required this.paidMinor,
    required this.missedRounds,
    required this.catchUpMinor,
    required this.payoutDate,
    required this.daysUntilPayout,
    required this.nextDueDate,
    required this.isComplete,
  });

  final Gam3eyaConfig config;
  final int totalPoolMinor;

  /// Number of instalments due on or before today (0..memberCount).
  final int dueRounds;

  /// Current active round number (1..memberCount).
  final int currentRound;

  /// Whole instalments covered by [paidMinor] (0..memberCount).
  final int paidRounds;

  final int expectedPaidMinor;
  final int paidMinor;

  /// Instalments due by today that have not yet been paid.
  final int missedRounds;

  /// Positive minor units needed to catch up to [expectedPaidMinor].
  final int catchUpMinor;

  final DateTime payoutDate;
  final int daysUntilPayout;

  /// Due date of the next unpaid instalment, or null when fully paid.
  final DateTime? nextDueDate;

  final bool isComplete;

  bool get isYourTurnToday => daysUntilPayout == 0;
  bool get isYourTurnPassed => daysUntilPayout < 0;
}

/// Computes derived turn, payout, and missed-instalment status for a Gam3eya jar.
/// Returns null if [jar] is not a valid Gam3eya jar.
Gam3eyaStatus? gam3eyaStatus(Jar jar, [DateTime? now]) {
  final config = jar.gam3eya;
  if (jar.kind != kindGam3eya || config == null) return null;
  if (!isValidGam3eyaConfig(config)) return null;

  final nowDate = now ?? DateTime.now();
  final todayNumber = calendarDayNumber(nowDate);
  final totalPool = config.instalmentAmount * config.memberCount;
  final paidMinor = jar.balance < 0 ? 0 : jar.balance;
  final isComplete = paidMinor >= totalPool;

  var dueRounds = 0;
  for (var round = 1; round <= config.memberCount; round++) {
    final dueDate = gam3eyaDateForRound(config, round);
    if (dueDate == null) break;
    if (calendarDayNumber(dueDate) <= todayNumber) {
      dueRounds = round;
    } else {
      break;
    }
  }

  final currentRound = dueRounds == 0 ? 1 : dueRounds;
  final paidRounds = (paidMinor ~/ config.instalmentAmount).clamp(
    0,
    config.memberCount,
  );
  final expectedPaid = dueRounds * config.instalmentAmount;
  final shortfall = expectedPaid - paidMinor;
  final catchUpMinor = shortfall > 0 ? shortfall : 0;
  final missedRounds = catchUpMinor > 0
      ? ((catchUpMinor + config.instalmentAmount - 1) ~/
            config.instalmentAmount)
      : 0;

  final payoutDate = gam3eyaDateForRound(config, config.yourTurn)!;
  final daysUntilPayout = calendarDayNumber(payoutDate) - todayNumber;

  final nextUnpaidRound = paidRounds + 1;
  final nextDueDate = !isComplete && nextUnpaidRound <= config.memberCount
      ? gam3eyaDateForRound(config, nextUnpaidRound)
      : null;

  return Gam3eyaStatus(
    config: config,
    totalPoolMinor: totalPool,
    dueRounds: dueRounds,
    currentRound: currentRound,
    paidRounds: paidRounds,
    expectedPaidMinor: expectedPaid,
    paidMinor: paidMinor,
    missedRounds: missedRounds,
    catchUpMinor: catchUpMinor,
    payoutDate: payoutDate,
    daysUntilPayout: daysUntilPayout,
    nextDueDate: nextDueDate,
    isComplete: isComplete,
  );
}
