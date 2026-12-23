# finaci (피나시) — GAI3008 기말 프로젝트 (중간 앱 v2)

> 기말 가이드 v2.3 4장의 README 7개 항목 순서로 정리했다.
> 중간고사 제출 README는 커밋 `c44c973`에 그대로 남아 있다.

## 1. 앱 소개

**finaci** · 부제: 다국가·다중 통화 생활비 계획 도우미 · 카테고리: 금융

**가상 스토어 페이지:** [docs/store-page.png](docs/store-page.png)

**온라인 데모 (연습 모드):** https://mockserver-eight.vercel.app — 사용자 테스트용 빌드. 서버 자료는 읽기만 하고(`mock_server/api/server.js`는 POST·PATCH를 403으로 막는다), 등록·수정은 `--dart-define=DEMO_WRITE=local`로 방문자의 브라우저 메모리에만 저장한다. 새로고침하면 처음 자료로 돌아간다. json-server에 실제로 POST·PATCH하는 동작은 6장처럼 로컬에서 확인한다.

finaci는 여러 통화로 수입과 지출을 관리하는 사용자가 목표일까지의 생활비를 미리 계획할 수 있도록 돕는 앱이다. 중간 프로젝트에서 Wallet 앱의 사용자 여정을 분석하면서 예정 항목을 전망 화면에서 다시 입력해야 하는 불편을 발견했다. 이를 개선하기 위해 한 번 등록한 수입과 지출을 여러 화면에서 공유하도록 구현했다. 사용자는 통화별 잔액과 목표일 예상 잔액을 확인하고, 급여가 늦어지는 상황을 비교하면서 자신의 생활비 계획을 보다 능동적으로 점검할 수 있다.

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
| 암묵적 애니메이션 + 동작 줄이기 | `lib/screens/e_forecast_screen.dart`, `a_list_screen.dart` (`AnimatedSwitcher`·`AnimatedContainer`) | 목표일 변경과 저장 직후 잔액 변화를 짧게 보여 준다. `MediaQuery.disableAnimationsOf`가 켜져 있으면 `Duration.zero` |
| 다크패턴 예시 | `lib/screens/dark_pattern_demo.dart` | 미리 체크된 선택 vs 정직한 버전, 저장하지 않음 (5장) |

고른 확장과 뺀 것: [docs/menu.md](docs/menu.md)

## 4. 구조와 데이터 흐름

### 시스템 아키텍처

```mermaid
flowchart TB
    subgraph View["① View Layer — 사용자 인터페이스"]
        A["① 현금흐름 홈"]
        D["② 예정 항목 등록·수정"]
        B["③ 예정 항목 목록"]
        E["④ 목표일 전망 상세"]
        C["⑤ 급여 지연 비교"]
    end

    subgraph VM["② ViewModel Layer — 상태 관리 및 계산"]
        S["PlannerStore<br/>ChangeNotifier + Provider"]
        F["computeForecast()<br/>순수 계산 함수"]
        S -->|계산 요청| F
        F -->|계산 결과| S
    end

    subgraph Data["③ Data Layer — 데이터 처리"]
        API["PlannerApi"]
        HTTP["HttpPlannerApi"]
        LOCAL["LocalWritePlannerApi"]
        API --> HTTP
    end

    View -->|사용자 입력| S
    S -->|notifyListeners| View
    S <-->|데이터 요청 및 응답| API

    HTTP <-->|GET / POST / PATCH| DB[("json-server")]
    HTTP <-->|GET| RATE["Exchange Rate API"]
    LOCAL -->|등록 및 수정| MEM["브라우저 메모리"]
    LOCAL -.->|상속: 조회 기능 그대로| HTTP
```

### 설계 근거

수업에서 배운 MVVM 구조와 관심사의 분리 원칙을 참고하여 화면 구성, 상태 관리, 데이터 처리의 역할을 구분했다. 중간 프로젝트의 사용자 여정 분석에서 발견한 중복 입력 문제를 해결하기 위해 다섯 화면이 하나의 PlannerStore를 공유하도록 설계했다.

화면 내부에서만 사용하는 필터, 입력값, 선택 상태는 StatefulWidget과 setState로 관리하고, 여러 화면에 영향을 주는 예정 항목과 목표일은 Provider와 ChangeNotifier를 활용하여 관리했다.

