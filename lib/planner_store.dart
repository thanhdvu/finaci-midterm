// 앱 상태 — Provider + ChangeNotifier (기말 필수 기술)
//
// 한 번 저장한 예정 항목을 ①·③·④·⑤가 같은 목록으로 본다(P06·P07: 재입력 없음).
// 공유하는 상태: 예정 항목, 현재 잔액(outlook), 기준일·고정 환율, 선택한 목표일,
//               참고 환율의 기준 통화와 결과, 마지막으로 등록한 항목.
// 화면 안에서만 쓰는 선택(탭, 필터, 입력 중 값)은 각 StatefulWidget의 setState로 둔다.
import 'package:flutter/foundation.dart';

import 'api.dart';
import 'forecast.dart';
import 'models.dart';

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
    return data;
  }

  // STATE: 다시 시도 → ①·③·④의 FutureBuilder가 로딩부터 다시 그린다
  void reload() {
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

  // STATE: 저장 성공 → 예정 항목 목록에 추가 → ①·③·④·⑤ 다시 그림
  Future<PlannedPayment> addPayment(PaymentDraft draft) async {
    if (_saving) throw const ApiException('저장 중입니다. 잠시만 기다려 주세요.');
    _saving = true;
    notifyListeners();
    try {
      final saved = await _api.createPlannedPayment(draft);
      final data = _data;
      if (data != null) {
        _data = PlannerData(
          outlook: data.outlook,
          payments: [...data.payments, saved],
          assumptions: data.assumptions,
        );
      }
      _lastAddedId = saved.id;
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
      final data = _data;
      if (data != null) {
        _data = PlannerData(
          outlook: data.outlook,
          payments: [
            for (final p in data.payments) p.id == id ? saved : p,
          ],
          assumptions: data.assumptions,
        );
      }
      return saved;
    } finally {
      _saving = false;
      notifyListeners();
    }
  }

  // ── ④ 참고 환율 (외부 API) ──────────────────────────────────────────────
  String _rateBase = 'KRW';
  String get rateBase => _rateBase;
  Future<ReferenceRates>? _ratesFuture;

  Future<ReferenceRates> get ratesFuture =>
      _ratesFuture ??= _api.fetchReferenceRates(_rateBase);

  // STATE: 기준 통화 변경 또는 다시 시도 → ④ 참고 환산 카드만 다시 요청
  void setRateBase(String base) {
    if (base == _rateBase && _ratesFuture != null) return;
    _rateBase = base;
    _ratesFuture = _api.fetchReferenceRates(base);
    notifyListeners();
  }

  void retryRates() {
    _ratesFuture = _api.fetchReferenceRates(_rateBase);
    notifyListeners();
  }
}
