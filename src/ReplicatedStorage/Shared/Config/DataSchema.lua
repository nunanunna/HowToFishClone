--!strict
-- 저장 스키마 버전과 마이그레이션. 스펙 §45~46.
--
-- 저장 형태:
--   { Version = n, Sections = { [섹션명] = 값 }, SessionLock = { JobId, At } }
--
-- 섹션 기반이라 새 기능이 생겨도 마이그레이션이 거의 필요하지 않다:
-- 없는 섹션은 그 섹션을 등록한 서비스의 Default로 채워진다.
-- 마이그레이션은 "기존 섹션의 형태가 바뀔 때"만 쓴다.

local DataSchema = {}

DataSchema.CurrentVersion = 1

-- [from] = function(data) -> data  (from → from+1 로 올린다)
-- 예: [1] = function(data) data.Sections.Cash = ... return data end
local migrations: { [number]: (any) -> any } = {}

-- 낮은 버전 데이터를 현재 버전까지 순차 적용한다.
-- 반환: 마이그레이션된 데이터, 적용 횟수
function DataSchema.Migrate(data: any): (any, number)
	local applied = 0
	local version = tonumber(data.Version) or 0
	while version < DataSchema.CurrentVersion do
		local step = migrations[version]
		if step then
			data = step(data)
			applied += 1
		end
		version += 1
		data.Version = version
	end
	return data, applied
end

function DataSchema.NewEmpty(): any
	return {
		Version = DataSchema.CurrentVersion,
		Sections = {},
		SessionLock = nil,
	}
end

return DataSchema
