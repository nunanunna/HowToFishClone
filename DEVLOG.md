# DEVLOG

## 2026-08-27 — 프로젝트 초기 조사

Inspected:
- Roblox Studio "Place1": 순정 Baseplate (Workspace: Camera/Baseplate/Terrain/SpawnLocation만 존재).
  ReplicatedStorage / ServerScriptService / ServerStorage / StarterGui / StarterPack / StarterPlayerScripts 전부 비어 있음.
- GitHub 원격 `nunanunna/HowToFishClone`: 존재하지만 빈 저장소 (ref 없음).
- 로컬 `C:\Users\SSAFY\HowToFishClone`: 빈 디렉토리였음.
- 기존 게임플레이 시스템 / RemoteEvent / UI / 개발 문서: 없음. 완전 신규 시작.
- 툴체인: Roblox Studio MCP 사용 가능, Rojo/gh CLI 미설치 → src/ 수동 미러링 + git CLI 직접 사용.

Decision:
- Phase 0 최소 작업 = 부트스트랩 골격 (Shared 구조 + Remotes 런타임 생성 + 2단계 서비스/컨트롤러 로더).

## 2026-08-27 — Phase 0: Architecture

Implemented:
- ReplicatedStorage/Shared/{Config, Types, Utils, Definitions} 폴더 구조
- Shared/Config/GameConfig — 버전·디버그 설정
- Shared/Config/RemoteManifest — Remote 선언부 (카테고리 6개, 아직 빈 목록)
- Shared/Utils/Log — 태그·레벨 기반 공용 로거
- ServerScriptService/Bootstrap (Script) — Remotes 런타임 생성 + Services 이름순 Init→Start 2단계 로더 (개별 실패 pcall 격리)
- StarterPlayerScripts/Bootstrap (LocalScript) — Remotes 대기 + Controllers 2단계 로더
- Workspace 조직 폴더: Map / FishingZones / Fish / NPCs / Interactables / Runtime

Verified (Studio Play 모드, 2026-08-27):
- 정적 검증: ModuleScript 3개 require OK, Script/LocalScript loadstring 문법 OK
- 서버 부트: "[Bootstrap.Server] Reel Havoc 서버 준비 완료 v0.1.0 — 서비스 0개" 출력, 에러 0
- 클라이언트 부트: "[Bootstrap.Client] Reel Havoc 클라이언트 준비 완료 v0.1.0 — 컨트롤러 0개" 출력, 에러 0
- 서버 데이터모델: Remotes 아래 6개 카테고리 폴더 전부 존재
- 클라이언트 데이터모델: Remotes 6개 카테고리 복제 확인, Controllers 폴더 PlayerScripts 복제 확인

Known Issues:
- 없음

Next:
- Phase 1 — CameraController(LockFirstPerson, FOV 80) + InputController 골격

## 2026-08-27 — Phase 1: Movement + First Person + Input

환경 조사에서 발견된 제약 (이후 모든 Phase에 적용):
- 이 Studio/MCP 세션은 뷰포트가 렌더링되지 않음 → RenderStepped 0회/초 (Heartbeat는 60회/초 정상)
- 기본 PlayerModule(카메라/컨트롤 스크립트)이 PlayerScripts에 주입되지 않음 → Player.CameraMode, 줌 속성 전부 무시됨, WASD 기본 이동도 없음
- user_mouse_input 타임아웃, user_keyboard_input 미전달 (엔진에는 도달 안 함) → 합성 입력 불가
- Humanoid:Move()는 정상 작동 (물리 파이프라인은 건재)

Implemented:
- CameraController — 자체 1인칭 카메라 (Scriptable, Heartbeat 구동, 눈높이 1.5, pitch ±80도 클램프, FOV 80, 캐릭터 로컬 숨김, AutoRotate 해제 후 yaw 소유)
- MovementController — InputController.GetMoveVector() → 카메라 yaw 기준 Humanoid:Move, Jump 액션 → Humanoid.Jump
- InputController 확장 — 액션(Primary/Secondary/Interact/Jump) + 이동 벡터(WASD) + LookDelta 시그널로 모든 입력 일원화
- DebugInputBridge — Debug.Enabled일 때 PlayerScripts에 BindableEvent 생성, exec VM에서 추상 입력 주입 가능 (실입력과 동일한 dispatch 경로 → 입력 계층 자체가 테스트됨)
- Shared/Utils/Signal — 경량 시그널
- GameConfig.Camera — FOV 80 / SprintFOV 86 / MouseSensitivityRadPerPixel 0.0045

Verified (Play 모드, DebugInputBridge 사용, 2026-08-27):
- 1인칭: 카메라 눈 위치 오차 0.000, FOV 80, Scriptable 유지
- 시점: +349px 델타 → 정확히 90.0도 회전, 몸통 정렬도 1.000
- 이동: 전진 1초 12.6스터드, 카메라 전방 정렬도 1.000 (회전 후에도 1.000)
- 점프: 7.3스터드 상승
- 액션 로그: Interact/Jump Began·Ended 정상
- 회귀: Phase 0 전 항목 PASS (Remotes 6개, 부트 에러 0)

