# Current Phase

Phase 4 — Hook and Reel (다음 작업)

# Current Goal

후킹/릴링 최소 구현:
1. Fishing에 Hook/ReelHold 리모트 추가 (RemoteManifest 선언)
2. 입질(Biting) 창 안에 PrimaryAction 입력 → 서버 검증 후 Hooked (창 밖이면 Escaped)
3. Hooked 물고기: 물리 전환 없이 서버 CFrame 이동으로 도망 벡터 + 릴 입력 시 플레이어 쪽 견인
4. Tension 0~100 계산 (물고기 반대 방향 이동 시 증가, 릴 중지 시 감소, 100 초과 시 라인 끊김=Escaped)
5. 물고기가 물가(존 경계)에 도달하면 Landed 상태 (착지 물리는 Phase 5)

주의: 입질 대기(LongEel MaxWait 11s)와 부유 타임아웃 15s가 겹칠 수 있음 — 타임아웃을 입질 예약과 연동해 조정할 것.

검증: 입질 창 내 후킹 성공/창 밖 실패, 텐션 증감, 라인 끊김, 물가 도달 Landed, 에러 0.

# Blockers

None

# 완료된 Phase

- Phase 0 — Architecture (2026-08-27 검증·푸시)
- Phase 1 — Movement + First Person + Input (2026-08-27 검증·푸시)
- Phase 2 — Fishing Casting (2026-08-27 검증·푸시)
- Phase 3 — Fish AI (2026-08-27 검증·푸시)

# 인수인계 노트

- `src/` 경로는 Studio DataModel과 1:1 대응. Studio 반영은 Roblox Studio MCP 사용.
- 개발 환경 제약(렌더링 없음, PlayerModule 부재, 합성 입력 미전달)과 대응책은 TESTS.md 하단 참조.
- 입력은 InputController만 사용. 테스트는 PlayerScripts.DebugInputBridge로 주입.
- 낚시 세션 상태(FishingService)와 물고기 상태(FishService)는 각자가 단일 진실이며 Notify API로만 연동.
- 물고기는 Workspace.Fish 아래 Anchored 파트, 어트리뷰트 FishId/SpeciesId/State.
- 테스트 수역: Workspace.FishingZones.TestPond (수면 y=2, FishPopulation=8).
