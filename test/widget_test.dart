// 위젯 테스트 — 가짜 API(FakeApi)를 쓰므로 서버·인터넷 없이 실행된다.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mid_project_template/api.dart';
import 'package:mid_project_template/main.dart';
import 'package:mid_project_template/models.dart';
import 'package:mid_project_template/planner_store.dart';

const _snapshot = OutlookSnapshot(
  id: 1,
  goalDate: '2027-02-28',
  actualKrw: 1615000,
  projectedKrw: 3135000,
  balances: [
    CurrencyBalance(currency: 'KRW', amount: 1240000),
    CurrencyBalance(currency: 'VND', amount: 7500000),
  ],
  actualTimeline: [
    BalancePoint(label: '10/28', amount: 1615000, barHeight: 86),
  ],
  forecastTimeline: [],
  upcomingPayments: [],
  goal: SavingsGoal(
    name: '다음 학기 등록금',
    savedAmount: 1200000,
    targetAmount: 3000000,
    currency: 'KRW',
    dueDate: '2027-02-28',
    progress: 0.4,
  ),
);

const _seedPayments = [
  PlannedPayment(
    id: 1,
    date: '2026-11-05',
    name: '원격 급여',
    category: '급여',
    amount: 7000000,
    currency: 'VND',
    type: 'income',
    source: '반복 예정 항목',
  ),
  PlannedPayment(
    id: 2,
    date: '2026-11-23',
    name: '월세',
    category: '주거',
    amount: 375000,
    currency: 'KRW',
    type: 'expense',
    source: '반복 예정 항목',
  ),
  PlannedPayment(
    id: 3,
    date: '2027-02-25',
    name: '아르바이트 급여',
    category: '급여',
    amount: 380000,
    currency: 'KRW',
    type: 'income',
    source: '반복 예정 항목',
  ),
];

class FakeApi extends PlannerApi {
  FakeApi({this.outlookLoader, this.ratesError = false});

  Future<List<OutlookSnapshot>> Function()? outlookLoader;
  final bool ratesError;
  final List<PaymentDraft> posted = [];
  final List<PlannedPayment> stored = [..._seedPayments];

  @override
  Future<List<OutlookSnapshot>> fetchOutlook() =>
      outlookLoader?.call() ?? Future.value(const [_snapshot]);

  @override
  Future<List<PlannedPayment>> fetchPlannedPayments() async => [...stored];

  @override
  Future<DemoAssumptions> fetchAssumptions() async => DemoAssumptions.fallback;

  @override
  Future<PlannedPayment> createPlannedPayment(PaymentDraft draft) async {
    posted.add(draft);
    final saved = PlannedPayment.fromJson({
      ...draft.toJson(),
      'id': stored.length + 100,
    })!;
    stored.add(saved);
    return saved;
  }

  final List<(int, PaymentDraft)> patched = [];

  /// 설정하면 PATCH 응답을 이 Future가 끝날 때까지 늦춘다 (두 번 누르기 확인용).
  Future<void>? patchGate;

  @override
  Future<PlannedPayment> updatePlannedPayment(
    int id,
    PaymentDraft draft,
  ) async {
    patched.add((id, draft));
    await patchGate;
    final index = stored.indexWhere((p) => p.id == id);
    // json-server처럼: 없는 id는 404, 있으면 원래 값 위에 보낸 필드를 덮어쓴다(병합).
    if (index < 0) throw const ApiException('수정할 항목을 서버에서 찾지 못했습니다.');
    final old = stored[index];
    final saved = PlannedPayment.fromJson({
      'id': old.id,
      'date': old.date,
      'name': old.name,
      'category': old.category,
      'amount': old.amount,
      'currency': old.currency,
      'type': old.type,
      'source': old.source,
      'visibleIn': old.visibleIn,
      'repeat': old.repeat.name,
      'endDate': old.endDate,
      ...draft.toJson(),
    })!;
    stored[index] = saved;
    return saved;
  }

  @override
  Future<ReferenceRates> fetchReferenceRates(String base) async {
    if (ratesError) throw const ApiException('참고 환율을 받지 못했습니다.');
    return ReferenceRates(
      base: base,
      rates: const {'KRW': 1, 'VND': 20, 'USD': 0.00075},
      updatedAt: 'Mon, 07 Dec 2026 00:02:31 +0000',
      provider: 'test',
    );
  }
}