네트워크 요청은 PlannerApi를 통해 처리하고, 예상 잔액 계산은 computeForecast라는 순수 함수로 분리했다. 이를 통해 화면이나 서버에 의존하지 않고 동일한 입력값에 대한 계산 결과를 독립적으로 검증할 수 있도록 했다.

또한 실제 서버에 데이터를 저장하는 로컬 환경과 브라우저 메모리에서 변경 사항을 유지하는 온라인 데모 환경을 구분하여 여러 사용자가 서로의 데이터에 영향을 주지 않고 기능을 체험할 수 있도록 구성했다.

### 데이터 흐름 뷰 (5단계)

| 단계 | 적용 기술 | finaci에서의 구현 |
|---|---|---|
| 가져오기 | Future, async/await, HTTP GET | json-server에서 잔액, 예정 항목, 계산 기준을 가져온다. |
| 정리 | JSON Parsing, Dart Model | 서버 응답을 Dart 객체로 변환하고 날짜, 금액, 통화, 반복 여부를 계산에 사용할 수 있도록 정리한다. |
| 보여 주기 | FutureBuilder, Flutter Widget | 로딩, 오류, 빈 상태, 데이터 표시의 네 가지 상태를 구분하여 현재 상황을 안내한다. |
| 가공·쓰기 | Form, Validation, POST, PATCH | 입력값을 검증하고 예정 항목을 등록하거나 수정한다. computeForecast를 통해 목표일과 고정 예시 환율을 반영하여 예상 잔액을 계산한다. |
| 공유 | Provider, ChangeNotifier | PlannerStore의 notifyListeners()를 통해 변경된 상태를 공유하고 관련 화면을 다시 표시한다. |

**데이터 흐름 예시**

사용자가 ② 예정 항목 등록 화면에서 월세 400,000원을 등록하면 입력값 검증 후 PlannerStore.addPayment()를 통해 로컬 서버에 POST 요청을 보낸다. 저장에 성공하면 응답으로 받은 항목을 공유 목록에 추가하고 관련 화면을 갱신한다. 이후 ③ 예정 항목 목록에서 동일한 월세를 450,000원으로 수정하면 PATCH 요청을 통해 기존 ID를 유지하면서 금액을 변경한다. 목표일 이내에 한 번 발생하는 지출이라는 조건에서 다른 항목이 동일하다면 예상 잔액은 50,000원 감소한다. 이를 통해 같은 항목을 여러 화면에서 다시 입력하지 않아도 변경 사항이 일관되게 반영되도록 했다.

### 화면과 파일

| 화면 | 파일 | 하는 일 | 읽기 / 쓰기 |
|---|---|---|---|
| ① 현금흐름 홈 | `lib/screens/a_list_screen.dart` | 표시 통화 선택, 통화별 잔액, 계산한 목표일 예상 잔액, 예정 항목 | GET + 외부 API |
| ② 예정 항목 등록 · 수정 | `lib/screens/d_register_screen.dart` | Form 검증, 다크패턴 예시 비교 | POST · PATCH |
| ③ 예정 항목 목록 | `lib/screens/b_detail_screen.dart` | 기간 필터, 전망 반영/제외, 연필 버튼으로 수정 | GET |
| ④ 목표일 전망 상세 | `lib/screens/e_forecast_screen.dart` | 현재→예상 분해, 반영/제외 이유, 목표일 변경 | GET |
| ⑤ 급여 지연 비교 | `lib/screens/c_delay_screen.dart` | 같은 규칙으로 정상/지연 두 전망 비교 | GET |

화면 이동은 모두 `Navigator.push`이며 `lib/routes.dart`에 모았다.

## 5. 검증 · 피드백 · 한계 · 다크패턴

### 검증 결과와 고찰

2026년 12월 23일 기준 저장소의 검증 기록은 다음과 같다. 커밋별 기록은 [docs/progress.md](docs/progress.md).

| 검증 항목 | 결과 |
|---|---|
| flutter analyze | 0 issues |
| flutter test | 23개 테스트 통과 |
| flutter build web | 빌드 성공 |
| 실기기 실행 | iPhone Chrome 기반 Flutter Web |
| 사용자 리뷰 | 3명, 개선 전 버전 기준 |
| 개선 후 사용자 재검증 | 미진행 |

