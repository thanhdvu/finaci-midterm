# finaci (피나시) — GAI3008 기말 프로젝트 (중간 앱 v2)

> 기말 가이드 v2.3 4장의 README 7개 항목 순서로 정리했다. `TODO(작성자)`는 작성자가 직접 채울 칸이다.
> 중간고사 제출 README는 커밋 `c44c973`에 그대로 남아 있다.

## 1. 앱 소개

**finaci** · 부제: 다국가·다중 통화 생활비 계획 도우미 · 카테고리: 금융

**가상 스토어 페이지:** [docs/store-page.png](docs/store-page.png)

**온라인 데모 (연습 모드):** https://mockserver-eight.vercel.app — 사용자 테스트용 빌드. 서버 자료는 읽기만 하고(`mock_server/api/server.js`는 POST·PATCH를 403으로 막는다), 등록·수정은 `--dart-define=DEMO_WRITE=local`로 방문자의 브라우저 메모리에만 저장한다. 새로고침하면 처음 자료로 돌아간다. json-server에 실제로 POST·PATCH하는 동작은 6장처럼 로컬에서 확인한다.

TODO(작성자): 200–300자 소개. (누구의 어떤 순간을 바꾸는지, 한 번 등록한 예정 항목이 목록·전망에서 어떻게 다시 보이는지)

| ① 현금흐름 홈 | ② 등록 · 수정 | ③ 예정 항목 목록 | ④ 목표일 전망 | ⑤ 급여 지연 비교 |
|---|---|---|---|---|
| <img src="docs/screenshots/final/01-home.png" width="150" alt="현금흐름 홈"> | <img src="docs/screenshots/final/02e-register-filled.png" width="150" alt="등록"> | <img src="docs/screenshots/final/03b-list-after-post.png" width="150" alt="예정 항목 목록"> | <img src="docs/screenshots/final/04a-forecast.png" width="150" alt="목표일 전망"> | <img src="docs/screenshots/final/05b-delay-7days.png" width="150" alt="급여 지연 비교"> |

> 중간고사 캡처(`docs/screenshots/finaci-*.png`)는 기말 기능의 증거로 쓰지 않는다. 기말 캡처는 `docs/screenshots/final/`에 새로 넣는다.

## 2. 문제 · 목적 · 성공 기준

- 문제와 근거, 목적, 성공 기준의 원문: [docs/goal.md](docs/goal.md)
- 근거 자료: 중간 프로젝트 Wallet 사용자 여정의 최저점(6단계 Statistics/Outlook, -2) — [docs/사용자여정.md](docs/사용자여정.md), [docs/원인분석.md](docs/원인분석.md). 개인 관찰이며 모든 사용자로 일반화하지 않는다.
- 문제 정의: 여러 통화로 생활비를 관리하는 사람이 목표일에 얼마가 남을지 확인할 때, 이미 등록한 수입과 지출을 다시 입력해야 하는 불편을 줄이고자 했다.

## 3. 사용한 기술과 위치

| 기술 (가이드 필수) | 어디에 (파일) | 무엇을 |
|---|---|---|
| Future · async/await | `lib/planner_store.dart` (`_load`, `addPayment`, `updatePayment`), `lib/api.dart` | 세 GET을 `Future.wait`로 함께 받고, 저장·수정은 `await` 후 화면 갱신 |
| StatelessWidget · StatefulWidget | `lib/screens/*.dart` | 입력 중 값·탭·필터는 각 화면 `State`의 `setState`, 표시용 카드는 Stateless |
| Form · 입력 검증 | `lib/screens/d_register_screen.dart` | 유형·이름·금액(1 이상 정수)·통화·분류·예정일(기준일 다음 날부터)·반복 종료일. 잘못된 입력은 요청을 보내지 않음 |
| FutureBuilder 4상태 | `lib/screens/a_list_screen.dart`, `b_detail_screen.dart`, `c_delay_screen.dart`, `e_forecast_screen.dart` | 로딩 · 오류(다시 시도) · 빈 상태 · 데이터 |
| Provider (ChangeNotifier) | `lib/planner_store.dart`, `lib/main.dart` | 예정 항목·목표일·표시 통화 상태를 ①–⑤가 공유 |
| json-server 읽기 · 쓰기 | `lib/api.dart`, `mock_server/` | GET `/outlook` `/plannedPayments` `/demoAssumptions`, POST `/plannedPayments`, PATCH `/plannedPayments/{id}` |
| 외부 공개 API | `lib/api.dart` `fetchReferenceRates` | open.er-api.com USD 환율(키 없음). 금액 표시에만 쓰고, 실패해도 원금과 전망은 유지 |
| 암묵적 애니메이션 + 동작 줄이기 | `lib/screens/e_forecast_screen.dart` (`AnimatedSwitcher`) | 목표일을 바꾸면 220ms 페이드. `MediaQuery.disableAnimationsOf`가 켜져 있으면 `Duration.zero` |
| 다크패턴 예시 | `lib/screens/dark_pattern_demo.dart` | 미리 체크된 선택 vs 정직한 버전, 저장하지 않음 (5장) |

