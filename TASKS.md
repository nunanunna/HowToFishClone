# Current Phase

Phase 14 — Data persistence (다음 작업)

이유: Phase 13(멀티플레이 하드닝)은 이 환경에서 멀티클라이언트를 띄울 수 없어
핵심 검증을 할 수 없다. 저장을 먼저 붙이면 그 뒤 실기기 멀티 테스트에서
Phase 13 항목을 한 번에 확인할 수 있다. TESTS.md에 미검증으로 모아둔
동시성 시나리오 목록이 Phase 13의 체크리스트다.

# Current Goal

DataStore 영속화. 스펙 §45~46.

1. `PlayerDataService` — **DataStore 직접 호출은 이 서비스에서만** 한다 (스펙 §45)
2. 버전 스키마 + 마이그레이션:
   `{ Version = 1, Cash, Equipment(소유 도구), Fishdex, Quests, Regions, Stats }`
3. UpdateAsync + pcall + 재시도, autosave(주기), BindToClose
4. 세션 검증: 같은 플레이어가 두 서버에 동시 접속했을 때 덮어쓰기 방지
5. 기존 서비스 연동 — 각 서비스가 DataStore를 만지지 않고 PlayerDataService에
   Load/Save 콜백을 등록하는 구조로:
   - EconomyService: Cash
   - LoadoutService: 소유 도구 목록 + 장착
   - QuestService: 진행도·완료 플래그
   - BossService: 처치 플래그
   - InventoryService: 가방 내용 (FishRecord 배열)

주의:
- **중복 지급 방지가 저장에서도 필요하다**: 로드 직후 보상이 다시 지급되지 않도록
  완료 플래그를 먼저 복원할 것.
- 스펙 §46이 요구하는 것을 전부 넣을 것: pcall / retry / UpdateAsync / session validation /
  schema migration / autosave / BindToClose.
- Studio에서 DataStore를 쓰려면 게임 설정에서 Studio API 접근을 허용해야 한다.
  불가하면 인메모리 폴백을 두고 저장 로직 자체는 같은 경로를 타게 만들 것 (그리고 그 사실을 기록).

검증: 저장 후 재접속 시 복원, 마이그레이션(구 버전 데이터), 저장 실패 시 재시도,
BindToClose 동작, 로드 직후 퀘스트 보상 재지급 없음.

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
- Phase 11 — Quests
- Phase 12 — Boss: Shellback

(전부 2026-08-27 검증·푸시. 상세는 DEVLOG.md)

**스펙 §50 수용 루트 전 구간 완주 확인됨** (TESTS.md 상단):
Spawn → Rod → Cast → Bite → Hook → Reel → Land → Flop → Grab → Defeat → Store → Sell →
Cash → Buy Heavy Rod → 퀘스트 → 보스 해금 → Shellback 처치 → 보상.
즉 스펙 §49의 MVP 콘텐츠 범위와 §50의 완료 정의를 모두 충족한다.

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
- **이벤트 구독 구조**: 새 시스템이 "무슨 일이 일어났는지"만 필요하면, 기존 서비스를 호출하게 만들지 말고
  Signal을 구독하게 할 것. QuestService가 FishService.FishCaught / FishDefeated /
  EconomyService.FishSold를 구독하는 방식이 본보기다. 이벤트를 내는 쪽은 구독자를 몰라야 한다.
- **한글 이스케이프 주의**: Studio에 MCP로 반영할 때 \uXXXX 를 직접 쓰면 잘못된 음절이 들어갈 수 있다
  (Phase 11에서 퀘(U+D018)를 퀵(U+D035)으로 잘못 씀). 반영 후 script_read로 원문을 대조할 것.
- **공격 대상은 CombatService에 provider로 등록**한다 (FishService/BossService가 각자 등록).
  새 공격 대상이 생기면 CombatService를 수정하지 말고 등록만 추가할 것.
- **사거리는 파트 표면 기준**이다. 큰 대상은 중심까지 재면 근접 무기가 영원히 닿지 않는다.
- Debug 모드에서만 노출되는 테스트 브리지: PlayerScripts.DebugInputBridge(입력),
  ServerStorage.DebugBossBridge(보스 강제 생성/제거). 검증이 느린 경로에는 이런 하네스를 만들 것.
- 조작: WASD / 마우스 / 좌클릭(상황별) / E 잡기·놓기 / F 가방 / R 판매 / G 구매 / 1~5 장착.