처음에는 금융 정보의 정확성과 신뢰성을 높이기 위해 계산 과정과 적용 기준을 최대한 자세히 설명하는 것이 좋은 사용자 경험이라고 생각했다. 그러나 직접 앱을 사용하고 사용자 피드백을 검토하면서 정보의 양이 많아질수록 핵심 내용을 파악하기 어려워질 수 있다는 점을 깨달았다.

이에 따라 정보를 제공하는 방식뿐만 아니라 사용자가 어떤 순서로 화면을 탐색하고, 어떤 행동을 한 후 어떤 결과를 기대하는지에 더 집중하게 되었다. 특히 예상 잔액 카드를 누르면 바로 상세 화면으로 이동하고, 그래프를 통해 날짜별 내역을 탐색할 수 있도록 개선하는 과정에서 수업에서 배운 사용성 원칙과 Flutter의 위젯 및 상태 관리 기술이 어떻게 연결되는지 이해할 수 있었다.

향후에는 동일한 과업을 기준으로 개선 전후의 과업 완료 시간, 오류 발생 횟수 및 도움 요청 여부를 비교하여 개선 효과를 정량적으로 확인하고 싶다. 또한 사용자가 직접 지출 일정을 변경하고 여러 생활비 계획을 비교할 수 있는 시뮬레이션 기능으로 확장하고자 한다.

### 실기기 검증과 실행 환경

Windows 환경에서 Flutter Web을 중심으로 개발 및 빌드를 진행했으며, Vercel에 온라인 데모 버전을 배포하여 PC와 모바일 브라우저에서 별도의 설치 과정 없이 앱을 사용할 수 있도록 구성했다.

모바일 환경에서는 iPhone의 Chrome 브라우저에서 Flutter Web 버전을 실행했으며, 실제 기기에서의 실행 화면과 30초 데모 영상을 아래와 같이 남겼다.

온라인 데모에서는 여러 사용자가 독립적으로 기능을 체험할 수 있도록 등록 및 수정 결과를 각 브라우저의 메모리에 저장하며, 새로고침 시 초기 데이터로 돌아가도록 구성했다. 로컬 환경에서는 json-server를 이용하여 실제 POST 및 PATCH 요청과 데이터 저장을 검증했다.

개발 PC에는 Android SDK가 설치되어 있지 않아 Android 에뮬레이터 및 APK 설치를 통한 검증은 진행하지 못했다. 따라서 이번 실기기 시연은 모바일 브라우저 기반의 Flutter Web 실행이며, 네이티브 앱 설치와는 구분한다.

- 실기기 실행 화면: [iPhone Chrome 화면 캡처](docs/screenshots/final/iphone-home.png) (기기를 외부에서 찍은 사진이 아니라 iPhone에서 저장한 캡처)
- 30초 데모 영상: [iPhone 화면 녹화](docs/video/final/iphone-demo-30s.mp4) (1.3배속, 일부 구간 잘라냄). 두 자료는 제출 자료에도 따로 첨부한다.
- 홈 화면에 추가한 웹 앱: [설치 아이콘](docs/screenshots/final/iphone-installed-icon.png) · [아이콘에서 실행하는 영상](docs/video/final/iphone-install-demo.mp4) (약 25초, 빈 로딩 구간과 알림 구간을 잘라내고 다른 앱은 흐리게 처리). 네이티브 설치가 아니라 Flutter Web을 홈 화면에 추가한 것이다.
- 온라인 데모: https://mockserver-eight.vercel.app
- 실행 환경: Windows / Flutter Web / iPhone Chrome

### 사용자 리뷰 (3명)

서로 다른 생활환경과 금융 관리 습관을 가진 사용자 3명에게 개선 전 버전을 보여 주고 의견을 수집했다. 사용자 개인정보 보호를 위해 실명 대신 사용자 A, B, C로 구분했다. 기능의 유용성뿐만 아니라 정보의 가독성, 화면 간 이동 과정, 입력 오류 안내, 상호작용 및 사용 편의성을 중심으로 의견을 정리했다.

