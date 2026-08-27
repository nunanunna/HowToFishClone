--!strict
-- ReplicatedStorage.Remotes 아래에 서버 Bootstrap이 생성할 Remote 선언.
-- 클라이언트도 같은 매니페스트를 참조하므로 이름 불일치가 구조적으로 불가능하다.
-- 형식: [카테고리] = { [리모트 이름] = "RemoteEvent" | "RemoteFunction" }

export type RemoteClassName = "RemoteEvent" | "RemoteFunction"

local RemoteManifest: { [string]: { [string]: RemoteClassName } } = {
	Fishing = {},
	Combat = {},
	Inventory = {},
	Economy = {},
	Quest = {},
	Interaction = {},
}

return RemoteManifest
