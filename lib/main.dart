// finaci v2 — GAI3008 기말 (중간고사 UI 프로토타입을 실제로 동작하는 앱으로)
//
// ┌──────── 디자인 가이드 대응표: 앱 뼈대 ──────────────────────────────────────┐
// │ 번호 │ Flutter 위젯명          │ 비즈니스 명칭(한글)      │ 원칙(P번호)       │
// │ S-1  │ MaterialApp             │ finaci                   │ —                 │
// │ S-2  │ ThemeData(Material 3)   │ finaci 브랜드 색          │ P04 일관성         │
// │ S-3  │ ChangeNotifierProvider  │ 예정 항목·전망 공유 상태  │ P06·P07 재입력 없음 │
// └────────────────────────────────────────────────────────────────────────────┘
// 화면 흐름(docs/기말설계.md, lib/routes.dart와 같게): 5개 화면 모두 Navigator.push
//   ① 현금흐름 홈 → ② 예정 항목 등록 · ③ 예정 항목 목록 · ④ 목표일 전망 상세 · ⑤ 급여 지연 비교
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'api.dart';
import 'planner_store.dart';
import 'screens/a_list_screen.dart';
import 'widgets.dart';

void main() => runApp(const FinaciApp());

class FinaciApp extends StatelessWidget {
  const FinaciApp({super.key, this.store});

  /// 테스트에서 가짜 API를 쓰는 저장소를 넣는다. null이면 json-server를 쓴다.
  final PlannerStore? store;

  @override
  Widget build(BuildContext context) {
    final app = MaterialApp(
      title: 'finaci', // S-1
      debugShowCheckedModeBanner: false,
      // 날짜 선택기·버튼 문구를 한국어로 (Material 기본 위젯 지역화)
      locale: const Locale('ko', 'KR'),
      supportedLocales: const [Locale('ko', 'KR'), Locale('en', 'US')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: 'NotoSansKR',
        colorScheme: ColorScheme.fromSeed(
          seedColor: finaciPrimary,
          surface: finaciCanvas,
          primary: finaciPrimary,
          secondary: finaciAccent,
        ),
        scaffoldBackgroundColor: finaciCanvas,
        appBarTheme: const AppBarTheme(
          backgroundColor: finaciCanvas,
          foregroundColor: finaciInk,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
        ),
        cardTheme: CardThemeData(
          margin: EdgeInsets.zero,
          elevation: 0,
          color: finaciSurface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: const BorderSide(color: finaciBorder),
          ),
        ),
        dividerTheme: const DividerThemeData(color: finaciBorder, thickness: 1),
        chipTheme: ChipThemeData(
          shape: const StadiumBorder(),
          side: const BorderSide(color: finaciBorder),
          selectedColor: finaciSage,
          backgroundColor: finaciSurface,
          labelStyle: const TextStyle(
            fontFamily: 'NotoSansKR',
            fontWeight: FontWeight.w600,
            color: finaciInk,
          ),
        ),
      ), // S-2 P04
      home: const ListScreen(),
    );
    final injected = store;
    return injected == null
        ? ChangeNotifierProvider(
            create: (_) => localWrites
                ? PlannerStore(api: LocalWritePlannerApi())
                : PlannerStore(),
            child: app,
          )
        : ChangeNotifierProvider.value(value: injected, child: app); // S-3
  }
}
