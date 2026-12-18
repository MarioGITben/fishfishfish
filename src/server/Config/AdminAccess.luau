--!strict

-- Server-Only Admin Access Gate (NEVER replicates to clients — lives in ServerScriptService!):
-- • Studio (Play Solo / Team Create Local Server): auto-allowed when AllowEveryoneInStudio == true.
-- • Live Roblox App: auto-allowed for game.CreatorId (or Group Owner rank 255 if group-owned),
--   PLUS any numeric Roblox UserId listed in AllowedUserIds below.
-- • Future DBRBAC Drop-In Point: replace resolveIsAdmin(player) with your DBRBAC lookup
--   without touching AdminService or AdminController!

local RunService = game:GetService("RunService")

local AdminAccess = {}

AdminAccess.AllowEveryoneInStudio = true
AdminAccess.AllowGameCreator = true
AdminAccess.AllowGroupOwnerRank = 255

-- Paste numeric Roblox UserIds here for live-server access (yourself + Team Create friends).
-- 100% server-only: clients and exploiters can NEVER read this list!
AdminAccess.AllowedUserIds = {
	-- [YOUR_USER_ID_HERE] = true,
} :: { [number]: boolean }

-- Pure testable helper (no live Players / RunService needed)
function AdminAccess.isUserIdAdmin(
	userId: number,
	isStudio: boolean,
	creatorId: number?,
	creatorType: Enum.CreatorType?,
	groupRank: number?
): boolean
	if type(userId) ~= "number" or userId ~= userId then
		return false
	end
	if isStudio and AdminAccess.AllowEveryoneInStudio then
		return true
	end
	if AdminAccess.AllowedUserIds[userId] == true then
		return true
	end
	if AdminAccess.AllowGameCreator and type(creatorId) == "number" and creatorId > 0 then
		if creatorType == Enum.CreatorType.Group then
			if type(groupRank) == "number" and groupRank >= AdminAccess.AllowGroupOwnerRank then
				return true
			end
		elseif userId == creatorId then
			return true
		end
	end
	return false
end

-- Single-point runtime check called on PlayerAdded & cached per session in AdminService
-- (swap in DBRBAC right here in the future!)
function AdminAccess.resolveIsAdmin(player: Player?): boolean
	if not player then
		return false
	end
	local isStudio = RunService:IsStudio()
	if isStudio and AdminAccess.AllowEveryoneInStudio then
		return true
	end
	if AdminAccess.AllowedUserIds[player.UserId] == true then
		return true
	end
	local groupRank: number? = nil
	if AdminAccess.AllowGameCreator and game.CreatorType == Enum.CreatorType.Group and game.CreatorId > 0 then
		local ok, rank = pcall(function()
			return player:GetRankInGroup(game.CreatorId)
		end)
		if ok and type(rank) == "number" then
			groupRank = rank
		end
	end
	return AdminAccess.isUserIdAdmin(player.UserId, isStudio, game.CreatorId, game.CreatorType, groupRank)
end

return AdminAccess
