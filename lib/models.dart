// JSON models: field names mirror mock_server/db.json.
// Supports both integer and string IDs from json-server.

Object? _normalizeId(Object? json) {
  if (json is Map && json['id'] is String) {
    return {...json, 'id': int.tryParse(json['id'] as String)};
  }
  return json;
}

class OutlookSnapshot {
  const OutlookSnapshot({
    required this.id,
    required this.goalDate,
    required this.actualKrw,
    required this.projectedKrw,
    required this.balances,
    required this.actualTimeline,
    required this.forecastTimeline,
    required this.upcomingPayments,
    required this.goal,
  });

  final int id;
  final String goalDate;
  final int actualKrw;
  final int projectedKrw;
  final List<CurrencyBalance> balances;
  final List<BalancePoint> actualTimeline;
  final List<BalancePoint> forecastTimeline;
  final List<PlannedPayment> upcomingPayments;
  final SavingsGoal goal;

  static OutlookSnapshot? fromJson(Object? json) =>
      switch (_normalizeId(json)) {
        {
          'id': int id,
          'goalDate': String goalDate,
          'actualKrw': int actualKrw,
          'projectedKrw': int projectedKrw,
          'balances': List<Object?> balances,
          'actualTimeline': List<Object?> actualTimeline,
          'forecastTimeline': List<Object?> forecastTimeline,
          'upcomingPayments': List<Object?> payments,
          'goal': Object? goal,
        } =>
          OutlookSnapshot(
            id: id,
            goalDate: goalDate,
            actualKrw: actualKrw,
            projectedKrw: projectedKrw,
            balances: balances.map(CurrencyBalance.fromJson).nonNulls.toList(),
            actualTimeline: actualTimeline
                .map(BalancePoint.fromJson)
                .nonNulls
                .toList(),
            forecastTimeline: forecastTimeline
                .map(BalancePoint.fromJson)
                .nonNulls
                .toList(),
            upcomingPayments: payments
                .map(PlannedPayment.fromJson)
                .nonNulls
                .toList(),
            goal: SavingsGoal.fromJson(goal) ?? SavingsGoal.empty,
          ),
        _ => null,
      };
}

class CurrencyBalance {
  const CurrencyBalance({required this.currency, required this.amount});

  final String currency;
  final int amount;

  static CurrencyBalance? fromJson(Object? json) => switch (json) {
    {'currency': String currency, 'amount': int amount} => CurrencyBalance(
      currency: currency,
      amount: amount,
    ),
    _ => null,
  };
}

class BalancePoint {
  const BalancePoint({
    required this.label,
    required this.amount,
    required this.barHeight,
  });

  final String label;
  final int amount;
  final int barHeight;

  static BalancePoint? fromJson(Object? json) => switch (json) {
    {'label': String label, 'amount': int amount, 'barHeight': int barHeight} =>
      BalancePoint(label: label, amount: amount, barHeight: barHeight),
    _ => null,
  };
}

class PlannedPayment {
  const PlannedPayment({
    required this.id,
    required this.date,
    required this.name,
    required this.category,
    required this.amount,
    required this.currency,
    required this.type,
    required this.source,
    this.visibleIn = const <String>[],
    this.repeat = PaymentRepeat.none,
    this.endDate,
  });

  final int id;
  final String date;
  final String name;
  final String category;
  final int amount;
  final String currency;
  final String type;
  final String source;

  /// 중간고사 고정 데이터의 기간 표시. 기말에서는 날짜로 계산하므로 참고용으로만 남긴다.
  final List<String> visibleIn;

  /// 기말: 직접 등록한 항목은 '매월 반복'과 종료일을 가질 수 있다.
  final PaymentRepeat repeat;
  final String? endDate;

  bool get isIncome => type == 'income';

  static PlannedPayment? fromJson(Object? json) => switch (_normalizeId(json)) {
    {
      'id': int id,
      'date': String date,
      'name': String name,
      'category': String category,
      'amount': int amount,
      'currency': String currency,
      'type': String type,
      'source': String source,
    } =>
      PlannedPayment(
        id: id,
        date: date,
        name: name,
        category: category,
        amount: amount,
        currency: currency,
        type: type,
        source: source,
        visibleIn: switch ((json as Map)['visibleIn']) {
          List<Object?> visibleIn => visibleIn.whereType<String>().toList(),
          _ => const <String>[],
        },
        repeat: json['repeat'] == 'monthly'
            ? PaymentRepeat.monthly
            : PaymentRepeat.none,
        endDate: json['endDate'] is String ? json['endDate'] as String : null,
      ),
    _ => null,
  };
}

enum PaymentRepeat { none, monthly }

