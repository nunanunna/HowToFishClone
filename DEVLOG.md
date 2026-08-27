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

## 2026-08-27 — Phase 4: Hook and Reel

Implemented:
- Fishing 리모트 4종 추가: HookAttempt / ReelStart / ReelStop (C→S), TensionChanged (S→C)
- FishingService — Hooked 세션 상태, 후킹 판정(Biting 창 안에서만), 릴 입력, 텐션 0~100 누적·전송(0.1초 간격),
  100 도달 시 LineSnap 세션 정리, 사망(PlayerDown)·라인 초과·캐스트 실패(MissedWater) 자동 회수
- FishService — Hooked 몸싸움: 릴링 시 견인(REEL_SPEED × (1-ReelResistance)), 미릴링 시 도주(Speed × FightStrength),
  주기적 서지(릴 25% 감속 + 텐션 2.2배)로 밀당 리듬, 착지 판정(플레이어 7스터드 이내 또는 존 이탈) 후 지면 레이캐스트 배치
- 순환 require 회피: FishService가 FishingService에 핸들러 등록(SetHookHandler/SetFishReleaseHandler),
  역방향 통지는 IsReeling/AddTension/NotifyLanded/NotifyFishEscaped 공개 API로만
- FishingController — 상태별 입력 라우팅(Idle=캐스트 / Biting·Floating=후킹 / Hooked=릴링),
  누른 시점의 의도를 기억해 뗄 때 처리(서버 상태 통지 지연에도 차지·릴링이 끊기지 않음),
  후킹 성공 시 버튼을 계속 쥐고 있으면 자동으로 릴링 시작, 텐션 밴드 로그

Fixed during verification (테스트가 잡아낸 실제 버그 2건):
1. 육지에 떨어진 찌가 BobberFlying에 영원히 머물러 세션이 갇힘 → CAST_FLIGHT_TIMEOUT 6초 자동 회수(MissedWater)
2. Hooked 상태에서 릴을 놓으면 탈출 수단이 없어 세션이 영구히 갇힘 → HOOK_SLACK_LIMIT 12초 슬랙 누적 시
   물고기가 라인을 끊고 도주. 무한 갇힘을 막으면서 "포기하려면 릴을 놓고 기다린다"는 자연스러운 규칙도 됨
- 부수: 입질 대기 최댓값(LongEel 11초)과 겹치던 부유 타임아웃 15초 → 30초로 상향 (Phase 3 Known Issue 해소)

Verified (Play 모드, 2026-08-27):
- 풀 루프 3회 성공: 캐스트 → 입질 → 후킹 → 릴링 → 착지 (물 밖 지면 y=1.5, 플레이어 2.5스터드, 찌 회수)
- 텐션: 릴링 2초에 58 상승, 정지 1초에 21로 감소, Safe→Warning→Danger 밴드 전환 로그
- 라인 끊김: 릴링하며 후퇴 → 텐션 100 → LineSnap → 물고기 Swimming 복귀
- 슬랙 도주 12초, MissedWater 6초, PlayerDown 즉시 회수 전부 확인
- 악용: 리모트 32회 스팸 + 잘못된 인자(문자열/테이블) → 전부 무시, 에러 0
- 회귀: Phase 0~3 PASS (Remotes 6+7, 눈오차 0.000, 이동 8.1스터드, 물고기 8마리 존 유지)

Known Issues:
- 텐션 HUD 없음. 현재는 로그로만 확인 가능 — 사람이 실제로 플레이하려면 필수라 다음 작업 1순위.
- 물고기 시각은 단색 블록, 낚싯줄(Beam) 없음 (아트/연출 후순위)
- 라인 최대거리 전용 테스트 케이스 미작성 (후퇴 중 발동은 관측)

Next:
- Phase 4.5 — 최소 HUD (텐션 바 + 입질 프롬프트). 텐션은 게임 필의 핵심이라 Phase 5 전에 붙인다.
- Phase 5 — 착지 물고기 플로핑 물리

## 2026-08-27 — Phase 4.5: 최소 HUD

Implemented:
- UIController — GameUI를 코드로 생성한다. .rbxl은 버전 관리 대상이 아니라 인스턴스로 두면
  저장소에 남지 않기 때문. 구성: Reticle(1인칭 조준점), BitePrompt("!" + 스케일 펄스),
  Hint(상태별 한 줄), TensionBar(+Fill)
- 텐션 바: Hooked일 때만 표시, 서버가 0.1초 간격으로 보내는 값을 Heartbeat 보간으로 부드럽게 추종,
  Safe/Warning(50+)/Danger(80+) 색 전환, 세션 종료 시 숨김·리셋
