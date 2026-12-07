# AGENTS.md — GAI3008 기말: finaci v2 작업 규칙

## 목적
중간고사 UI 프로토타입(커밋 `c44c973`, 당시 규칙도 그 커밋의 이 파일에 있다)을 **실제로 동작하는 Flutter 앱**으로 키운다.
기준 문서: 기말 프로젝트 가이드라인 v2.3, `docs/goal.md`(확정 계획), `docs/기말설계.md`(대응표·설계). 이 파일은 Claude Code · Cursor · Copilot이 함께 읽는다.

## 반드시 지킬 것 (MUST)
- 화면은 `docs/goal.md`의 5개다: ① 현금흐름 홈 ② 예정 항목 등록 ③ 예정 항목 목록 ④ 목표일 전망 상세 ⑤ 급여 지연 비교. 모두 `Navigator.push` 전체 화면이며 이동은 `lib/routes.dart`에만 둔다. 기획에 없는 화면은 만들지 않는다.
- 여러 화면이 공유하는 상태는 Provider(`lib/planner_store.dart`의 ChangeNotifier)에 둔다. 한 화면 안의 선택(탭, 필터, 입력 중 값)은 `StatefulWidget` + `setState`.
- 네트워크 요청은 `lib/api.dart`에만 둔다. json-server: GET `/outlook` `/plannedPayments` `/demoAssumptions`, POST `/plannedPayments`. 외부 API는 참고 환율(`open.er-api.com`) 하나.
- 서버 자료를 쓰는 화면은 FutureBuilder로 **로딩 / 오류+다시 시도 / 빈 상태 / 데이터**를 모두 그린다(`lib/widgets.dart`의 `LoadingView` · `ErrorView` · `EmptyView`).
- 입력은 `Form` + validator로 검증하고, 잘못된 입력은 서버에 보내지 않는다. 저장 실패 시 입력값을 지우지 않는다.
- 전망 계산은 `lib/forecast.dart`의 순수 함수에만 둔다. 계산 규칙을 바꾸면 `test/forecast_test.dart`와 `docs/기말설계.md` 4장을 같이 고친다.
- 레이아웃은 `LayoutBuilder` 또는 `MediaQuery.sizeOf`로 **창 너비** 기준 분기한다(기기 종류로 분기하지 않는다).
- 위젯·클래스 이름과 화면 파일 맨 위 **디자인 가이드 대응표** 주석(번호 · 위젯명 · 비즈니스 명칭 · 원칙)을 유지하고, 원칙을 보여 주는 줄 끝에 `// R-3 P05`처럼 단다. 상태가 바뀌는 지점은 `// STATE: <데이터> → <보이는 곳>` 주석.
- 금액은 원래 통화와 KRW 환산을 구분해 표시하고, 예상값은 "보장 잔액이 아님"을 가까이에 둔다(P01·P05).

## 하지 말 것 (MUST NOT)
- Firebase(인증·DB 포함) 사용 금지. 로그인·결제·실제 은행 연동·송금·환전 금지.
- 외부 유료 API, LLM API 호출, 실제 개인정보 사용 금지. AI 조언처럼 보이는 문구 금지.
- `shared_preferences`, `sqflite`, `hive` 등 로컬 영구 저장 추가 금지(저장은 json-server만).
- `riverpod`, `flutter_bloc`, `get`, `mobx` 등 Provider 외 상태관리 패키지 금지.
- `pubspec.yaml`에 패키지를 추가하기 전에 이유를 말하고 사람에게 확인받는다. 지금 추가 패키지: `http`, `provider`, `flutter_localizations`(SDK).
- 자동 생성 파일(`*/GeneratedPluginRegistrant*`, `generated_plugin*`)의 줄바꿈 변경만 있는 diff는 커밋하지 않는다.

## 작업 방식
- 한 번에 화면 하나씩. 만들기 전에 위젯 트리(요소 번호 · 위젯명 · 비즈니스 명칭)를 먼저 보여 준다.
- 끝나면 `flutter analyze`가 0 issues, `flutter test`가 모두 통과하는지 확인한다. 빌드가 성공할 때마다 커밋한다.
- AI가 한 일은 `docs/기말-prompt-log.md`에 F번호로 남긴다. 중간 문서(`docs/` 기존 파일)는 고치지 않는다.
- push, merge, 태그, 제출은 사람이 한다.

## 제출 전 자가 점검 (사람이 실행)
```bash
grep -rnE "firebase|FirebaseAuth|SharedPreferences|sqflite|hive|Riverpod|BlocProvider" lib/ pubspec.yaml
flutter analyze && flutter test
```
첫 줄 결과는 비어 있어야 한다.
