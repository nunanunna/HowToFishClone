# Current Phase

Phase 11 — Quests (다음 작업)

# Current Goal

범용 퀘스트 엔진과 MVP 퀘스트 3개. 스펙 §33은 "퀘스트마다 커스텀 스크립트를 만들지 말 것"을 명시한다.

1. `QuestDefinitions` — { Id, Type, Target, Amount, Reward }.
   Type은 최소 Catch / Sell / Defeat 세 가지 (스펙의 전체 목록은 Discover/Deliver/Explore/Trick/Boss까지)
2. Quest 리모트: QuestProgress (S→C), QuestCompleted (S→C)
3. QuestService — 진행도 저장, 조건 충족 시 보상 지급(Shells 또는 도구).
   **각 서비스가 QuestService를 호출하는 게 아니라, QuestService가 이벤트를 구독하는 구조로 만들 것.**
   그래야 퀘스트 종류가 늘어도 다른 서비스를 수정하지 않는다
4. 이를 위해 FishService/EconomyService에 이벤트(Signal)를 노출:
   FishCaught(player, speciesId), FishSold(player, speciesId, value), FishDefeated(player, speciesId)
5. HUD에 현재 목표 한 줄 (스펙 §39의 Current Objective)

MVP 퀘스트 3개 예시:
- FirstCatch: Tiny Fin 1마리 잡기 → 보상 20 Shells
- Fishmonger: 아무 물고기 5마리 팔기 → 보상 40 Shells
- Bruiser: 물고기 3마리 제압 → 보상 Paddle 업그레이드 또는 Shells

주의: 보상 지급도 "소비 먼저, 지급 나중" 원칙과 중복 지급 방지가 필요하다.
같은 퀘스트가 두 번 완료되지 않게 완료 플래그를 먼저 세울 것.

# Blockers

None

# 완료된 Phase

- Phase 0 — Architecture
- Phase 1 — Movement + First Person + Input
- Phase 2 — Fishing Casting
- Phase 3 — Fish AI
- Phase 4 — Hook and Reel
- Phase 4.5 — 최소 HUD
- Phase 5 — Landed fish physics
- Phase 6 — Grab and Throw
- Phase 7 — Loadout and Combat
- Phase 8 — Inventory
- Phase 9 — Sell and Economy
- Phase 10 — Equipment Shop

(전부 2026-08-27 검증·푸시. 상세는 DEVLOG.md)

**스펙 §50 수용 루트는 Buy Heavy Rod 단계까지 완주 확인됨** (TESTS.md 상단).
남은 것: 퀘스트 진행(Phase 11), 보스 해금·처치(Phase 12).

# 인수인계 노트

- `src/` 경로는 Studio DataModel과 1:1 대응. Studio 반영은 Roblox Studio MCP 사용.
- 개발 환경 제약과 테스트 하네스 사용법은 TESTS.md 하단 참조. 특히:
  (1) 브리지 입력 후 서버 상태를 기다릴 것,
  (2) exec VM에서 서비스 모듈을 require해 상태를 조회하지 말 것,
  (3) 자원이 필요한 검증은 실제로 플레이해서 벌 것 (`_G` 헬퍼로 루프를 만들면 편하다).
- **인스턴스로 만들지 말 것**: UI는 UIController가, 월드 배치물은 WorldDefinitions+WorldService가
  코드로 만든다. .rbxl은 git에 없으므로 인스턴스로 두면 저장소에서 재현되지 않는다.
- **좌클릭 라우팅 규칙** — 우선순위대로: 운반 중이면 던지기 → 낚싯대면 낚시 → 그 외 무기면 공격.
- 서비스 경계: 세션=FishingService, 물고기 상태·소유권=FishService(단일 진실),
  운반=CarryService, 공격=CombatService, 소유·장착=LoadoutService, 가방=InventoryService,
  통화·판매·구매=EconomyService, 월드 배치=WorldService.
  물고기의 생성·파괴는 오직 FishService만 한다.
- **가치가 오가는 경로는 항상 "소비 먼저, 지급 나중"**: 판매(TakeSlot→현금),
  회수(fishes 제거→파트 파괴), 구매(차감→Grant, 실패 시 롤백).
- **조준 완화 원칙**: 퍼덕이는 작은 물고기에 정밀 조준을 요구하지 않는다.
- 조작: WASD / 마우스 / 좌클릭(상황별) / E 잡기·놓기 / F 가방 / R 판매 / G 구매 / 1~5 장착.
