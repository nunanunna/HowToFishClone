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
