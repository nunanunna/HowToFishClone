# Current Phase

Phase 1 — First-person movement and interaction (다음 작업)

# Current Goal

Phase 0 완료됨. 다음 최소 작업:
1. CameraController — LockFirstPerson 강제, FOV 80 적용
2. InputController — 중앙 입력 추상화 골격 (Mouse/Touch/Gamepad 대응 가능한 액션 바인딩 구조)
3. Play 모드에서 1인칭 고정 + FOV 확인, 에러 0

# Blockers

None

# Phase 0 Tests (완료)

- [x] Studio 폴더 구조 생성 (Shared, Services, Controllers, Workspace 조직 폴더)
- [x] 서버 Bootstrap이 Remotes 6개 카테고리 폴더 생성
- [x] 서버 Bootstrap 부트 메시지 출력, 에러 0
- [x] 클라이언트 Bootstrap 부트 메시지 출력, 에러 0

# 인수인계 노트

- `src/` 경로는 Studio DataModel과 1:1 대응. Studio 반영은 Roblox Studio MCP 사용.
- 서비스/컨트롤러는 ModuleScript로 만들어 Services/Controllers 폴더에 넣기만 하면 Bootstrap이 이름순 Init→Start로 기동한다.
- 새 Remote는 코드에서 직접 만들지 말고 `Shared/Config/RemoteManifest.lua`에 선언할 것.