/// ② 예정 항목 등록 Form이 만든 저장 전 값. 서버가 id를 붙여 돌려준다.
class PaymentDraft {
  const PaymentDraft({
    required this.type,
    required this.name,
    required this.category,
    required this.amount,
    required this.currency,
    required this.date,
    this.repeat = PaymentRepeat.none,
    this.endDate,
    this.source = '직접 등록',
  });

  final String type;
  final String name;
  final String category;
  final int amount;
  final String currency;
  final String date;
  final PaymentRepeat repeat;
  final String? endDate;

  /// 새로 등록하면 '직접 등록', 수정할 때는 원래 항목의 출처를 그대로 둔다.
  final String source;

  Map<String, Object?> toJson() => {
    'date': date,
    'name': name,
    'category': category,
    'amount': amount,
    'currency': currency,
    'type': type,
    'source': source,
    'repeat': repeat.name,
    // 반복을 끄면 endDate를 null로 보내, PATCH(병합) 뒤에도 예전 종료일이 남지 않게 한다.
    'endDate': repeat == PaymentRepeat.monthly ? endDate : null,
  };
}

/// GET /demoAssumptions — 기준일, 목표일, 전망에 쓰는 고정 예시 환율.
class DemoAssumptions {
  const DemoAssumptions({
    required this.baseDate,
    required this.goalDate,
    required this.krwPerUnit,
    required this.rateLabel,
  });

  /// 서버 값이 없을 때 쓰는 중간고사와 같은 기본값.
  static const fallback = DemoAssumptions(
    baseDate: '2026-10-28',
    goalDate: '2027-02-28',
    krwPerUnit: {'KRW': 1, 'VND': 0.05},
    rateLabel: '예시 환율 1 KRW = 20 VND',
  );

  final String baseDate;
  final String goalDate;

  /// 1 단위 통화 = 몇 KRW인지. 실제 환율이 아닌 작성 시점의 고정 예시다.
  final Map<String, num> krwPerUnit;
  final String rateLabel;

  static DemoAssumptions? fromJson(Object? json) => switch (json) {
    {
      'baseDate': String baseDate,
      'scenarioGoalDate': String goalDate,
      'krwPerUnit': Map<String, Object?> rates,
    } =>
      DemoAssumptions(
        baseDate: baseDate,
        goalDate: goalDate,
        krwPerUnit: {
          for (final entry in rates.entries)
            if (entry.value is num) entry.key: entry.value as num,
        },
        rateLabel: switch (json['fixedExampleRate']) {
          String label => '예시 환율 $label',
          _ => '고정 예시 환율',
        },
      ),
    _ => null,
  };
}

/// 외부 공개 환율 API(open.er-api.com)에서 받은 참고 환율.
class ReferenceRates {
  const ReferenceRates({
    required this.base,
    required this.rates,
    required this.updatedAt,
    required this.provider,
  });

  final String base;

  /// 1 base = rates[code] code.
  final Map<String, num> rates;
  final String updatedAt;
  final String provider;

  static ReferenceRates? fromJson(Object? json) => switch (json) {
    {
      'result': 'success',
      'base_code': String base,
      'time_last_update_utc': String updatedAt,
      'rates': Map<String, Object?> rates,
    } =>
      ReferenceRates(
        base: base,
        rates: {
          for (final entry in rates.entries)
            if (entry.value is num) entry.key: entry.value as num,
        },
        updatedAt: updatedAt,
        provider: switch (json['provider']) {
          String p => p,
          _ => 'https://www.exchangerate-api.com',
        },
      ),
    _ => null,
  };

  /// amount(currency)를 base 통화로 바꾼다. 환율이 없으면 null.
  double? toBase(String currency, num amount) {
    if (currency == base) return amount.toDouble();
    final rate = rates[currency];
    if (rate == null || rate == 0) return null;
    return amount / rate;
  }
}

class SavingsGoal {
  const SavingsGoal({
    required this.name,
    required this.savedAmount,
    required this.targetAmount,
    required this.currency,
    required this.dueDate,
    required this.progress,
  });

  static const empty = SavingsGoal(
    name: '',
    savedAmount: 0,
    targetAmount: 0,
    currency: 'KRW',
    dueDate: '',
    progress: 0,
  );

  final String name;
  final int savedAmount;
  final int targetAmount;
  final String currency;
  final String dueDate;
  final double progress;

  static SavingsGoal? fromJson(Object? json) => switch (json) {
    {
      'name': String name,
      'savedAmount': int savedAmount,
      'targetAmount': int targetAmount,
      'currency': String currency,
      'dueDate': String dueDate,
      'progress': num progress,
    } =>
      SavingsGoal(
        name: name,
        savedAmount: savedAmount,
        targetAmount: targetAmount,
        currency: currency,
        dueDate: dueDate,
        progress: progress.toDouble(),
      ),
    _ => null,
  };
}
