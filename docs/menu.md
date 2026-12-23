# menu.md — 고른 확장 · 이유 · 뺀 것

> 필수 요소 외에 무엇을 더했고, 무엇을 일부러 뺐는지 적는다.
> "어디에" 칸은 현재 코드에서 확인한 사실이다. "이유" 칸의 `TODO(작성자)`는 작성자가 직접 채운다.

## 고른 확장
| 확장 | 이유 (어떤 문제 · 근거와 연결되나) | 어디에 (파일 · 화면) |
|---|---|---|
| 다중 통화(KRW·VND·USD·EUR·JPY) 입력, 고정 예시 환율로 KRW 환산 | TODO(작성자) — 참고: `docs/기말설계.md` 문제·persona(다중 통화 유학생) | `lib/forecast.dart` `toKrw`, `mock_server/db.json` `demoAssumptions.krwPerUnit`, ② 통화 선택 |
| 외부 공개 API 참고 환율 (open.er-api.com, 키 없음) — 전망 계산에는 넣지 않음 | TODO(작성자) | `lib/api.dart` `fetchReferenceRates`, ④ 참고 환율 카드 |
| 목표일 전망 계산 (기준일 다음 날 ~ 목표일 수입·지출) | TODO(작성자) — 참고: `docs/사용자여정.md` 최저점 | `lib/forecast.dart` `computeForecast`, ①·④ |
| 급여 지연 비교 (같은 데이터, 지연 일수만 바꿔 비교) | TODO(작성자) | `lib/screens/c_delay_screen.dart` (⑤) |
| 매월 반복 + 종료일 | TODO(작성자) | ② `SwitchListTile`, `lib/forecast.dart` `occurrencesOf` |
| 예정 항목 수정 (PATCH) | TODO(작성자) | ③ 연필 버튼 → ② 수정 모드, `lib/api.dart` `updatePlannedPayment` |

## 뺀 것
| 뺀 것 | 왜 뺐나 |
|---|---|
| 변동 지출 · 환율 변화 · 환전 수수료 · 미입력 항목 | 전망에서 제외한다고 화면과 `lib/forecast.dart` 주석에 적어 둠. 이유: TODO(작성자) |
| 실시간 환율을 전망 계산에 쓰기 | 같은 데이터면 같은 결과가 나와야 시연·채점이 재현됨(고정 예시 환율 사용). 보충: TODO(작성자) |
| 더보기 메뉴(설정·계좌 관리) | `lib/routes.dart`에서 "이번 기말 범위에 넣지 않았어요" 안내만 표시. 이유: TODO(작성자) |
| 실제 은행·결제 연결, 로그인, Firebase | 기말 가이드가 json-server(또는 자체 서버)를 쓰고 Firebase는 쓰지 않도록 함. 보충: TODO(작성자) |
| 예정 항목 삭제(DELETE) | TODO(작성자) |

## 시작 템플릿에서 바꾼 것
이 저장소는 `hongsw/gai3008-final-starter`를 복사해 시작하지 않고, 중간고사 저장소(`c44c973`)를 이어서 키웠다.
- [x] 도메인: 장소(Place) 대신 예정 수입·지출(`plannedPayments`)
- [x] 서버 데이터: `mock_server/db.json` (중간고사 데이터 + `demoAssumptions`)
- [x] 화면 4 · 5: ④ 목표일 전망 상세, ⑤ 급여 지연 비교
- [x] 다크패턴 예시 유형: 미리 체크된 선택 (② `lib/screens/dark_pattern_demo.dart`)
- [ ] AI 기능 답변: 앱 안에 AI 기능은 넣지 않음. 이유: TODO(작성자)
