# menu.md — 고른 확장 · 이유 · 뺀 것

> 필수 요소 외에 무엇을 더했고, 무엇을 일부러 뺐는지 적는다.
> "이유"는 `docs/goal.md`, `docs/기말설계.md`, `docs/기말-prompt-log.md`와 작성자의 결정 내용을 바탕으로 2026-12-23에 정리했다. "어디에"는 `f9671a3` 코드 기준이다.

## 고른 확장
| 확장 | 이유 (어떤 문제 · 근거와 연결되나) | 어디에 (파일 · 화면) |
|---|---|---|
| 다중 통화(KRW·VND·USD·EUR·JPY) 입력과 KRW 환산 | 대상 사용자가 여러 통화로 수입·지출을 관리한다(`goal.md` 1장). 통화를 넓히라는 교수님 의견을 반영했다. | `lib/forecast.dart` `toKrw`, `demoAssumptions.krwPerUnit`, ② 통화 선택 |
| 표시 통화 전환(원래·KRW·VND·USD) | 같은 금액을 사용자가 익숙한 통화로 보게 한다. 큰 환율 카드 대신 작은 버튼으로 두었다(사용자 의견 반영). | 상단 통화 버튼, `PlannerStore.money` |
| 외부 공개 API 환율(open.er-api.com, 키 없음) | 고정 값만으로는 지금의 환율을 알 수 없다. USD 표시에만 쓰고 전망 계산에는 넣지 않는다. | `lib/api.dart` `fetchReferenceRates`, `PlannerStore.loadUsdRate` |
| 목표일 전망 계산 | 중간 사용자 여정의 최저점: 예정 항목을 전망에 다시 입력해야 했다. | `lib/forecast.dart` `computeForecast`, ①·④ |
| 급여 지연 비교 | 예정 수입이 늦어질 때 목표일 잔액과 바뀐 근거를 비교한다(`goal.md` 화면 흐름 ⑤). | `lib/screens/c_delay_screen.dart` |
| 매월 반복 + 종료일 | 월세·급여처럼 반복되는 항목을 매번 다시 입력하지 않게 한다. | ② `SwitchListTile`, `lib/forecast.dart` `occurrencesOf` |
| 예정 항목 수정(PATCH) | 금액이 바뀌었을 때 새 항목을 더해 중복을 만들지 않고 같은 항목을 고친다. | ③ 연필 버튼 → ② 수정 모드, `updatePlannedPayment` |
| 사용자 의견 반영 UI | 글이 많고 눌러 볼 것이 적다는 의견. 핵심 금액 강조, 설명 접기, 카드·막대 누르기, 저장 전후 금액 안내. | ①·④, `ExpansionTile`, `InkWell`, `AnimatedSwitcher` |

## 뺀 것
| 뺀 것 | 왜 뺐나 |
|---|---|
| 변동 지출 · 환율 변화 · 환전 수수료 · 미입력 항목 | 전망은 사용자가 확인할 수 있는 등록 항목과 정해진 환율만 근거로 삼는다. 화면에도 제외 항목으로 적었다. |
| 실시간 환율을 전망 계산에 쓰기 | 같은 데이터면 같은 결과가 나와야 계획을 비교하고 시연을 재현할 수 있다. |
| 더보기 메뉴(설정·계좌 관리) | `goal.md`의 5화면 흐름에 없는 기능이라 안내만 표시한다. |
| 실제 은행·결제 연결, 로그인, Firebase | `goal.md`에서 은행 연동·송금을 제외했다. 기말 가이드는 json-server를 쓰고 Firebase는 쓰지 않는다. |
| 예정 항목 삭제(DELETE) | 5화면 흐름의 필수 과업(등록·확인·수정)이 아니어서 이번 범위에 넣지 않았다. 알려진 한계다. |

## 시작 템플릿에서 바꾼 것
이 저장소는 `hongsw/gai3008-final-starter`를 복사해 시작하지 않고, 중간고사 저장소(`c44c973`)를 이어서 키웠다.
- [x] 도메인: 장소(Place) 대신 예정 수입·지출(`plannedPayments`)
- [x] 서버 데이터: `mock_server/db.json` (중간고사 데이터 + `demoAssumptions`)
- [x] 화면 4 · 5: ④ 목표일 전망 상세, ⑤ 급여 지연 비교
- [x] 다크패턴 예시 유형: 미리 체크된 선택 (② `lib/screens/dark_pattern_demo.dart`)
- [ ] AI 기능 답변: 앱 안에 AI 기능은 넣지 않음. 이유: `goal.md`에서 AI 조언을 제외 범위로 정했고, 핵심 문제(재입력)와 관계가 적다
