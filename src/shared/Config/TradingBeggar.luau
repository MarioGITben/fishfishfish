--!strict

-- Shared config for the Hidden Laying-Down Beggar NPC ("Old Tideo") on Trading Island
-- and his surprise Pearl-gated Secret Shop exclusively selling the Aqua Tide Rod (`AquaRod`).
-- IMPORTANT: Zero spoilers before unlocking! No mention of a rod, shop, reward, or 15-Pearl cap
-- appears in locked dialogue, whispers, prompts, or warmth labels.

export type DialogueStage = {
	title: string,
	body: string,
}

export type WarmthMood = {
	label: string,
	textColor: Color3,
	bgColor: Color3,
}

local TradingBeggar = {}

TradingBeggar.NpcId = "TradingBeggarTideo"
TradingBeggar.Name = "Old Tideo"
TradingBeggar.Title = "Castaway Hermit"
TradingBeggar.UnlockedTitle = "Old Friend"

-- Verified walkable shaded nook behind Custom House beside the turquoise Spring Cascade waterfall on Trading Island
TradingBeggar.Position = Vector3.new(1798.5, 4.00, 2668.0)
TradingBeggar.YawDeg = -92 -- Pillow against Custom House shade (-X), reclining facing east (+X) toward the waterfall stream
TradingBeggar.InteractionRange = 18 -- Server-enforced max distance in studs
TradingBeggar.AmbientRange = 16 -- Short discovery range so he stays genuinely hidden!

-- Hidden server-enforced threshold of Pearls given purely out of kindness before Old Tideo surprises the player
TradingBeggar.RequiredPearls = 15

-- Exclusive item revealed & sold ONLY by Old Tideo once unlocked
TradingBeggar.ExclusiveRodId = "AquaRod"

-- Spoiler-free ambient mutters while locked
TradingBeggar.AmbientWhispers = {
	"...cool shade by the waterfall is all I've got left...",
	"...don't mind an old castaway resting his bones...",
	"...the Bazaar's loud today... peaceful back here...",
	"...haven't shared a quiet word with anyone in seasons...",
}

-- Warm ambient mutters once unlocked
TradingBeggar.UnlockedWhispers = {
	"Heh... always good to see a true friend wander by the spring.",
	"Pull up some shade whenever you like, captain.",
	"Keep our quiet corner behind the Custom House between us, eh?",
}

-- Cycles when player clicks "Hear His Story" while locked (zero spoilers!)
TradingBeggar.StoryLines = {
	{
		title = "Wrecked Off the Reef",
		body = "Lost my little schooner on the outer shoals years ago. Made it to shore clinging to a cedar plank, and never quite had the coins to leave.",
	},
	{
		title = "Shadows of the Bazaar",
		body = "The grand merchants out front only care for bulging coin sacks. Back here behind the Custom House, at least the waterfall keeps me company.",
	},
	{
		title = "Salt & Driftwood",
		body = "Folks walk right over that wooden bridge every day without ever peeking around this corner. Suits an old tired sailor just fine.",
	},
	{
		title = "A Quiet Life",
		body = "All I need is this woven mat, a lantern when night tide rolls in, and the sound of fresh spring water spilling into the bay.",
	},
}

-- Heartfelt surprised reactions when the player shares Pearls out of pure kindness (zero reward hints!)
TradingBeggar.DonationReactions = {
	early = {
		title = "Taken Aback",
		body = "Wait... you're giving that to me? Just like that? Heh... thank you, stranger. Nobody out in the Bazaar ever spares a glance for an old wreck.",
	},
	mid = {
		title = "Warming Up",
		body = "More Pearls from the deep? You've got a gentler heart than half the captains who dock here... I won't forget this kindness, traveler.",
	},
	near = {
		title = "Deeply Moved",
		body = "My old eyes must be playing tricks on me... you keep sharing without ever asking a thing in return. Truly, there are still good souls on these seas.",
	},
}

-- Dramatic 2-page Surprise Reveal played the exact moment the player reaches RequiredPearls!
TradingBeggar.SurpriseRevealPages = {
	{
		title = "A Sudden Change of Heart",
		body = "Hold on... stop right there, friend. You gave an old castaway all these gleaming Pearls without expecting a single coin or favor back... Not one merchant in thirty years ever showed me half that kindness.",
	},
	{
		title = "The Hidden Chest Unlatches",
		body = "Come closer — that old sea-chest beside my crate isn't just driftwood. I swore I'd never let greedy bazaar traders lay eyes on what I salvaged from the abyss... but you've earned my trust. Take a look inside my secret wares!",
	},
}

