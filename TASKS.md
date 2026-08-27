# Current Phase

Phase 15 — Polish and optimization (다음 작업)

Phase 13(멀티플레이 하드닝)은 이 환경에서 멀티클라이언트를 띄울 수 없어 핵심 검증을 할 수 없다.
TESTS.md에 NOT TESTED로 모아둔 동시성·세션 항목이 Phase 13의 체크리스트이며,
실기기 멀티 테스트에서 한 번에 확인한다.

# Current Goal

폴리시와 최적화. 스펙 §41~44.

1. 성능: 물고기 40마리 동시 퍼덕임에서 프레임 확인 (지금은 8마리만 검증됨).
   FishService의 퍼덕임 임펄스·클램프가 개수에 따라 어떻게 변하는지 실측할 것.
2. 남은 미검증 항목 해소 — TESTS.md에서 `NOT TESTED`를 검색해 목록을 뽑을 것. 특히:
   - 벽 뒤 공격/구매/판매 차단 (테스트 맵에 가림막이 없어 미검증)
   - 실물 마우스·키보드 입력, 모바일 터치 UI
3. 게임 필: 낚싯대 휘두름·릴링 피드백, 착지·타격 임팩트, 사운드 훅 위치 확보.
4. 정리: 임시 디버그 로그 수준 점검(GameConfig.Debug.LogLevel), 미사용 코드 제거.

주의:
- 스코프 크립 금지. 새 시스템(펫·트레이딩·일일 퀘스트 등)은 BACKLOG.md로.
- **발행 후 즉시 확인할 것**: 이 place가 발행되면 DataStore가 실제로 동작하는지 먼저 검증한다.
  현재는 PlaceId=0으로 인메모리 폴백이며, 그 사실이 TESTS.md Phase 14에 NOT TESTED로 기록돼 있다.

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
- Phase 14 — Data Persistence (Phase 13보다 먼저: 멀티 검증이 이 환경에서 불가)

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
- **저장 항목이 생기면 PlayerDataService를 수정하지 말고 섹션을 등록**한다:
  `PlayerDataService.RegisterSection(name, { Default, Serialize, Apply })`.
  값이 바뀌는 지점(publish 경로)에서 `MarkDirty(player)`를 부를 것.
  Apply는 **완료·소유 플래그를 먼저 복원**해야 한다. 그러지 않으면 로드 직후의 진행 이벤트가
  이미 끝난 것을 다시 완료시켜 보상을 두 번 준다 (Phase 14에서 보스 무한 보상으로 실제 발현).
- **복원은 이벤트를 다시 발화시킨다.** 복원 시 발화하는 Signal의 구독자는 "이미 한 일인지"를
  반드시 확인해야 한다. BossService가 `HasDefeated`로 생성과 보상을 각각 막는 방식이 본보기다.
- 데이터 하네스 `ServerStorage.DebugDataBridge`: Save / Reload / Dump / DumpJson / Wipe /
  FailNext(n) / MakeOldVersion / Inject(json). 사용법은 TESTS.md 하단.
- Studio 사본과 로컬 파일의 일치는 코드 골격 체크섬(주석·비ASCII 제외)으로 대조할 수 있다.
  한글이 든 큰 편집은 multi_edit(JSON)보다 execute_luau로 `script.Source`를 치환하는 편이 안전하다.