Known Issues:
- 실물 장치 입력은 이 환경에서 검증 불가 (NOT TESTED) — 실기기 확인 필요. 코드 경로는 브리지와 동일 dispatch라 위험도 낮음.
- 카메라가 Heartbeat 구동이라 렌더링 환경에서 1프레임 지연 가능 — Phase 15에서 PreRender 전환 검토.

Next:
- Phase 2 — 캐스팅 (RodDefinitions, FishingService 상태머신, Bobber 물리, 서버 검증)

## 2026-08-27 — Phase 2: Fishing Casting

Implemented:
- Shared/Definitions/RodDefinitions — Basic Rod (Forward 80, Vertical 40, MaxCharge 1.2s, 쿨다운 1s, 라인 150)
- RemoteManifest.Fishing — ChargeStart / CastRelease / StateChanged
- FishingService (서버) — 세션별 상태머신(Idle→Charging→BobberFlying→BobberFloating),
  차지 시간 서버 계측(클라 파워값 불신), 방향 인자 검증(타입/NaN/영벡터), 캐스트 쿨다운,
  찌 서버 소유(SetNetworkOwner nil), FishingZones AABB 수역 판정 + 수면 부유,
  부유 15초 타임아웃/킬플레인/최대 라인 거리 회수, PlayerRemoving 정리
- FishingController (클라) — PrimaryAction 홀드→ChargeStart, 릴리스→CastRelease(카메라 방향), 상태 로그
- Workspace.FishingZones.TestPond — 테스트 수역 (120×6×80, 수면 y=2, 스폰 남쪽)

Fixed during verification:
- ChargeStart가 쿨다운 검사 전에 찌를 회수해 "쿨다운 중 재차지 시도가 찌만 날리는" 사고 →
  쿨다운 검사를 최우선으로 이동 (수정 후 재검증 PASS)
- Studio측 FishingController 로그 문자열 오타(냚시→낚시)

Verified (Play 모드, 2026-08-27):
- 풀 캐스트 경로 2회: 조준(브리지 Look) → 차지 → 릴리스 → 비행 → 착수 (찌 위치 y=2.00 정확)
- 상태 전이 서버/클라 로그 일치, 런타임 에러 0
- 악용 거부: CastRelease 스팸, 문자열/영벡터/NaN/nil 인자, ChargeStart 연타 — 찌 중복 생성 0
- 부유 타임아웃 15초 회수 확인
- 회귀: Phase 0 (Remotes 6+3), Phase 1 (눈 오차 0.000, 이동 8.1스터드) PASS

Known Issues:
- 라인 최대거리 회수는 사거리 문제로 미검증 (Phase 4에서)
- 낚싯대 시각 모델/뷰모델 없음 (의도적 — 게임필 우선, 아트는 후순위)

Next:
- Phase 3 — Fish AI (FishDefinitions, 서버 스폰/스티어링, 상태머신 Swimming/Interested/Biting)

## 2026-08-27 — Phase 3: Fish AI

Implemented:
- Shared/Definitions/FishDefinitions — MVP 5종 (TinyFin/Rockfish/BlueClaw/LongEel + GoldenTinyFin 희귀),
  spec 데이터 형태(BaseValue, SpawnWeight, Bite MinWait/MaxWait, Movement, Fishing, Physics, Appearance)
- FishService (서버) — 존 어트리뷰트(FishPopulation) 기반 스폰, GUID FishId,
  상태머신 Swimming(랜덤워크 스티어링+깊이 선호+경계 선회)/Interested(찌 접근 1.6배속)/Biting(0.4~1.2초 창),
  찌별 입질 예약(가중치 후보 선택 + 종별 MinWait~MaxWait), 도주 후 5초 재입질 쿨다운
- FishingService 연동 API — GetFloatingBobbers / NotifyBiteStart / NotifyBiteEnd, 세션에 "Biting" 상태 추가
- LOD: 물고기는 전부 Anchored + CFrame 갱신만 (물리 시뮬레이션 0마리, 성능 예산 <40 충족)

Verified (Play 모드, 2026-08-27):
- 스폰 8마리 전부 존 안, 3초 배회 후에도 존 이탈 0
- 캐스트 4초 만에 풀 사이클: 관심 → 접근 → 입질 시작(세션 Biting) → 창 만료 도주(세션 BobberFloating) → 재입질 → 15초 타임아웃 회수
- 입질 중 찌 회수 엣지: 물고기 Swimming 복귀, no-op NotifyBiteEnd 안전
- 서버·클라 상태 로그 완전 일치, 런타임 에러 0
- 회귀: Phase 0/1/2 PASS (부트, 캐스팅, 이동/카메라)

Known Issues:
- LongEel(MaxWait 11초) 선택 시 입질 전에 15초 부유 타임아웃과 겹칠 수 있음 — Phase 4에서 타임아웃/대기 밸런스 조정
- 물고기 시각은 단색 블록 플레이스홀더 (아트는 후순위)

Next:
- Phase 4 — Hook/Reel (입질 창 내 PrimaryAction=후킹, Hooked 상태, 릴링/텐션, 물고기 육지 끌어내기)