고른 확장과 뺀 것: [docs/menu.md](docs/menu.md)

## 4. 구조와 데이터 흐름

```
화면(View) ①–⑤ ──watch/select──▶ PlannerStore (ChangeNotifier, Provider)
     │                                  │  computeForecast(...)  ← lib/forecast.dart (순수 함수)
     │ 저장·수정 요청                     ▼
     └───────────────▶ PlannerApi (lib/api.dart) ──HTTP──▶ json-server (mock_server/db.json)
                                        └──HTTP──▶ open.er-api.com (USD 환율)
```

TODO(작성자): 직접 그린 아키텍처 그림으로 바꾸고, 그림의 상자 이름이 위 파일·클래스 이름과 같은지 확인한다(가이드: 그리기 → 이해 → 코드와 확인).

데이터 흐름 한 가지 예: ②에서 저장 → `PlannerStore.addPayment` → `POST /plannedPayments` → 응답 항목을 목록에 추가 → `notifyListeners()` → ①·③·④·⑤가 같은 항목으로 다시 계산·표시.

| 화면 | 파일 | 하는 일 | 읽기 / 쓰기 |
|---|---|---|---|
| ① 현금흐름 홈 | `lib/screens/a_list_screen.dart` | 표시 통화 선택, 통화별 잔액, 계산한 목표일 예상 잔액, 예정 항목 | GET + 외부 API |
| ② 예정 항목 등록 · 수정 | `lib/screens/d_register_screen.dart` | Form 검증, 다크패턴 예시 비교 | POST · PATCH |
| ③ 예정 항목 목록 | `lib/screens/b_detail_screen.dart` | 기간 필터, 전망 반영/제외, 연필 버튼으로 수정 | GET |
| ④ 목표일 전망 상세 | `lib/screens/e_forecast_screen.dart` | 현재→예상 분해, 반영/제외 이유, 목표일 변경 | GET |
| ⑤ 급여 지연 비교 | `lib/screens/c_delay_screen.dart` | 같은 규칙으로 정상/지연 두 전망 비교 | GET |

화면 이동은 모두 `Navigator.push`이며 `lib/routes.dart`에 모았다.

## 5. 검증 · 피드백 · 한계 · 다크패턴

**자동 확인** (2026-12-23, 사용성 개선 1차 반영, Windows): `flutter analyze` 이슈 0 · `flutter test` 22개 통과 · `flutter build web` 성공. 커밋별 기록은 [docs/progress.md](docs/progress.md).

**실기기:** iPhone 브라우저에서 배포 데모(Flutter Web)를 직접 눌러 봤다 — [30초 화면 녹화](docs/video/final/iphone-demo-30s.mp4) (1.3배속, 일부 구간 잘라냄) · [화면](docs/screenshots/final/iphone-home.png). 네이티브 설치가 아니다: 개발 PC에 Android SDK가 없고(2026-12-23 `flutter doctor`) iOS 빌드에 필요한 Mac이 없어 APK·에뮬레이터·iOS 설치본을 만들지 못했다.

**사용자 리뷰 (3명):** 친한 친구, 카페 사장님, 어머니에게 개선 전 버전을 보여 주고 의견을 들었다. 개선 1차 반영 후의 반응은 아직 받지 않았다.

| 사용자 | 좋았던 점 | 어려웠던 점 |
|---|---|---|
| A · 친한 친구, 22세 베트남 유학생 (KRW·VND) | 두 통화와 알바비·지원금 일정을 함께 본다 | 첫 화면에 글자와 숫자가 많다. 카드·그래프를 눌러 보고 싶다 |
| B · 카페 사장님, 미국 주식 (KRW·USD) | 예정 수입·지출을 한곳에서 본다 | 지금 쓸 수 있는 돈이 한눈에 안 보인다. 두 환율이 헷갈린다. 달러 소수점이 안 된다 |
| C · 어머니, 국제기구 직원 (다통화·출장비) | 원래 통화 금액을 유지한다 | 보유금·예정 수입·선결제 구분이 필요하다. 눌리는 영역과 오류 칸이 잘 안 보인다 |

다크패턴: 세 사람 모두 금액·날짜를 넣는 데 집중하면 미리 체크된 반복을 지나칠 것 같다고 했다. 직접 고르고 다음 예정일을 확인하는 방식을 유지한다.

