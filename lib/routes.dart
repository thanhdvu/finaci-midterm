// 화면 이동 — 5개 화면은 모두 쌓기(Navigator.push)로 연다.
// BottomSheet를 화면 수에 넣지 않는 경우에도 5개가 되도록 ②·④·⑤를 전체 화면으로 만들었다.
//
//   ① 현금흐름 홈 (ListScreen, 첫 화면)
//   ② 예정 항목 등록 (RegisterScreen)     ← ① 중앙 + · ① 등록 버튼 · ③ 등록 버튼
//      같은 화면의 수정 모드(PATCH)        ← ③ 항목의 연필 버튼
//   ③ 예정 항목 목록 (DetailScreen)       ← ① 계획 탭 · 전체 보기
//   ④ 목표일 전망 상세 (ForecastScreen)   ← ① 전망 탭 · ①/③ 항목 탭
//   ⑤ 급여 지연 비교 (DelayScreen)        ← ① · ④
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'models.dart';
import 'planner_store.dart';
import 'screens/b_detail_screen.dart';
import 'screens/c_delay_screen.dart';
import 'screens/d_register_screen.dart';
import 'screens/e_forecast_screen.dart';

Future<T?> _push<T>(NavigatorState nav, Widget screen, String name) =>
    nav.push<T>(
      MaterialPageRoute<T>(
        builder: (_) => screen,
        settings: RouteSettings(name: name),
      ),
    );

Future<void> openPaymentList(BuildContext context) =>
    _push<void>(Navigator.of(context), const DetailScreen(), '/payments');

Future<void> openForecast(BuildContext context, {String? focusKey}) =>
    _push<void>(
      Navigator.of(context),
      ForecastScreen(focusKey: focusKey),
      '/forecast',
    );

Future<void> openDelayCompare(BuildContext context) =>
    _push<void>(Navigator.of(context), const DelayScreen(), '/delay');

Future<void> openRegister(BuildContext context) =>
    _openRegister(Navigator.of(context), ScaffoldMessenger.of(context));

/// ② 등록을 열고, 저장했으면 SnackBar로 ③·④에서 확인하도록 안내한다.
Future<void> _openRegister(
  NavigatorState nav,
  ScaffoldMessengerState messenger,
) async {
  final store = nav.context.read<PlannerStore>();
  final saved = await _push<bool>(nav, const RegisterScreen(), '/register');
  if (saved == true && nav.mounted) {
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          '저장했어요. ${_changeText(store) ?? '목록과 전망에서 같은 항목을 확인할 수 있어요.'}',
        ),
        action: SnackBarAction(
          label: '목록 보기',
          onPressed: () => _push<void>(nav, const DetailScreen(), '/payments'),
        ),
      ),
    );
  }
}

/// 저장 직후 안내: 다른 화면으로 가지 않아도 예상 잔액이 어떻게 바뀌었는지 알려 준다.
String? _changeText(PlannerStore store) {
  final change = store.lastChange;
  if (change == null) return null;
  return '목표일 예상 ${store.money('KRW', change.before)} → ${store.money('KRW', change.after)}';
}

/// ② 수정 모드: 이미 있는 항목을 채운 채로 열고, 저장하면 PATCH로 그 항목만 바꾼다.
Future<void> openEdit(BuildContext context, PlannedPayment payment) async {
  final nav = Navigator.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final store = context.read<PlannerStore>();
  final saved = await _push<bool>(
    nav,
    RegisterScreen(initial: payment),
    '/payments/${payment.id}/edit',
  );
  if (saved == true && nav.mounted) {
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          '수정했어요. ${_changeText(store) ?? '목록과 전망을 새 값으로 다시 계산했어요.'}',
        ),
      ),
    );
  }
}

/// 하단 메뉴: 0 대시보드(①) · 1 계획(③) · 2 추가(②) · 3 전망(④) · 4 더보기
void onBottomDestination(BuildContext context, int index, int current) {
  if (index == current) return;
  final nav = Navigator.of(context);
  final messenger = ScaffoldMessenger.of(context);
  if (index == 4) {
    messenger.showSnackBar(
      const SnackBar(content: Text('더보기 메뉴(설정·계좌 관리)는 이번 기말 범위에 넣지 않았어요.')),
    );
    return;
  }
  // 하단 메뉴로 옮길 때는 ①로 돌아간 뒤 연다(뒤로 가기 기록이 계속 쌓이지 않게).
  nav.popUntil((route) => route.isFirst);
  switch (index) {
    case 1:
      _push<void>(nav, const DetailScreen(), '/payments');
    case 2:
      _openRegister(nav, messenger);
    case 3:
      _push<void>(nav, const ForecastScreen(), '/forecast');
  }
}