| 사용자 | 사용 환경 및 특성 | 긍정적 의견 | 개선이 필요한 부분 |
|---|---|---|---|
| 사용자 A | 한국 거주 22세 베트남 유학생 · KRW/VND | 두 통화의 생활비와 예정 수입을 함께 확인할 수 있음 | 첫 화면의 텍스트가 많고 카드와 그래프를 직접 눌러 상세 정보를 확인하고 싶음 |
| 사용자 B | 카페 운영 및 미국 주식 투자 · KRW/USD | 예정 수입과 지출을 한곳에서 관리할 수 있음 | 실제 사용 가능한 잔액과 환산 금액의 구분, 환율 적용 기준, 달러 소수점 입력 개선 필요 |
| 사용자 C | 해외 출장이 잦은 국제기구 직원 · 다중 통화 | 원래 통화의 금액을 유지하면서 내역을 확인할 수 있음 | 보유 금액과 예정 수입 및 선결제 비용의 구분, 가독성과 터치 영역의 명확성 개선 필요 |

사용자 의견을 종합한 결과, 금융 정보를 충분히 제공하는 것만큼 사용자가 필요한 정보를 빠르게 찾고 자신의 행동에 따른 결과를 쉽게 이해할 수 있도록 하는 것이 중요하다고 판단했다.

다크패턴: 세 사람 모두 금액·날짜를 넣는 데 집중하면 미리 체크된 반복을 지나칠 것 같다고 했다.

### 피드백 반영 결과와 우선순위

| 우선순위 | 개선 항목 | 반영 내용 | 적용 기술 | 결과 |
|---|---|---|---|---|
| P0 | Information Hierarchy | 핵심 금액을 강조하고 부가 설명을 선택적으로 펼칠 수 있도록 구성 | ExpansionTile, TextStyle | 반영 완료 |
| P0 | Interactive Cards | 예상 잔액 카드를 누르면 전망 상세 화면으로 이동 | InkWell, Navigator | 반영 완료 |
| P1 | Immediate Feedback | 저장 직후 예상 잔액의 이전 값과 변경된 값을 시각적으로 표시 | AnimatedSwitcher, AnimatedContainer | 반영 완료 |
| P1 | Interactive Chart | 그래프 막대를 선택하여 해당 날짜의 잔액과 관련 내역 확인 | Tooltip, showModalBottomSheet | 반영 완료 |
| 추가 | 다중 통화 표시 | 원래 통화, KRW, VND, USD 기준으로 표시 통화를 전환 | Provider, 고정 예시 환율(KRW·VND), 외부 환율 API(USD) | 반영 완료 |
| 추가 | 소수점 금액 입력 | 잘못된 금액으로 저장되는 문제를 방지하고 지원하지 않는 입력을 안내 | Form Validation | 부분 반영 |
| 추가 | 출장비 및 선결제 관리 | 별도의 정산 상태와 데이터 구조가 필요하여 추후 확장 | — | 보류 |
| 추가 | 오류가 난 입력 칸으로 바로 이동 | 저장을 눌렀을 때 첫 오류 칸이 보이도록 화면을 올림 (동작 줄이기 설정이면 즉시 이동) | validateGranularly, Scrollable.ensureVisible | 반영 완료 (`v2.0` 이후, `v2.1`) |
| 추가 | 실시간 환율의 전망 자동 반영 | 동일한 조건에서 계획을 비교할 수 있도록 고정 예시 환율 유지 | computeForecast | 미반영 |

개선 작업은 Nielsen의 사용성 원칙 중 시스템 상태의 가시성(Visibility of System Status), 사용자 통제와 자유(User Control and Freedom), 오류 예방(Error Prevention), 심미적이고 미니멀한 디자인(Aesthetic and Minimalist Design)을 중심으로 진행했다.

특히 사용자가 모든 설명을 읽어야 하는 부담을 줄이기 위해 점진적 공개(Progressive Disclosure) 방식을 적용하고, 카드와 그래프를 직접 선택하여 필요한 정보를 탐색할 수 있도록 개선했다. 애니메이션은 변경된 정보를 인식하도록 돕는 목적으로 사용했으며, 동작 줄이기(Reduce Motion) 설정을 고려했다.

현재 1차 개선 사항은 구현을 완료했으나, 개선 후 동일한 사용자를 대상으로 같은 과업을 다시 확인하는 검증은 아직 진행하지 않았다(사용자 C가 수정본을 보고 말한 환율 위치 의견은 통화 버튼에 반영했다). 따라서 실제 사용 시간 단축이나 만족도 향상 여부는 향후 추가 검증이 필요하다.