**개선 1차 (구현함, 실제 사용자 확인 전):**
1. (P0) 핵심 숫자 중심의 시각적 위계, 부가 설명은 `ExpansionTile`로 접기
2. (P0) 예상 잔액 카드에 `InkWell`을 적용해 누르면 전망 상세로 이동
3. (P1) 저장 직후 잔액의 이전 → 이후를 `AnimatedSwitcher`·`AnimatedContainer`로 표시 (동작 줄이기면 애니메이션 없이)
4. (P1) 그래프 막대를 누르면 `Tooltip`·`showModalBottomSheet`로 그날 내역 표시
5. (추가 의견) 상단의 작은 통화 버튼으로 모든 금액을 원래 통화·KRW·VND·USD로 전환 (KRW·VND는 고정 예시 환율, USD는 open.er-api.com)

**한계 (코드에서 확인한 것):**
- 기준일을 2026-10-28로 고정했다. 오늘 날짜를 쓰면 시연 데이터 대부분이 과거가 된다.
- 전망은 고정 예시 환율(`demoAssumptions.krwPerUnit`)로 계산한다. 실제 환율·환전 수수료·변동 지출은 넣지 않는다.
- 금액은 정수만 받는다(USD 센트 단위 미지원). 소수점이나 12,50 같은 입력은 저장하지 않고 오류로 알려 준다.
- 매월 반복 항목을 수정하면 한 회차가 아니라 모든 회차가 함께 바뀐다(화면에 안내).
- 수정은 있지만 삭제(DELETE)는 없다.
- 저장 요청이 시간 초과되면 서버에 이미 저장됐을 수 있어, 다시 저장하기 전에 목록을 새로 불러오라고 안내한다(자동 중복 방지는 없음).

**다크패턴 예시 (미리 체크된 선택):** ② 아래 "다크패턴 예시 보기"(기본은 접힘). 왼쪽은 '매월 반복'이 처음부터 체크되고 설명이 작고 흐리다. 오른쪽 정직한 버전은 기본 꺼짐이고 다음 반영 날짜를 그대로 보여 준다. 이 패널은 저장 요청·공유 상태·실제 입력 칸에 영향이 없다(위젯 테스트로 확인). 앱의 실제 입력 칸은 정직한 버전과 같다.

## 6. 실행 방법

준비물: Flutter SDK(Dart 3.10 이상), Node.js 22 이상 25 미만.

```bash
# 터미널 1 — 목업 서버
cd mock_server
npm ci            # json-server 0.17.4
npm run reset     # db.json을 시연용 원본(db.seed.json)으로 되돌림
npm start         # GET · POST · PATCH 허용 (읽기 전용: npm run start:readonly)

# 터미널 2 — 저장소 루트
flutter pub get
flutter run -d chrome
```

| 실행 대상 | 서버 주소 | 설정 |
|---|---|---|
| Chrome · Windows · iOS 시뮬레이터 | `http://localhost:3000` | 기본값 |
| Android 에뮬레이터 | `http://10.0.2.2:3000` | 기본값 |
| 같은 Wi-Fi의 휴대폰 | `http://<PC_IPv4>:3000` | `--dart-define=API_BASE=http://<PC_IPv4>:3000` |
| Vercel 온라인 데모 (연습 모드) | 같은 도메인의 `/api` | `flutter build web --dart-define=API_BASE=/api --dart-define=DEMO_WRITE=local` 후 `build/web`을 `mock_server/public`에 복사, `npx vercel --cwd mock_server --prod` |

상태 시연: `--dart-define=DEMO_STATE=loading` · `error` · `empty` · `rate-error`(④ 환율만 실패).
확인 3종: `flutter analyze && flutter test && flutter build web` (테스트는 가짜 API를 써서 서버 없이 실행).

## 7. 출처 · AI 사용 기록

- AI 규칙: [AGENTS.md](AGENTS.md). 기말 AI 기록: [docs/기말-prompt-log.md](docs/기말-prompt-log.md), 커밋 마지막 줄 `AI: 도구 / 받아들임 / 고침 / 버림`, 그 줄이 빠진 커밋의 보충: [docs/progress.md](docs/progress.md).
- 참고 환율: [ExchangeRate-API 공개 엔드포인트](https://www.exchangerate-api.com/docs/free) (open.er-api.com). 응답 원문은 저장소에 넣지 않는다.
- 비교 대상 앱 리뷰: [docs/wallet-review-notes.md](docs/wallet-review-notes.md) (중간고사 수집, 2026-10-28).
- 글꼴: Noto Sans KR (`assets/fonts/NotoSansKR-VF.ttf`), SIL Open Font License 1.1 (`assets/fonts/OFL.txt`).
- 자산: mascot 이미지(`assets/mascot/finaci-explaining.png`)는 앞선 finaci 프로젝트에서 복사했다. 원 제작자와 라이선스는 확인되지 않았다 — TODO(작성자).
- 중간고사 자료(설계 원칙, 발표 대본, 자가평가): `docs/디자인가이드.md`, `docs/원칙카드.md`, `docs/발표대본.md`, `docs/자가평가.md`.
