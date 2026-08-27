# Core Regression

상태 표기: `[x]` = 플레이테스트로 검증됨. 코드가 맞아 보인다는 이유로 체크하지 않는다.
마지막 전체 실행: 2026-08-27 (Phase 2)

## Phase 0 — Architecture

- [x] 서버 Bootstrap 실행, 에러 0
- [x] Remotes 폴더 + 6개 카테고리(Fishing/Combat/Inventory/Economy/Quest/Interaction) 생성 (서버·클라이언트 양쪽 확인)
- [x] 클라이언트 Bootstrap 실행, 에러 0
- [x] Services/Controllers 로더 정상 (컨트롤러 3개 기동 확인)

## Phase 1 — Movement + First Person + Input

- [x] 캐릭터 스폰
- [x] 1인칭 카메라: 눈 위치 오차 0.000, FOV 80, Scriptable 유지
- [x] 시점 회전: LookDelta +349px → 정확히 90.0도 회전, 몸통-카메라 정렬도 1.000
- [x] 카메라 기준 이동: 전진 정렬도 1.000 (회전 전/후 모두), 1초 12.6스터드
- [x] 점프: 최대 상승 7.3스터드
- [x] 액션 시그널 파이프라인: Interact/Jump Began·Ended dispatch 로그 확인
- [x] 로컬 캐릭터 숨김: 17/17 파트
- [ ] 실물 마우스/키보드 입력 — NOT TESTED (헤드리스 세션에서 합성 입력 미전달, 실기기/포커스된 Studio에서 확인 필요)

## Phase 2 — Casting

- [x] 캐스트 전체 경로: PrimaryAction 홀드(차지) → 릴리스 → 찌 스폰 → 포물선 비행 → 연못 착수(수면 y 정확히 고정)
- [x] 상태 머신: Idle → Charging → BobberFlying → BobberFloating 전이 로그 (서버·클라 양쪽)
- [x] 부유 타임아웃 15초 → 회수 → Idle
- [x] 재캐스트: 기존 찌 회수 후 새 찌 (동시 2개 불가)
- [x] 악용 — 차지 없이 CastRelease 스팸 ×5: 무시
- [x] 악용 — 잘못된 인자 (문자열/영벡터/NaN/nil): 전부 거부, 에러 0
- [x] 악용 — ChargeStart 연타 ×10: 단일 차지만 성립
- [x] 쿨다운: 캐스트 직후 ChargeStart는 찌 회수 없이 완전 거부 (수정 후 검증)
- [ ] 라인 최대거리(150) 초과 회수 — NOT TESTED (연못이 사거리 안, Phase 4 릴링에서 검증)
- [ ] 낚시 중 사망/퇴장 엣지 — NOT TESTED (Phase 13 멀티플레이 하드닝에서 일괄)

## 환경 제약 (테스트 시 주의)

- 이 MCP 세션은 뷰포트 렌더링이 없어 RenderStepped가 발화하지 않는다 → 프레임 로직은 Heartbeat 사용.
- 이 환경에는 기본 PlayerModule이 주입되지 않는다 → 이동/카메라를 자체 컨트롤러가 소유.
- user_mouse_input은 타임아웃, user_keyboard_input은 미전달 → 입력 테스트는 PlayerScripts.DebugInputBridge(BindableEvent) 사용:
  `bridge:Fire("Action", name, "Began"|"Ended")` / `bridge:Fire("Move", Vector3)` / `bridge:Fire("Look", Vector2)`
