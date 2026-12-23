# progress.md — 커밋마다 한 줄 진행 기록

> 형식: `날짜 · 커밋 요약 · 확인한 것(analyze/test/build) · 다음 할 일`
> "확인" 칸에는 실제로 실행해 결과를 본 것만 적는다. 당시 기록이 없으면 "기록 없음"이라고 쓴다.

| 날짜 | 커밋 | 한 일 | 확인 | 다음 |
|---|---|---|---|---|
| 10/29 | `c44c973` | 중간고사 최종본 (GitHub `main`) | — (중간고사 기준선) | 기말 v2 시작 |
| 12/07 | `928b0a7` | json-server id를 문자열·숫자 모두 받도록 `lib/models.dart` 수정 | 기록 없음 | v2 기능 |
| 12/07 | `25e9e44` | v2: Provider(PlannerStore), ② 등록 Form + POST, 전망 계산 | 기록 없음 | 문서 |
| 12/07 | `acc6996` | 기말 설계·요구사항표·AI 기록·제출 체크리스트 문서 | 12/23 다시 실행: analyze ✓ test 11/11 ✓ build web ✓ | 다크패턴, PATCH |
| 12/23 | `d1db18b` | ② 다크패턴 예시(미리 체크된 선택) + 정직한 버전 비교, 위젯 테스트. **작업 중이던 PATCH 일부(api·store·routes·③)가 함께 커밋됨** | 이 커밋 단독으로는 빌드 안 됨: `lib/routes.dart`가 아직 없는 `RegisterScreen(initial:)`을 사용 | PATCH 마무리 |
| 12/23 | `0f6e638` | ② 수정 모드 완성 (PATCH), 테스트 3개 | analyze ✓ test 15/15 ✓ build web ✓ · 임시 json-server(시드 복사본)에 실제 PATCH 200, 없는 id 404 | 애니메이션 주석, menu/progress |
| 12/23 | `c2362a3` | ④ 애니메이션 "왜 움직이나" 주석, `docs/menu.md`·`docs/progress.md` | analyze ✓ test 15/15 ✓ build web ✓ | 작성자 칸 채우기 |
| 12/23 | `6c56d95` | README를 기말 가이드 7개 항목으로 재구성, 실명·학번 제거 | 문서만 변경 (코드 확인은 `c2362a3`와 같음) | 리뷰 반영 |
| 12/23 | `d386db9` | Codex 리뷰 반영: 소수점 금액이 큰 금액으로 바뀌던 문제 차단, 저장 실패 시 `mounted` 확인, 반복 항목 수정 범위 안내, 목록 밖 통화·분류 유지, PATCH 응답 id 확인, 반복 해제 시 `endDate: null`, 테스트 보강(가짜 PATCH를 병합·404로) | analyze ✓ test 18/18 ✓ build web ✓ | 작성자 TODO, 실기기·리뷰 |
| 12/23 | `47f3aa8` | README에 Vercel 읽기 전용 데모 링크와 문제 정의 추가 | 문서만 변경 | 사용자 의견 반영 |
| 12/23 | `1290e7f` | 사용자 테스트 3명 의견 반영 UI 개선, 표시 통화 선택, 필터 글꼴 수정, 캡처·영상·발표 자료·스토어 이미지 | analyze ✓ test 22/22 ✓ build web ✓ | 휴대폰 확인, 6분 영상, 포트폴리오 |
| 12/23 | `aab859a` | USD 표시가 외부 API 환율 대신 고정 예시 1300을 쓰던 문제 수정, iPhone 화면 녹화 30초와 실기기 슬라이드 추가 | analyze ✓ test 22/22 ✓ build web ✓ | 6분 영상, 포트폴리오 |
| 12/23 | `f9671a3` | README 기말 항목 작성, 발표 자료 재디자인. 이 커밋에 `v2.0` 태그 | analyze ✓ test 22/22 ✓ (12/23 다시 실행) | 6분 영상, 제출 |

## AI 기록 보충 (커밋 메시지에 `AI:` 줄이 빠진 커밋)
기말 규칙은 커밋 마지막 줄에 `AI: 도구 / 받아들임 / 고침 / 버림`을 쓰는 것이다. 아래 커밋은 그 줄이 없다.
규칙상 `--amend`·`rebase`로 고치지 않고 여기에 사실대로 보충한다.

| 커밋 | 실제 AI 사용 | 받아들임 / 고침 / 버림 |
|---|---|---|
| `928b0a7` | `lib/models.dart` 수정은 작성자. 커밋은 Claude Code가 만듦(`Co-Authored-By` 줄) | AI: Claude Code(커밋) / 받아들임: 해당 없음(작성자 수정을 그대로 커밋) / 고침: 없음 / 버림: 없음 |
| `25e9e44` | 코드 작성: Claude Code (`docs/기말-prompt-log.md` F005~F008) | AI: Claude Code / 받아들임: Provider, 등록 Form·POST, 전망 계산, 테스트 / 고침: 테스트가 찾은 목록 강조 행 경고(F008) / 버림: 오늘 날짜를 기준일로 쓰는 안(F006) |
| `acc6996` | 문서 초안: Claude Code | AI: Claude Code / 받아들임: 설계·AI 기록·체크리스트 초안 / 고침: 당시 기록 없음 / 버림: 당시 기록 없음 |
| `d1db18b` | 코드 작성: Claude Code. 커밋 메시지 본문은 있으나 마지막 `AI:` 줄이 빠짐 | AI: Claude Code / 받아들임: 비교 패널 구조, 위젯 테스트 / 고침: 다음 커밋(`0f6e638`)에서 빌드 오류 마무리 / 버림: 당시 기록 없음 |

위 보충은 2026-12-23에 커밋 기록과 `docs/기말-prompt-log.md`를 근거로 정리했다.