- FishingController에 StateChanged/TensionChanged 시그널 추가 (모듈 스코프 생성이라 기동 순서 무관)
- ResetOnSpawn=false로 리스폰에도 HUD 유지
- Debug 모드일 때 GameUI에 DebugTension 어트리뷰트를 써서 렌더링 없는 환경에서도 값 검증 가능

Verified (Play 모드, 2026-08-27):
- HUD 트리 4요소 생성, 상태별 힌트 전환 전부 확인
- 입질 프롬프트 표시/숨김, 텐션 바 Fill 0 → 0.95, Safe→Warning→Danger 색 전환 전부 관측
- 리스폰 후 HUD 유지, 한글 문자열 무결성 확인
- 회귀: Phase 0(리모트 6+7), 1(눈오차 0.000, 이동 8.3), 3(물고기 8마리), 4(후킹→착지, 후킹→라인끊김) PASS
- 런타임 에러 0

Known Issues:
- 실제 화면 렌더링은 이 환경에서 확인 불가 (NOT TESTED). 레이아웃/가독성은 실기기 확인 필요.
- Cash/보유 아이템 표시는 Phase 8~9에서 인벤토리·경제와 함께 붙인다.
- 낚싯줄(Beam), 낚싯대 뷰모델 없음 (연출 후순위)

Next:
- Phase 5 — 착지 물고기 플로핑 물리

## 2026-08-27 — Phase 5: Landed Fish Physics

Implemented:
- beginFlopping — Landed 전이 시 물리 활성화. 정의된 Mass가 실제 물리 질량이 되도록 부피에서 밀도를 역산
  (Roblox 허용 범위 클램프). CanCollide/CanQuery 활성, 네트워크 소유권은 서버 고정(보상 물체, 스펙 §44)
- stepLanded — FlopIntervalMin~Max 주기로 임펄스(위 + 랜덤 수평 기울기) + 각임펄스,
  선/각속도 클램프, 킬플레인 이하 시 파괴

튜닝 과정 (측정 → 조정 → 재측정 3회):
1차: 이동 0.82스터드, 점프 0.27 — FlopPower를 그대로 delta-v로 쓰니 중력 대비 너무 작아 제자리 진동만 함.
     → FLOP_IMPULSE_SCALE 2.2 도입(종별 차이는 데이터가 그대로 유지), 마찰 0.6→0.3, 탄성 0.35→0.45
2차: 이동 10.7 / 점프 2.67로 개선. 그러나 각속도 46.4가 한계 25 초과.
     스핀 계수를 0.18→0.09로 절반 줄였는데 최대치는 오히려 57로 상승 →
     각속도의 주된 출처가 임펄스가 아니라 지면 충돌임을 확인.
3차: 근거 없이 낮았던 각속도 상한을 25→60으로 재설정. 클램프는 폭주 방지용이지 움직임 억제용이 아니라는
     원칙을 주석에 명시. 결과: 600프레임 중 초과 1프레임(0.17%)만 남음.

Verified (Play 모드, 2026-08-27):
- 2마리 연속 포획 후 동시 플로핑: 이동 8.6/13.6, 점프 1.41/2.28, 회전 171/178도
- 질량 정확도 (Rockfish 2.50, TinyFin 1.00), 서버 소유권 유지
- 맵 관통·킬플레인 도달 없음, 물리 물고기 2 / 예산 40, 나머지 Anchored 유지
- 회귀: Phase 0(리모트 6+7), 1(눈오차 0.000, 이동 8.1), 3(Swimming 6마리 전원 존 안),
  4(후킹→착지 2회), 4.5(HUD 정상) PASS, 런타임 에러 0

Known Issues:
- 각속도 클램프의 1프레임 지연 (원리적 한계, 관통·폭주로 이어지지 않음)
- 퍼덕이던 물고기가 수역 XZ 영역까지 굴러갈 수 있다. 지금은 아래가 Baseplate라 회수 가능하지만,
  실제 지형이 들어오면 물에 빠져 회수 불가가 될 수 있다 → Phase 6(잡기) 또는 아트 단계에서 재평가.
- 40마리 규모 동시 플로핑 성능 미검증 (Phase 8에서 월드 회수 로직이 생긴 뒤 재평가)
- 물고기 시각은 단색 블록 (아트 후순위)

Next:
- Phase 6 — Grab/Throw (AlignPosition/AlignOrientation으로 들고 던지기)
