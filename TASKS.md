# Current Phase

Phase 6 — Grab and Throw (다음 작업)

# Current Goal

퍼덕이는 물고기를 집어 들고 던진다. 스펙 §21~22.

1. Interaction 리모트 추가 (RemoteManifest): GrabRequest / ReleaseRequest, ThrowCharge / ThrowRelease
2. 서버 검증: 거리, 시야, 물고기 상태(Landed만 잡기 가능), 이미 다른 플레이어가 들고 있지 않은지,
   물고기 ID 유효성. 한 물고기는 동시에 한 명만 소유 (중복 보상 원천 차단)
3. 잡기: 완전 Weld 금지. AlignPosition + AlignOrientation으로 손 앞에 끌어당겨
   "어설프게 흔들리는 물체를 들고 있는 느낌"을 남길 것 (스펙 §21이 명시)
4. 물고기 상태 Carried 추가. 플레이어 사망/퇴장/거리 초과 시 자동 해제
5. 던지기: PrimaryAction 홀드로 차지(서버 계측), 릴리스 시 임펄스. 상태 Thrown → 착지 후 다시 Landed

주의:
- 잡은 물고기의 네트워크 소유권을 플레이어에게 넘길지 서버 유지할지 판단 필요.
  보상 물체라 스펙 §44는 서버 권위 강화를 요구하지만, 서버 소유면 들었을 때 반응이 둔할 수 있다.
  먼저 서버 소유로 구현해 체감을 보고, 둔하면 소유권 이양 + 위치/속도 검증을 추가할 것.
- InputController에 Interact 액션(E)이 이미 있다. 잡기는 여기에 연결.

검증: 잡기/놓기/던지기 동작, 두 세션이 같은 물고기를 잡으려 할 때 하나만 성공,
사망·퇴장 시 해제, 리모트 스팸 거부, 던진 물고기가 다시 Landed로 복귀.

# Blockers

None

# 완료된 Phase

- Phase 0 — Architecture (2026-08-27 검증·푸시)
- Phase 1 — Movement + First Person + Input (2026-08-27 검증·푸시)
- Phase 2 — Fishing Casting (2026-08-27 검증·푸시)
- Phase 3 — Fish AI (2026-08-27 검증·푸시)
- Phase 4 — Hook and Reel (2026-08-27 검증·푸시)
- Phase 4.5 — 최소 HUD (2026-08-27 검증·푸시)
- Phase 5 — Landed fish physics (2026-08-27 검증·푸시)

# 인수인계 노트

- `src/` 경로는 Studio DataModel과 1:1 대응. Studio 반영은 Roblox Studio MCP 사용.
- 개발 환경 제약과 테스트 하네스 사용법은 TESTS.md 하단 참조. 특히 브리지 입력 후 서버 상태를 기다릴 것.
- UI는 인스턴스로 만들지 말고 UIController에서 코드로 생성할 것 (.rbxl은 git에 없음).
- 입력은 InputController만 사용. 낚시 입력은 상태별로 의미가 다르다
  (Idle=캐스트 / Biting·Floating=후킹 / Hooked=릴링). Phase 6에서 Carried 상태 분기가 추가된다.
- 세션 상태는 FishingService, 물고기 상태는 FishService가 각각 단일 진실.
  두 서비스는 핸들러 등록 + 공개 Notify API로만 연결한다 (순환 require 금지).
- 물고기는 Workspace.Fish 아래 파트, 어트리뷰트 FishId/SpeciesId/State.
  Landed 물고기는 물리 활성 상태로 퍼덕이며, 네트워크 소유권은 서버가 쥐고 있다.
- 물리 튜닝 상수는 FishService 상단에 모여 있고 각각 근거가 주석에 있다. 만지기 전에 읽을 것.
- 테스트 수역: Workspace.FishingZones.TestPond (수면 y=2, FishPopulation=8).
