// 목표일 전망 계산 — 화면과 분리한 순수 함수 (테스트: test/forecast_test.dart)
//
// 규칙 (화면 ④ 전망 상세와 docs/기말설계.md에 같은 문장으로 적는다)
//   현재 잔액  = 계좌별 잔액 × 고정 예시 환율(KRW)
//   반영 항목  = 기준일 다음 날 ~ 목표일 사이에 예정된 수입(+)·지출(−)
//   제외 항목  = 목표일 이후 · 기준일 이전 · 고정 환율이 없는 통화
//   예상 잔액  = 현재 잔액 + 반영 항목 합계
// 변동 지출, 환율 변화, 환전 수수료, 미입력 항목은 계산하지 않는다(P05).
import 'models.dart';

enum LineStatus { included, afterGoal, beforeBase, noRate }

/// 예정 항목 한 번의 발생. 매월 반복 항목은 여러 줄로 펼친다.
class ForecastLine {
  const ForecastLine({
    required this.payment,
    required this.date,
    required this.originalDate,
    required this.status,
    required this.krw,
  });

  final PlannedPayment payment;

  /// 실제로 계산에 쓴 날짜 (지연 시나리오에서는 originalDate와 다르다).
  final DateTime date;
  final DateTime originalDate;
  final LineStatus status;

  /// 부호를 붙인 KRW 환산값. 환율이 없으면 null.
  final int? krw;

  bool get included => status == LineStatus.included;
  bool get moved => date != originalDate;

  /// 같은 발생을 화면 사이에서 찾기 위한 키: 항목 id + 원래 날짜
  String get key => occurrenceKey(payment.id, originalDate);

  String get reason => switch (status) {
    LineStatus.included => '목표일 전 예정 · 전망에 반영',
    LineStatus.afterGoal => '목표일 이후 예정 · 전망에서 제외',
    LineStatus.beforeBase => '기준일 이전 · 이미 현재 잔액에 포함된 것으로 봄',
    LineStatus.noRate => '고정 예시 환율이 없는 통화 · 전망에서 제외',
  };
}

String occurrenceKey(int id, DateTime date) => '$id@${isoDate(date)}';

class ForecastPoint {
  const ForecastPoint({required this.date, required this.krw});
  final DateTime date;
  final int krw;
}

class Forecast {
  const Forecast({
    required this.baseDate,
    required this.goalDate,
    required this.currentKrw,
    required this.projectedKrw,
    required this.lines,
    required this.points,
  });

  final DateTime baseDate;
  final DateTime goalDate;
  final int currentKrw;
  final int projectedKrw;
  final List<ForecastLine> lines;
  final List<ForecastPoint> points;

  List<ForecastLine> get included => lines.where((l) => l.included).toList();
  List<ForecastLine> get excluded => lines.where((l) => !l.included).toList();

  int get incomeKrw => included
      .where((l) => l.payment.isIncome)
      .fold(0, (sum, l) => sum + (l.krw ?? 0));
  int get expenseKrw => included
      .where((l) => !l.payment.isIncome)
      .fold(0, (sum, l) => sum + (l.krw ?? 0));
}

DateTime parseIsoDate(String value) {
  final parts = value.split('-').map(int.parse).toList();
  return DateTime.utc(parts[0], parts[1], parts[2]);
}

String isoDate(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

DateTime _addMonths(DateTime date, int months, int day) {
  final firstOfMonth = DateTime.utc(date.year, date.month + months, 1);
  final lastDay = DateTime.utc(
    firstOfMonth.year,
    firstOfMonth.month + 1,
    0,
  ).day;
  return DateTime.utc(
    firstOfMonth.year,
    firstOfMonth.month,
    day > lastDay ? lastDay : day,
  );
}

/// 반복 항목을 발생 날짜 목록으로 펼친다. 반복이 없으면 1개.
List<DateTime> occurrencesOf(PlannedPayment payment) {
  final start = parseIsoDate(payment.date);
  if (payment.repeat != PaymentRepeat.monthly || payment.endDate == null) {
    return [start];
  }
  final end = parseIsoDate(payment.endDate!);
  final dates = <DateTime>[];
  for (var i = 0; i < 120; i++) {
    final next = _addMonths(start, i, start.day);
    if (next.isAfter(end)) break;
    dates.add(next);
  }
  return dates;
}

int? toKrw(String currency, int amount, Map<String, num> krwPerUnit) {
  final rate = krwPerUnit[currency];
  if (rate == null) return null;
  return (amount * rate).round();
}

/// [delays]: occurrenceKey → 늦어지는 일수 (⑤ 급여 지연 비교)
Forecast computeForecast({
  required List<CurrencyBalance> balances,
  required List<PlannedPayment> payments,
  required DemoAssumptions assumptions,
  required String goalDate,
  Map<String, int> delays = const {},
}) {
  final base = parseIsoDate(assumptions.baseDate);
  final goal = parseIsoDate(goalDate);
  final rates = assumptions.krwPerUnit;

  final currentKrw = balances.fold<int>(
    0,
    (sum, b) => sum + (toKrw(b.currency, b.amount, rates) ?? 0),
  );

  final lines = <ForecastLine>[];
  for (final payment in payments) {
    for (final original in occurrencesOf(payment)) {
      final delay = delays[occurrenceKey(payment.id, original)] ?? 0;
      final date = original.add(Duration(days: delay));
      final converted = toKrw(payment.currency, payment.amount, rates);
      final status = converted == null
          ? LineStatus.noRate
          : !date.isAfter(base)
          ? LineStatus.beforeBase
          : date.isAfter(goal)
          ? LineStatus.afterGoal
          : LineStatus.included;
      lines.add(
        ForecastLine(
          payment: payment,
          date: date,
          originalDate: original,
          status: status,
          krw: converted == null
              ? null
              : payment.isIncome
              ? converted
              : -converted,
        ),
      );
    }
  }
  lines.sort((a, b) {
    final byDate = a.date.compareTo(b.date);
    return byDate != 0 ? byDate : a.payment.id.compareTo(b.payment.id);
  });

  int balanceAt(DateTime day) =>
      currentKrw +
      lines
          .where((l) => l.included && !l.date.isAfter(day))
          .fold(0, (sum, l) => sum + l.krw!);

  // 막대: 기준일, 다음 달부터 목표일 전까지의 매월 말일, 목표일
  final pointDates = <DateTime>[base];
  var monthEnd = DateTime.utc(base.year, base.month + 2, 0);
  while (monthEnd.isBefore(goal)) {
    pointDates.add(monthEnd);
    monthEnd = DateTime.utc(monthEnd.year, monthEnd.month + 2, 0);
  }
  if (goal.isAfter(base)) pointDates.add(goal);

  return Forecast(
    baseDate: base,
    goalDate: goal,
    currentKrw: currentKrw,
    projectedKrw: balanceAt(goal),
    lines: lines,
    points: [
      for (final d in pointDates) ForecastPoint(date: d, krw: balanceAt(d)),
    ],
  );
}
