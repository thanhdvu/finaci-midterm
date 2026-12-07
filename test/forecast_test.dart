// 전망 계산 단위 테스트 — 실제 목업 데이터(mock_server/db.seed.json)로 검산한다.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mid_project_template/forecast.dart';
import 'package:mid_project_template/models.dart';

void main() {
  late List<CurrencyBalance> balances;
  late List<PlannedPayment> payments;
  late DemoAssumptions assumptions;

  setUpAll(() {
    final db =
        jsonDecode(File('mock_server/db.seed.json').readAsStringSync())
            as Map<String, Object?>;
    final outlook = OutlookSnapshot.fromJson((db['outlook'] as List).first)!;
    balances = outlook.balances;
    payments = (db['plannedPayments'] as List)
        .map(PlannedPayment.fromJson)
        .nonNulls
        .toList();
    assumptions = DemoAssumptions.fromJson(db['demoAssumptions'])!;
  });

  test('기본 데이터: 현재 ₩1,615,000 → 2/28 예상 ₩3,135,000 (중간 고정 예시와 일치)', () {
    final f = computeForecast(
      balances: balances,
      payments: payments,
      assumptions: assumptions,
      goalDate: assumptions.goalDate,
    );
    expect(f.currentKrw, 1615000);
    expect(f.projectedKrw, 3135000);
    expect(f.included, hasLength(20));
    expect(f.excluded, isEmpty);
    expect(f.points.map((p) => p.krw), [
      1615000,
      1995000,
      2375000,
      2755000,
      3135000,
    ]);
  });

  test('2/25 아르바이트 급여가 7일 늦으면 목표일 뒤로 밀려 ₩2,755,000', () {
    final payday = payments.firstWhere(
      (p) => p.date == '2027-02-25' && p.isIncome,
    );
    final f = computeForecast(
      balances: balances,
      payments: payments,
      assumptions: assumptions,
      goalDate: assumptions.goalDate,
      delays: {occurrenceKey(payday.id, parseIsoDate(payday.date)): 7},
    );
    expect(f.projectedKrw, 2755000);
    final moved = f.lines.firstWhere((l) => l.payment.id == payday.id);
    expect(moved.status, LineStatus.afterGoal);
    expect(isoDate(moved.date), '2027-03-04');
  });

  test('목표일을 바꾸면 그 뒤 항목은 제외로 분류된다', () {
    final f = computeForecast(
      balances: balances,
      payments: payments,
      assumptions: assumptions,
      goalDate: '2026-11-30',
    );
    expect(f.included, hasLength(5));
    expect(f.excluded.every((l) => l.status == LineStatus.afterGoal), isTrue);
    expect(f.projectedKrw, 1995000);
  });

  test('매월 반복 항목은 종료일까지 펼치고, 고정 환율 없는 통화는 제외한다', () {
    const monthly = PlannedPayment(
      id: 99,
      date: '2026-11-15',
      name: '장학금',
      category: '장학금',
      amount: 100,
      currency: 'USD',
      type: 'income',
      source: '직접 등록',
      repeat: PaymentRepeat.monthly,
      endDate: '2027-01-31',
    );
    const unknown = PlannedPayment(
      id: 100,
      date: '2026-11-20',
      name: '태국 송금',
      category: '기타 수입',
      amount: 1000,
      currency: 'THB',
      type: 'income',
      source: '직접 등록',
    );
    expect(occurrencesOf(monthly).map(isoDate), [
      '2026-11-15',
      '2026-12-15',
      '2027-01-15',
    ]);
    final f = computeForecast(
      balances: balances,
      payments: const [monthly, unknown],
      assumptions: assumptions,
      goalDate: assumptions.goalDate,
    );
    expect(f.included, hasLength(3));
    expect(f.projectedKrw, 1615000 + 3 * 100 * 1300);
    expect(f.excluded.single.status, LineStatus.noRate);
  });
}