void _setSize(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _tapText(WidgetTester tester, String text) async {
  final finder = find.text(text).last;
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('① 홈: 로딩 → 오류/다시 시도 → 계산한 예상 잔액', (tester) async {
    _setSize(tester, const Size(430, 1000));
    final first = Completer<List<OutlookSnapshot>>();
    var calls = 0;
    final api = FakeApi(
      outlookLoader: () =>
          ++calls == 1 ? first.future : Future.value(const [_snapshot]),
    );
    await tester.pumpWidget(FinaciApp(store: PlannerStore(api: api)));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    first.completeError(const ApiException('test error'));
    await tester.pumpAndSettle();
    expect(find.text('현금흐름을 불러오지 못했습니다.'), findsOneWidget);

    await tester.tap(find.text('다시 시도'));
    await tester.pumpAndSettle();
    expect(find.text('내 현금흐름'), findsOneWidget);
    // 1,615,000 + 350,000 − 375,000 + 380,000 = 1,970,000 (앱이 계산)
    expect(find.text('₩1,970,000'), findsWidgets);
    expect(calls, 2);
  });

  testWidgets('① 홈: 데이터가 비면 빈 상태 안내', (tester) async {
    _setSize(tester, const Size(430, 1000));
    final api = FakeApi(outlookLoader: () async => const []);
    await tester.pumpWidget(FinaciApp(store: PlannerStore(api: api)));
    await tester.pumpAndSettle();
    expect(find.textContaining('표시할 현금흐름이 없습니다.'), findsOneWidget);
  });

  testWidgets('② 등록: 잘못된 입력은 오류를 보여 주고 POST하지 않는다', (tester) async {
    _setSize(tester, const Size(430, 1200));
    final api = FakeApi();
    await tester.pumpWidget(FinaciApp(store: PlannerStore(api: api)));
    await tester.pumpAndSettle();

    await _tapText(tester, '예정 항목 등록');
    expect(find.text('저장'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextFormField, '금액'), '0');
    await _tapText(tester, '저장');

    expect(find.text('수입인지 지출인지 선택해 주세요.'), findsOneWidget);
    expect(find.text('항목 이름을 입력해 주세요.'), findsOneWidget);
    expect(find.text('0보다 큰 금액을 입력해 주세요.'), findsOneWidget);
    expect(find.text('통화를 골라 주세요.'), findsOneWidget);
    expect(find.text('예정일을 선택해 주세요.'), findsOneWidget);
    expect(api.posted, isEmpty);
  });

  testWidgets('② 작은 화면: 맨 아래에서 저장해도 위 칸까지 검사하고 첫 오류 칸으로 이동한다', (tester) async {
    _setSize(tester, const Size(375, 560));
    final api = FakeApi();
    await tester.pumpWidget(FinaciApp(store: PlannerStore(api: api)));
    await tester.pumpAndSettle();
    await _tapText(tester, '예정 항목 등록');
    // 사용자가 맨 아래까지 밀어 올린 뒤 저장한다
    for (var i = 0; i < 8; i++) {
      await tester.drag(find.byType(Form), const Offset(0, -300));
      await tester.pumpAndSettle();
    }
    await _tapText(tester, '저장');

    expect(api.posted, isEmpty);
    expect(tester.takeException(), isNull);
    final error = find.text('수입인지 지출인지 선택해 주세요.');
    expect(error, findsOneWidget);
    expect(tester.getTopLeft(error).dy, inInclusiveRange(0, 560));
  });

  testWidgets('② 다크패턴 예시: 접힌 채 시작하고, 체크를 바꿔도 저장·실제 입력은 그대로', (tester) async {
    _setSize(tester, const Size(430, 1600));
    final api = FakeApi();
    final store = PlannerStore(api: api);
    await tester.pumpWidget(FinaciApp(store: store));
    await tester.pumpAndSettle();
    await _tapText(tester, '예정 항목 등록');

    // 기본은 접힘: 비교 카드가 보이지 않는다
    expect(find.text('정직한 버전'), findsNothing);
    await _tapText(tester, '다크패턴 예시 보기');
    expect(find.text('다크패턴 예시'), findsOneWidget);
    expect(find.text('정직한 버전'), findsOneWidget);

    CheckboxListTile box(String key) =>
        tester.widget<CheckboxListTile>(find.byKey(ValueKey(key)));
    expect(box('dark-pattern-checkbox').value, isTrue); // 미리 체크됨
    expect(box('honest-checkbox').value, isFalse); // 기본 꺼짐

    await tester.tap(find.byKey(const ValueKey('dark-pattern-checkbox')));
    await tester.tap(find.byKey(const ValueKey('honest-checkbox')));
    await tester.pumpAndSettle();
    expect(box('dark-pattern-checkbox').value, isFalse);
    expect(box('honest-checkbox').value, isTrue);

    // 실제 입력의 '매월 같은 날 반복'은 꺼진 그대로, 서버 요청도 없다
    final realSwitch = tester.widget<SwitchListTile>(
      find.widgetWithText(SwitchListTile, '매월 같은 날 반복'),
    );
    expect(realSwitch.value, isFalse);
    expect(api.posted, isEmpty);
    expect(api.patched, isEmpty);
    expect(store.payments.map((p) => p.id), [1, 2, 3]); // 목록도 그대로
    expect(store.saving, isFalse);
  });

  test('② 수정(PATCH): 월세 400,000 → 450,000이면 목표일 전망이 50,000 줄어든다', () async {
    final api = FakeApi();
    final store = PlannerStore(api: api);
    await store.loadFuture;
    const rent = PaymentDraft(
      type: 'expense',
      name: '월세',
      category: '주거',
      amount: 400000,
      currency: 'KRW',
      date: '2026-12-23',
    );
    final saved = await store.addPayment(rent);
    final before = store.forecast()!.projectedKrw;

    final edited = await store.updatePayment(
      saved.id,
      const PaymentDraft(
        type: 'expense',
        name: '월세',
        category: '주거',
        amount: 450000,
        currency: 'KRW',
        date: '2026-12-23',
      ),
    );

    expect(edited.id, saved.id); // 새 항목이 아니라 같은 항목
    expect(
      store.payments.where((p) => p.name == '월세' && p.date == '2026-12-23'),
      hasLength(1),
    );
    expect(store.forecast()!.projectedKrw, before - 50000);
    expect(api.patched.single.$1, saved.id);
  });

  test('② 수정 중에 한 번 더 누르면 PATCH를 다시 보내지 않는다', () async {
    final api = FakeApi();
    final store = PlannerStore(api: api);
    await store.loadFuture;
    final gate = Completer<void>();
    api.patchGate = gate.future;
    const draft = PaymentDraft(
      type: 'expense',
      name: '월세',
      category: '주거',
      amount: 450000,
      currency: 'KRW',
      date: '2026-11-23',
    );
    final first = store.updatePayment(2, draft);
    await expectLater(
      store.updatePayment(2, draft),
      throwsA(isA<ApiException>()),
    );
    gate.complete();
    await first;
    expect(api.patched, hasLength(1));
    expect(store.saving, isFalse);
  });

  testWidgets('③ 연필 버튼 → ② 수정 모드: 값이 채워지고, 잘못 고치면 PATCH하지 않는다', (tester) async {
    _setSize(tester, const Size(430, 1600));
    final api = FakeApi();
    await tester.pumpWidget(FinaciApp(store: PlannerStore(api: api)));
    await tester.pumpAndSettle();
    await _tapText(tester, '예정 항목 전체 보기');

    final edit = find.byTooltip('월세 수정 (11월 23일)').first;
    await tester.ensureVisible(edit);
    await tester.tap(edit);
    await tester.pumpAndSettle();
    expect(find.text('예정 항목 수정'), findsOneWidget);
    expect(find.widgetWithText(TextFormField, '375000'), findsOneWidget);

    final amount = find.widgetWithText(TextFormField, '금액');
    await tester.enterText(amount, '0');
    await _tapText(tester, '수정 저장');
    expect(find.text('0보다 큰 금액을 입력해 주세요.'), findsOneWidget);
    expect(api.patched, isEmpty);

    await tester.enterText(amount, '425000');
    await _tapText(tester, '수정 저장');
    expect(api.patched.single.$1, 2);
    expect(api.patched.single.$2.amount, 425000);
    expect(api.patched.single.$2.source, '반복 예정 항목'); // 원래 출처 유지
    expect(api.posted, isEmpty);
  });

  testWidgets('② 금액: 12.50·12,50은 막고 1,250,000은 받는다', (tester) async {
    _setSize(tester, const Size(430, 1200));
    final api = FakeApi();
    await tester.pumpWidget(FinaciApp(store: PlannerStore(api: api)));
    await tester.pumpAndSettle();
    await _tapText(tester, '예정 항목 등록');
    final amount = find.widgetWithText(TextFormField, '금액');

    await tester.enterText(amount, '12.50');
    await tester.pumpAndSettle();
    expect(find.text('지금은 정수 금액만 저장할 수 있어요(소수점 미지원).'), findsOneWidget);

    await tester.enterText(amount, '12,50');
    await tester.pumpAndSettle();
    expect(find.text('쉼표는 천 단위 구분에만 쓸 수 있어요. 예: 1,250,000'), findsOneWidget);

    await tester.enterText(amount, '1,250,000');
    await tester.pumpAndSettle();
    expect(find.textContaining('쉼표는'), findsNothing);
    expect(find.textContaining('소수점'), findsNothing);
    expect(api.posted, isEmpty);
  });

  test('② 반복을 끄고 수정하면 예전 종료일이 남지 않는다 (병합 PATCH)', () async {
    final api = FakeApi();
    final store = PlannerStore(api: api);
    await store.loadFuture;
    final saved = await store.addPayment(
      const PaymentDraft(
        type: 'expense',
        name: '구독',
        category: '통신',
        amount: 10000,
        currency: 'KRW',
        date: '2026-11-10',
        repeat: PaymentRepeat.monthly,
        endDate: '2027-02-10',
      ),
    );
    expect(saved.endDate, '2027-02-10');
    final edited = await store.updatePayment(
      saved.id,
      const PaymentDraft(
        type: 'expense',
        name: '구독',
        category: '통신',
        amount: 10000,
        currency: 'KRW',
        date: '2026-11-10',
      ),
    );
    expect(edited.repeat, PaymentRepeat.none);
    expect(edited.endDate, isNull);
  });

  test('② 없는 항목을 수정하면 오류를 내고 목록은 바꾸지 않는다', () async {
    final api = FakeApi();
    final store = PlannerStore(api: api);
    await store.loadFuture;
    final before = store.payments;
    await expectLater(
      store.updatePayment(
        9999,
        const PaymentDraft(
          type: 'expense',
          name: '없음',
          category: '주거',
          amount: 1,
          currency: 'KRW',
          date: '2026-11-23',
        ),
      ),
      throwsA(isA<ApiException>()),
    );
    expect(store.payments, before);
    expect(store.saving, isFalse);
  });

  testWidgets('② 한 번 등록 → ③ 목록과 ④ 전망에 같은 항목이 보인다', (tester) async {
    _setSize(tester, const Size(430, 1400));
    final api = FakeApi();
    await tester.pumpWidget(FinaciApp(store: PlannerStore(api: api)));
    await tester.pumpAndSettle();

    await _tapText(tester, '예정 항목 등록');
    await _tapText(tester, '수입');
    await tester.enterText(find.widgetWithText(TextFormField, '항목 이름'), '장학금');
    await tester.enterText(find.widgetWithText(TextFormField, '금액'), '200000');
    await tester.tap(find.text('통화'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('KRW').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('분류'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('장학금').last);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextFormField, '예정일'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('30')); // 2026-10-30
    await tester.tap(find.text('확인'));
    await tester.pumpAndSettle();
    await _tapText(tester, '저장');

    expect(api.posted.single.name, '장학금');
    expect(api.posted.single.date, '2026-10-30');
    expect(find.textContaining('저장했어요'), findsOneWidget);
    // 홈 예상 잔액이 바로 바뀐다: 1,970,000 + 200,000
    expect(find.text('₩2,170,000'), findsWidgets);

    await _tapText(tester, '목록 보기');
    expect(find.text('장학금'), findsOneWidget);
    expect(find.text('방금 등록'), findsOneWidget);

    await _tapText(tester, '장학금');
    expect(find.text('목표일 전망'), findsOneWidget);
    expect(find.text('장학금'), findsOneWidget);
    expect(find.text('₩2,170,000'), findsWidgets);
  });

  testWidgets('① 환율 API가 실패해도 전망은 남고, ④는 원래 금액을 보여 준다', (tester) async {
    _setSize(tester, const Size(430, 2200));
    final api = FakeApi(ratesError: true);
    await tester.pumpWidget(FinaciApp(store: PlannerStore(api: api)));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('표시 통화 바꾸기'));
    await tester.pumpAndSettle();
    expect(find.text('환율을 받지 못했어요'), findsOneWidget);
    expect(find.text('환율 다시 받기'), findsOneWidget);
    await tester.tap(find.text('원래 통화'));
    await tester.pumpAndSettle();
    await _tapText(tester, '목표일 전망 근거 보기');

    expect(find.text('+₫7,000,000'), findsOneWidget); // 원래 통화 금액
    expect(find.text('₩1,970,000'), findsWidgets); // 고정 환율 전망
  });

  testWidgets('⑤ 2/25 급여가 7일 늦으면 목표일 전망에서 빠진다', (tester) async {
    _setSize(tester, const Size(430, 1400));
    final api = FakeApi();
    await tester.pumpWidget(FinaciApp(store: PlannerStore(api: api)));
    await tester.pumpAndSettle();
    await _tapText(tester, '급여 지연 상황 비교');

    expect(find.text('₩1,970,000'), findsOneWidget);
    expect(find.text('₩1,590,000'), findsOneWidget);
    expect(find.textContaining('목표일 뒤로 밀려'), findsOneWidget);

    await _tapText(tester, '3일 지연'); // 2/28 → 아직 목표일 안
    expect(find.text('₩1,970,000'), findsNWidgets(2));
  });

  testWidgets('넓은 화면에서도 ①이 2열로 표시된다', (tester) async {
    _setSize(tester, const Size(1280, 900));
    await tester.pumpWidget(FinaciApp(store: PlannerStore(api: FakeApi())));
    await tester.pumpAndSettle();
    expect(find.text('내 현금흐름'), findsOneWidget);
    expect(find.text('KRW 계좌'), findsOneWidget);
    expect(find.text('VND 계좌'), findsOneWidget);
    // 2열이면 저축 목표 카드가 전망 카드 오른쪽, 같은 높이대에서 시작한다
    final forecastCard = tester.getTopLeft(find.byType(Card).first);
    final goalTitle = tester.getTopLeft(find.text('다음 학기 등록금'));
    expect(goalTitle.dx, greaterThan(forecastCard.dx + 500));
  });

  testWidgets('① 예상 잔액 카드를 누르면 ④ 전망 상세가 열린다', (tester) async {
    _setSize(tester, const Size(430, 1000));
    await tester.pumpWidget(FinaciApp(store: PlannerStore(api: FakeApi())));
    await tester.pumpAndSettle();
    await tester.tap(find.text('목표일 예상 잔액'));
    await tester.pumpAndSettle();
    expect(find.text('목표일 전망'), findsOneWidget);
  });

  testWidgets('① 그래프 막대를 누르면 그날의 예상 잔액이 열린다', (tester) async {
    _setSize(tester, const Size(430, 1000));
    await tester.pumpWidget(FinaciApp(store: PlannerStore(api: FakeApi())));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('bar-0')));
    await tester.pumpAndSettle();
    expect(find.text('기준일의 현재 잔액이에요.'), findsOneWidget);
    expect(find.text('목표일 전망'), findsNothing);
  });

  testWidgets('① 저장 직후 이전 → 이후 예상 잔액을 보여 주고 닫을 수 있다', (tester) async {
    _setSize(tester, const Size(430, 1400));
    final store = PlannerStore(api: FakeApi());
    await tester.pumpWidget(FinaciApp(store: store));
    await tester.pumpAndSettle();
    await store.addPayment(
      const PaymentDraft(
        type: 'income',
        name: '장학금',
        category: '장학금',
        amount: 200000,
        currency: 'KRW',
        date: '2026-10-30',
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('장학금 저장 (+₩200,000)\n₩1,970,000 → ₩2,170,000'),
      findsOneWidget,
    );
    await tester.tap(find.byTooltip('변화 알림 닫기'));
    await tester.pumpAndSettle();
    expect(find.textContaining('장학금 저장'), findsNothing);
  });

  testWidgets('표시 통화를 VND로 바꾸면 모든 금액이 동으로, 원래 통화로 돌리면 그대로', (tester) async {
    _setSize(tester, const Size(430, 1000));
    await tester.pumpWidget(
      FinaciApp(store: PlannerStore(api: _UsdTableApi())),
    );
    await tester.pumpAndSettle();
    Future<void> choose(String item) async {
      await tester.tap(find.byTooltip('표시 통화 바꾸기'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(item));
      await tester.pumpAndSettle();
    }

    await choose('VND ₫');
    expect(find.text('₫39,400,000'), findsWidgets); // ₩1,970,000 × 20
    expect(find.text('₩1,970,000'), findsNothing);
    await choose('원래 통화');
    expect(find.text('₩1,970,000'), findsWidgets);
    // USD는 고정 예시 환율이 아니라 외부 API 환율(0.00075)로 바꾼다.
    await choose('USD \$');
    expect(find.text('\$1,477.50'), findsWidgets); // ₩1,970,000 × 0.00075
  });
}

/// 실제 db.seed.json처럼 고정 예시 환율표에 USD가 있는 서버.
class _UsdTableApi extends FakeApi {
  @override
  Future<DemoAssumptions> fetchAssumptions() async => const DemoAssumptions(
    baseDate: '2026-10-28',
    goalDate: '2027-02-28',
    krwPerUnit: {'KRW': 1, 'VND': 0.05, 'USD': 1300},
    rateLabel: '예시 환율 1 KRW = 20 VND',
  );
}
