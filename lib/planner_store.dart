// 앱 상태 — Provider + ChangeNotifier (기말 필수 기술)
//
// 한 번 저장한 예정 항목을 ①·③·④·⑤가 같은 목록으로 본다(P06·P07: 재입력 없음).
// 공유하는 상태: 예정 항목, 현재 잔액(outlook), 기준일·고정 환율, 선택한 목표일,
//               표시 통화와 USD 환율, 마지막으로 등록한 항목.
// 화면 안에서만 쓰는 선택(탭, 필터, 입력 중 값)은 각 StatefulWidget의 setState로 둔다.
import 'dart:async';

import 'package:flutter/foundation.dart';

import 'api.dart';
import 'forecast.dart';
import 'models.dart';
import 'widgets.dart';

class PlannerData {
  const PlannerData({
    required this.outlook,
    required this.payments,
    required this.assumptions,
  });

  final OutlookSnapshot? outlook;
  final List<PlannedPayment> payments;
  final DemoAssumptions assumptions;
}

/// 저장 직전과 직후의 목표일 예상 잔액. ① 카드와 저장 안내에서 보여 준다.
class BalanceChange {
  const BalanceChange({
    required this.name,
    required this.before,
    required this.after,
  });

  final String name;
  final int before;
  final int after;
}

class PlannerStore extends ChangeNotifier {
  PlannerStore({PlannerApi api = const HttpPlannerApi()}) : _api = api;

  final PlannerApi _api;

  // ── 서버 자료 (FutureBuilder가 이 Future를 기다린다) ─────────────────────
  Future<PlannerData>? _loadFuture;
  PlannerData? _data;

  /// 처음 호출할 때만 요청한다. 다시 시도는 [reload].
  Future<PlannerData> get loadFuture => _loadFuture ??= _load();

  Future<PlannerData> _load() async {
    final results = await Future.wait<Object>([
      _api.fetchOutlook(),
      _api.fetchPlannedPayments(),
      _api.fetchAssumptions(),
    ]);
    final outlooks = results[0] as List<OutlookSnapshot>;
    final data = PlannerData(
      outlook: outlooks.isEmpty ? null : outlooks.first,
      payments: results[1] as List<PlannedPayment>,
      assumptions: results[2] as DemoAssumptions,
    );
    _data = data;
    _goalDate ??= data.assumptions.goalDate;
    notifyListeners();
    unawaited(loadUsdRate());
    return data;
  }

  // STATE: 다시 시도 → ①·③·④의 FutureBuilder가 로딩부터 다시 그린다
  void reload() {
    _lastChange = null;
    _loadFuture = _load();
    notifyListeners();
  }

  bool get hasData => _data != null;
  OutlookSnapshot? get outlook => _data?.outlook;
  List<PlannedPayment> get payments =>
      List.unmodifiable(_data?.payments ?? const <PlannedPayment>[]);
  DemoAssumptions get assumptions =>
      _data?.assumptions ?? DemoAssumptions.fallback;

  // ── 목표일 (①·④·⑤가 공유) ──────────────────────────────────────────────
  String? _goalDate;
  String get goalDate => _goalDate ?? assumptions.goalDate;

  // STATE: ④에서 목표일 변경 → ① 예상 잔액, ④ 반영/제외, ⑤ 비교가 함께 바뀐다
  void setGoalDate(String value) {
    if (value == _goalDate) return;
    _goalDate = value;
    _lastChange = null; // 목표일이 바뀌면 이전 비교는 맞지 않는다.
    notifyListeners();
  }

  /// 현재 목표일 기준 전망. 데이터가 없으면 null.
  Forecast? forecast({Map<String, int> delays = const {}}) {
    final data = _data;
    if (data == null) return null;
    return computeForecast(
      balances: data.outlook?.balances ?? const [],
      payments: data.payments,
      assumptions: data.assumptions,
      goalDate: goalDate,
      delays: delays,
    );
  }

  // ── ② 등록 (POST) ──────────────────────────────────────────────────────
  bool _saving = false;
  bool get saving => _saving;
  int? _lastAddedId;

