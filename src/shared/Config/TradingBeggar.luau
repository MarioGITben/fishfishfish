--!strict

-- Shared config for the Hidden Laying-Down Beggar NPC ("Old Tideo") on Trading Island
-- and his Pearl-gated Secret Shop exclusively selling the Aqua Tide Rod (`AquaRod`).

export type DialogueStage = {
	title: string,
	body: string,
}

local TradingBeggar = {}

TradingBeggar.NpcId = "TradingBeggarTideo"
TradingBeggar.Name = "Old Tideo"
TradingBeggar.Title = "Shipwrecked Tide-Keeper"

-- Verified walkable shaded nook behind Custom House beside the turquoise Spring Cascade waterfall on Trading Island
TradingBeggar.Position = Vector3.new(1798.5, 4.00, 2668.0)
TradingBeggar.YawDeg = -92 -- Pillow against Custom House shade (-X), reclining facing east (+X) toward the waterfall stream
TradingBeggar.InteractionRange = 18 -- Server-enforced max distance in studs
TradingBeggar.AmbientRange = 16 -- Short discovery range so he stays genuinely hidden!

-- Number of Pearls a player must donate to unlock his Secret Shop interaction button
TradingBeggar.RequiredPearls = 15

-- Exclusive item sold ONLY by Old Tideo once unlocked
TradingBeggar.ExclusiveRodId = "AquaRod"

TradingBeggar.AmbientWhispers = {
	"...spare a Pearl for an old tide-watcher, stranger...",
	"...the waterfall remembers what the bazaar forgot...",
	"...obsidian and sea-glass sleep beneath my rags...",
	"...fifteen Pearls of the deep, and I'll open my old chest...",
}

TradingBeggar.UnlockedWhispers = {
	"Heh... you've got a generous heart, captain. My secret wares are open to you.",
	"The Aqua Tide Rod waits whenever you're ready, friend.",
	"Keep our little corner behind the Custom House a secret, eh?",
}

function TradingBeggar.isUnlocked(pearlsGiven: number, flag: boolean?): boolean
	if flag == true then
		return true
	end
	return math.floor(tonumber(pearlsGiven) or 0) >= TradingBeggar.RequiredPearls
end

function TradingBeggar.getRemainingPearls(pearlsGiven: number, flag: boolean?): number
	if TradingBeggar.isUnlocked(pearlsGiven, flag) then
		return 0
	end
	return math.max(0, TradingBeggar.RequiredPearls - math.max(0, math.floor(tonumber(pearlsGiven) or 0)))
end

function TradingBeggar.getStageDialogue(pearlsGiven: number, unlocked: boolean, ownsAquaRod: boolean): DialogueStage
	if ownsAquaRod then
		return {
			title = "Tide-Keeper's Blessing",
			body = "Hah! Look how the emerald current sings around that Aqua Tide Rod. Keep its crystals bright — the deep ocean recognizes its own.",
		}
	end
	if TradingBeggar.isUnlocked(pearlsGiven, unlocked) then
		return {
			title = "A Secret Worth Keeping",
			body = "Fifteen gleaming Pearls... you've more kindness than every merchant in the Grand Bazaar. Step closer — I've unlatched my hidden chest. The Aqua Tide Rod is yours to claim!",
		}
	end
	local given = math.max(0, math.floor(tonumber(pearlsGiven) or 0))
	local rem = TradingBeggar.getRemainingPearls(given, unlocked)
	if given == 0 then
		return {
			title = "A Weary Voice in the Shade",
			body = "Ugh... don't mind an old castaway resting by the spring. Lost my schooner to a reef years back — all I saved was one relic rod hidden in my rags. Spare " .. tostring(TradingBeggar.RequiredPearls) .. " Pearls, and maybe I'll trust you enough to show my secret shop...",
		}
	elseif given < math.ceil(TradingBeggar.RequiredPearls * 0.5) then
		return {
			title = "Stirring From the Shadows",
			body = "Ooh, real ocean Pearls... you've got a sharp eye for finding me back here. Bring me " .. tostring(rem) .. " more Pearl" .. (if rem == 1 then "" else "s") .. " and I'll unlatch what I've been hiding from the Bazaar!",
		}
	else
		return {
			title = "Almost Enough Trust",
			body = "Heheh... my alms bowl is glowing like a tidepool at midnight! Just " .. tostring(rem) .. " more Pearl" .. (if rem == 1 then "" else "s") .. " and I'll open my secret shop for you — you won't find this rod anywhere else on the seas!",
		}
	end
end

return TradingBeggar
