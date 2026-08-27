# Current Phase

Phase 2 — Fishing casting (다음 작업)

# Current Goal

캐스팅 버티컬 슬라이스 최소 구현:
1. `Shared/Definitions/RodDefinitions` — Basic Rod 데이터 (CastPower 등)
2. Workspace.FishingZones에 테스트 수역(TestPond) 배치
3. 서버 FishingService — 상태머신(Idle→Charging→Casting→WaitingBite), 차지 시간은 서버가 계측, 쿨다운/상태/방향 검증
4. 클라이언트 FishingController — PrimaryAction 홀드=차지, 릴리스=캐스트 요청
5. 찌(Bobber) 서버 물리 스폰 → 포물선 비행 → 수역 진입 시 부유

검증: DebugInputBridge로 PrimaryAction 홀드/릴리스 → 찌 스폰·비행·착수 확인, 상태 전이 로그, 에러 0.

# Blockers

None

# 완료된 Phase

- Phase 0 — Architecture (2026-08-27 검증)
- Phase 1 — Movement + First Person + Input (2026-08-27 검증)

# 인수인계 노트

- `src/` 경로는 Studio DataModel과 1:1 대응. Studio 반영은 Roblox Studio MCP 사용.
- 이 개발 환경 제약(렌더링 없음, PlayerModule 부재, 합성 입력 미전달)과 대응책은 TESTS.md 하단 참조.
- 입력은 반드시 InputController를 통해서만: 액션은 `GetAction(name)`, 이동은 `GetMoveVector()`, 시점은 `LookDelta`.
- 새 Remote는 `Shared/Config/RemoteManifest.lua`에 선언하면 서버 Bootstrap이 생성한다.