### 한계

코드에서 확인한 한계는 다음과 같다.

- 기준일을 2026-10-28로 고정했다. 오늘 날짜를 쓰면 시연 데이터 대부분이 과거가 된다.
- 전망은 고정 예시 환율(`demoAssumptions.krwPerUnit`)로 계산한다. 실제 환율·환전 수수료·변동 지출은 넣지 않는다.
- 금액은 정수만 받는다(USD 센트 단위 미지원). 소수점이나 12,50 같은 입력은 저장하지 않고 오류로 알려 준다.
- 매월 반복 항목을 수정하면 한 회차가 아니라 모든 회차가 함께 바뀐다(화면에 안내).
- 수정은 있지만 삭제(DELETE)는 없다.
- 저장 요청이 시간 초과되면 서버에 이미 저장됐을 수 있어, 다시 저장하기 전에 목록을 새로 불러오라고 안내한다(자동 중복 방지는 없음).

### 다크패턴: 미리 체크된 선택

선택한 다크패턴은 ‘미리 체크된 선택(Preselection)’이다. 금융 앱에서는 사용자가 금액과 날짜 입력에 집중하는 과정에서 미리 선택된 반복 설정을 확인하지 못할 수 있다. 일회성 지출이 반복 지출로 등록되면 이후의 예상 잔액과 생활비 계획에도 영향을 줄 수 있다는 점에서 이 유형을 선택했다.
| 구분 | 다크패턴 예시 | 정직한 설계 |
|---|---|---|
| 기본 설정 | 매월 반복이 미리 선택됨 | 기본적으로 선택되지 않음 |
| 정보 전달 | 중요 조건을 작고 흐리게 표시 | 반복 조건과 다음 예정일을 명확하게 안내 |
| 사용자 선택 | 사용자가 직접 해제해야 함 | 사용자가 필요에 따라 직접 선택 |
| 예상 결과 | 의도하지 않은 반복 지출 가능성 | 사용자의 의도에 맞는 일정 등록 |

비교 패널은 기본적으로 접힌 상태이며 실제 입력 화면과 독립적인 상태로 관리한다. 예시의 체크박스를 변경하더라도 실제 예정 항목이나 PlannerStore에 영향을 주지 않고 서버에 저장 요청을 보내지 않도록 구현했다.

앱에서는 ② 아래 "다크패턴 예시 보기"에서 볼 수 있고, 저장에 영향이 없다는 점은 위젯 테스트로 확인했다. 앱의 실제 입력 칸은 정직한 설계와 같다.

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

상태 시연: `--dart-define=DEMO_STATE=loading` · `error` · `empty` · `rate-error`(USD 환율만 실패).
확인 3종: `flutter analyze && flutter test && flutter build web` (테스트는 가짜 API를 써서 서버 없이 실행).

## 7. 출처 · AI 사용 기록

