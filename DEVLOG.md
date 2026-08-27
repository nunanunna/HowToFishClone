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