-- Post-unlock chat banter when clicking "Chat"
TradingBeggar.PostUnlockChatLines = {
	{
		title = "Old Tideo's Grin",
		body = "Feels good having somebody I can trust on this island. The waterfall sounds brighter already, doesn't it?",
	},
	{
		title = "Craft of the Deep",
		body = "Obsidian forged under deep current pressure bends like willow wood when a big fish strikes. You won't see craftsmanship like that back at the Harbor.",
	},
	{
		title = "Our Little Secret",
		body = "If any of those fancy spice traders ask why my lantern's shining so bright tonight, tell 'em it's just moonlight off the spring!",
	},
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

-- Qualitative warmth mood with ZERO numeric cap spoiler!
function TradingBeggar.getWarmthMood(pearlsGiven: number, unlocked: boolean): WarmthMood
	if TradingBeggar.isUnlocked(pearlsGiven, unlocked) then
		return {
			label = "★ TRUSTED FRIEND",
			textColor = Color3.fromRGB(255, 224, 96),
			bgColor = Color3.fromRGB(22, 86, 74),
		}
	end
	local given = math.max(0, math.floor(tonumber(pearlsGiven) or 0))
	if given == 0 then
		return {
			label = "WARY STRANGER",
			textColor = Color3.fromRGB(204, 212, 226),
			bgColor = Color3.fromRGB(48, 54, 68),
		}
	elseif given < 5 then
		return {
			label = "QUIETLY GRATEFUL",
			textColor = Color3.fromRGB(168, 228, 255),
			bgColor = Color3.fromRGB(28, 62, 88),
		}
	elseif given < 10 then
		return {
			label = "TOUCHED BY KINDNESS",
			textColor = Color3.fromRGB(118, 246, 228),
			bgColor = Color3.fromRGB(20, 76, 82),
		}
	else
		return {
			label = "DEEPLY MOVED",
			textColor = Color3.fromRGB(255, 228, 138),
			bgColor = Color3.fromRGB(72, 62, 34),
		}
	end
end

function TradingBeggar.getDonationReaction(newTotal: number): DialogueStage
	local given = math.max(0, math.floor(tonumber(newTotal) or 0))
	if given < 5 then
		return TradingBeggar.DonationReactions.early
	elseif given < 10 then
		return TradingBeggar.DonationReactions.mid
	else
		return TradingBeggar.DonationReactions.near
	end
end

function TradingBeggar.getStageDialogue(pearlsGiven: number, unlocked: boolean, ownsAquaRod: boolean): DialogueStage
	if TradingBeggar.isUnlocked(pearlsGiven, unlocked) then
		if ownsAquaRod then
			return {
				title = "Tide-Keeper's Blessing",
				body = "Hah! Look how the emerald current sings around your Aqua Tide Rod, captain. Pull up some shade whenever you want to chat or check my chest.",
			}
		end
		return {
			title = "Welcome Back, Friend",
			body = "Ah, my favorite captain returns! Pull up some shade by the spring — my hidden chest is open whenever you'd like to inspect what I've been keeping.",
		}
	end
	local given = math.max(0, math.floor(tonumber(pearlsGiven) or 0))
	if given == 0 then
		return {
			title = "A Weary Voice in the Shade",
			body = "Ugh... didn't expect anyone to wander back here behind the Custom House. Don't mind an old castaway resting by the spring — care to sit and chat a spell?",
		}
	elseif given < 5 then
		return {
			title = "A Familiar Face",
			body = "Oh, it's you again... the kind traveler from earlier. Still just listening to the waterfall here. Pull up a patch of sand if you've a minute.",
		}
	elseif given < 10 then
		return {
			title = "Warm Company",
			body = "Heh... always brightens my afternoon seeing you peek around that wall. You've got a good heart — most folks forget an old sailor exists.",
		}
	else
		return {
			title = "A Quiet Bond",
			body = "Back again, friend? You've been kinder to this old castaway than anyone on Trading Island... feels almost like having a crew again.",
		}
	end
end

return TradingBeggar