- AI 규칙: [AGENTS.md](AGENTS.md). 기말 AI 기록: [docs/기말-prompt-log.md](docs/기말-prompt-log.md), 커밋 마지막 줄 `AI: 도구 / 받아들임 / 고침 / 버림`, 그 줄이 빠진 커밋의 보충: [docs/progress.md](docs/progress.md).
- 참고 환율: [ExchangeRate-API 공개 엔드포인트](https://www.exchangerate-api.com/docs/free) (open.er-api.com). 응답 원문은 저장소에 넣지 않는다.
- 비교 대상 앱 리뷰: [docs/wallet-review-notes.md](docs/wallet-review-notes.md) (중간고사 수집, 2026-10-28).
- 글꼴: Noto Sans KR (`assets/fonts/NotoSansKR-VF.ttf`), SIL Open Font License 1.1 (`assets/fonts/OFL.txt`).
- 자산: mascot 이미지(`assets/mascot/finaci-explaining.png`) — 아래 "마스코트 자산".
- 중간고사 자료(설계 원칙, 발표 대본, 자가평가): `docs/디자인가이드.md`, `docs/원칙카드.md`, `docs/발표대본.md`, `docs/자가평가.md`.

### 마스코트 자산

마스코트 이미지(assets/mascot/finaci-explaining.png)는 중간 프로젝트에서 생성형 AI 이미지 제작 도구를 활용하여 직접 생성한 시각 자산이다. 금융 서비스에서 느낄 수 있는 딱딱한 인상을 완화하고 사용자가 복잡한 금융 정보를 보다 친근하게 받아들일 수 있도록 돕는 것을 디자인 목표로 설정했다.

기말 프로젝트에서는 중간 프로젝트에서 형성한 finaci의 브랜드 아이덴티티와 시각적 일관성을 유지하기 위해 기존 마스코트를 재사용했다. 수업에서 배운 일관성과 표준(Consistency and Standards), 미니멀한 디자인(Aesthetic and Minimalist Design) 원칙을 고려하여 마스코트가 핵심 금융 정보보다 과도하게 강조되지 않도록 하는 것을 디자인 기준으로 삼았다.

앱의 ① 홈(‘무엇이 전망에 들어가나요?’ 카드)과 가상 스토어 페이지에 마스코트가 AI 생성물임을 표시했다.

이미지 생성 과정에는 생성형 AI를 활용했으며, 서비스 콘셉트 설정, 이미지 활용 목적, 최종 이미지 선택 및 화면 구성에 대한 판단은 작성자가 담당했다.

### AI 도구별 사용 기록

| AI 도구 | 활용 목적 | 받아들임 | 고침 | 버림 |
|---|---|---|---|---|
| ChatGPT | 문제 정의, UX 설계, 요구사항 분석, 문서 작성 보조 | 사용자 여정 기반 문제 정의 및 UI/UX 개선 방향 | 실제 구현 범위와 수업 요구사항에 맞게 기획 및 문서 조정 | 별도의 폐기 기록 없음 |
| Claude Code | Flutter 구현, Provider 상태 관리, API 연동, 테스트 및 디버깅, 화면 캡처·데모 녹화·발표 자료 초안 | 공유 상태 관리, POST·PATCH 구현, 테스트 구조 | 독립 리뷰를 반영한 금액 검증, 반복 수정 안내, PATCH 응답 확인 | 제출 전 불필요한 대규모 구조 변경 |
| Codex | 독립적인 코드 리뷰 및 구현 결과 검토 | 소수점 입력 오류 발견, 비동기 처리 안전성 검토, 테스트 보완 제안 | 기존 구조와 구현 환경을 고려하여 수정 범위 조정 | POST 자동 중복 방지 구조의 전면적인 변경은 보류 |
| 생성형 이미지 AI | 마스코트 이미지 제작 | 서비스 콘셉트에 적합한 이미지 활용 | 기존 UI와 브랜드 일관성을 고려한 활용 방식 결정 | 별도의 폐기 기록 없음 |

### AI 협업 과정과 Human-in-the-Loop

이번 프로젝트에서는 W13 수업에서 다룬 Human-in-the-Loop의 개념을 참고하여 구현과 검토 역할을 구분했다. Claude Code는 구현과 테스트를 담당하는 Driver 역할로, Codex는 독립적인 코드 검토를 수행하는 Navigator 및 Judge 역할로 활용했다. ChatGPT는 요구사항 분석, 사용자 경험 설계, 개선 방향 검토 및 문서 작성에 활용했으며, 최종적인 기능 범위와 제안의 수용 여부는 작성자가 판단했다.

대표적인 사례는 금액 입력 과정에서 발생한 오류이다. 기존 코드에서는 12.50을 입력하면 소수점이 제거되어 1250으로 처리될 가능성이 있었다. 독립적인 코드 리뷰를 통해 이 문제를 발견하고 지원하지 않는 입력 형식을 명확하게 차단하도록 수정한 후 관련 테스트를 추가했다(d386db9).

또한 실제 환율을 전망 계산에 적용하는 방안도 검토했지만, 급여일 변경에 따른 효과와 환율 변동에 따른 효과를 구분하기 어렵다고 판단했다. 이에 따라 전망 계산에는 고정 예시 환율을 유지하고 외부 환율 API는 USD 표시 전환에 활용했다.

이번 경험을 통해 자동 테스트가 통과하더라도 검증 기준 자체가 충분하지 않으면 실제 사용 과정에서 문제가 발생할 수 있다는 점을 배웠다. AI가 제안한 내용을 그대로 적용하기보다 사용자에게 미치는 영향과 기술적 제약, 기존 코드와의 호환성을 검토하고 직접 의사결정을 내리는 과정이 중요하다는 것을 경험했다.