  /// 방금 등록한 항목 id. ③·④에서 같은 항목을 강조해 찾게 한다.
  int? get lastAddedId => _lastAddedId;

  BalanceChange? _lastChange;
  BalanceChange? get lastChange => _lastChange;

  void dismissChange() {
    _lastChange = null;
    notifyListeners();
  }

  void _recordChange(String name, int? before) {
    final after = forecast()?.projectedKrw;
    _lastChange = before == null || after == null
        ? null
        : BalanceChange(name: name, before: before, after: after);
  }

  // STATE: 저장 성공 → 예정 항목 목록에 추가 → ①·③·④·⑤ 다시 그림
  Future<PlannedPayment> addPayment(PaymentDraft draft) async {
    if (_saving) throw const ApiException('저장 중입니다. 잠시만 기다려 주세요.');
    _saving = true;
    notifyListeners();
    try {
      final saved = await _api.createPlannedPayment(draft);
      final before = forecast()?.projectedKrw;
      final data = _data;
      if (data != null) {
        _data = PlannerData(
          outlook: data.outlook,
          payments: [...data.payments, saved],
          assumptions: data.assumptions,
        );
      }
      _lastAddedId = saved.id;
      _recordChange(saved.name, before);
      return saved;
    } finally {
      _saving = false;
      notifyListeners();
    }
  }

  // ── ② 수정 (PATCH) ─────────────────────────────────────────────────────
  // STATE: 수정 성공 → 같은 id의 항목만 바꿔 끼움 → ①·③·④·⑤가 새 금액·날짜로 다시 계산
  Future<PlannedPayment> updatePayment(int id, PaymentDraft draft) async {
    if (_saving) throw const ApiException('저장 중입니다. 잠시만 기다려 주세요.');
    _saving = true;
    notifyListeners();
    try {
      final saved = await _api.updatePlannedPayment(id, draft);
      final before = forecast()?.projectedKrw;
      final data = _data;
      if (data != null) {
        _data = PlannerData(
          outlook: data.outlook,
          payments: [for (final p in data.payments) p.id == id ? saved : p],
          assumptions: data.assumptions,
        );
      }
      _recordChange(saved.name, before);
      return saved;
    } finally {
      _saving = false;
      notifyListeners();
    }
  }

  // ── 표시 통화 (모든 화면이 공유) ─────────────────────────────────────
  String? _displayCurrency;

  /// null이면 원래 통화 그대로.
  String? get displayCurrency => _displayCurrency;

  // STATE: 상단 통화 버튼 → 모든 화면의 금액 표시가 바뀐다(저장 값은 그대로)
  void setDisplayCurrency(String? value) {
    _displayCurrency = value;
    notifyListeners();
  }

  // ── 외부 API: USD 환율 ─────────────────────────────────────────────────
  double? _krwPerUsd;
  double? get krwPerUsd => _krwPerUsd;

  /// 실패해도 화면은 그대로 둔다(USD 선택만 막힌다).
  Future<void> loadUsdRate() async {
    try {
      final rates = await _api.fetchReferenceRates('KRW');
      _krwPerUsd = rates.toBase('USD', 1);
    } on ApiException {
      _krwPerUsd = null;
    }
    notifyListeners();
  }

  double? _krwPer(String currency) =>
      assumptions.krwPerUnit[currency]?.toDouble() ??
      (currency == 'USD' ? _krwPerUsd : null);

  /// USD로 바꿔 볼 때는 고정 예시 환율이 아니라 외부 API의 오늘 환율을 쓴다.
  double? _krwPerTarget(String currency) =>
      currency == 'USD' ? _krwPerUsd : _krwPer(currency);

  /// 선택한 표시 통화로 쓴 금액. 환율을 모르면 원래 통화 그대로 보여 준다.
  String money(String currency, int amount) {
    final target = _displayCurrency ?? currency;
    final from = _krwPer(currency);
    final to = _krwPerTarget(target);
    if (target == currency || from == null || to == null) {
      return amount < 0
          ? '−${formatMoney(currency, -amount)}'
          : formatMoney(currency, amount);
    }
    return formatApprox(target, amount * from / to);
  }
}
