# Current Phase

Phase 3 — Fish AI (다음 작업)

# Current Goal

물고기 AI 최소 구현:
1. `Shared/Definitions/FishDefinitions` — MVP 4종 + Golden Tiny Fin (spec 데이터 형태 준수)
2. FishService (서버) — TestPond 수역 내 스폰, 고유 서버 ID, 상태머신(Swimming/Interested/Biting)
3. 스티어링 이동 (Wander + DepthPreference + Noise), 수역 밖 이탈 금지
4. 찌 근처 물고기 → Interested → Biting 전이 (입질 대기 시간 = FishTable의 MinWait/MaxWait)
5. LOD: 원거리 물고기는 위치만 갱신(Anchored), 물리 시뮬레이션 금지 (성능 예산 <40)

검증: 스폰 개수/수역 안 유지, 찌 캐스트 시 일정 시간 내 Biting 전이, 상태 로그, 에러 0.

# Blockers

None

# 완료된 Phase

- Phase 0 — Architecture (2026-08-27 검증·푸시)
- Phase 1 — Movement + First Person + Input (2026-08-27 검증·푸시)
- Phase 2 — Fishing Casting (2026-08-27 검증·푸시)

# 인수인계 노트

- `src/` 경로는 Studio DataModel과 1:1 대응. Studio 반영은 Roblox Studio MCP 사용.
- 개발 환경 제약(렌더링 없음, PlayerModule 부재, 합성 입력 미전달)과 대응책은 TESTS.md 하단 참조.
- 입력은 InputController만 사용: `GetAction(name)` / `GetMoveVector()` / `LookDelta`. 테스트는 PlayerScripts.DebugInputBridge.
- 새 Remote는 `Shared/Config/RemoteManifest.lua`에 선언 → 서버 Bootstrap이 생성.
- 낚시 상태는 서버 FishingService 세션이 단일 진실. 클라는 StateChanged 수신만.
- 테스트 수역: Workspace.FishingZones.TestPond (수면 y=2). 진짜 섬 지형은 아트 단계에서.
