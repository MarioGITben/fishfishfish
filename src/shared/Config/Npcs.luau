--!strict

-- Shared config for the 6 Interactive Harbor & Straits of Messina Story NPCs.

export type NpcSpec = {
	id: string,
	name: string,
	title: string,
	zone: "Harbor" | "Messina",
	position: Vector3,
	lookAt: Vector3?,
	yawDeg: number,
	shirtColor: Color3,
	pantsColor: Color3,
	hatId: number?,
	hairId: number?,
	greeting: string,
	loreLines: { string },
	idleLines: { string },
	postStoryLines: { string },
}

local List: { NpcSpec } = {
	{
		id = "HarbormasterBarnaby",
		name = "Harbormaster Barnaby",
		title = "Harbor Master",
		zone = "Harbor",
		position = Vector3.new(36, 3.70, -14),
		lookAt = Vector3.new(28, 3.70, 0),
		yawDeg = -35,
		shirtColor = Color3.fromRGB(38, 76, 128),
		pantsColor = Color3.fromRGB(36, 44, 62),
		hatId = 0,
		hairId = 0,
		greeting = "Welcome to Fishing Harbor, angler! Upgrade your gear, stock your Market Stall, and build a thriving fleet.",
		loreLines = {
			"Tip: Watch the Hot Demand board at the plaza — stocked matching species sell for bonus cash!",
			"Once you reach Level 12 and own a boat, speak with Captain Maris at the East Dock about the Messina Trading Company.",
		},
		idleLines = {
			"Ahoy! Keep your lines wet and your Market Stall stocked — the harbor rushes in waves!",
			"Morning tide's gentle on the pier. Whenever you're looking for work, check your Quests log.",
			"Nothing beats seeing crates of fresh catch lined up along the wooden boardwalk.",
		},
		postStoryLines = {
			"From a wooden bucket to a flagship harbor operation — fine work, Captain!",
			"The whole pier talks about your catch ledger now. Keep ruling the tides!",
		},
	},
	{
		id = "CaptainMaris",
		name = "Captain Maris",
		title = "Charter Captain",
		zone = "Harbor",
		position = Vector3.new(88, 3.85, -2),
		lookAt = Vector3.new(72, 3.85, -2),
		yawDeg = 90,
		shirtColor = Color3.fromRGB(168, 62, 54),
		pantsColor = Color3.fromRGB(42, 52, 72),
		hatId = 0,
		hairId = 0,
		greeting = "Ahoy! Ready to chart your own course past Coral Bay and into the Straits of Messina?",
		loreLines = {
			"The Straits of Messina lie far to the northeast — follow your cyan compass pip once your hull is ready.",
			"Here's my Messina Company Letter of Passage! Show it to Director Lorenzo at Capo Peloro.",
		},
		idleLines = {
			"Just checking the northeast wind charts. You'll want a sturdy hull before crossing open ocean.",
			"Keep leveling your seamanship at the harbor — the deep strait isn't going anywhere!",
			"I've sailed past Coral Bay a hundred times, and every voyage still teaches something new.",
		},
		postStoryLines = {
			"You've got true salt in your veins now, Captain. Smooth sailing out in the strait!",
			"My crew says your yacht cuts through Messina swell like a razor!",
		},
	},
	{
		id = "OldAnglerSal",
		name = "Old Angler Sal",
		title = "Master Angler",
		zone = "Harbor",
		position = Vector3.new(10, 3.70, 14),
		lookAt = Vector3.new(24, 3.70, 4),
		yawDeg = -65,
		shirtColor = Color3.fromRGB(72, 126, 84),
		pantsColor = Color3.fromRGB(78, 62, 46),
		hatId = 0,
		hairId = 0,
		greeting = "Been casting these waters for forty years. Rain, wind, and Night Tide bring out the rarest catches!",
		loreLines = {
			"Fill out your Fish Index to unlock permanent perks and rare rods — every new species counts.",
			"When the sky turns stormy, cast deep! Even the quietest cove hides a 1-in-a-Million trophy.",
		},
		idleLines = {
			"Listen to the gulls, kid. When they dip low over the pilings, the minnows are schooling.",
			"Patience catches more big fish than fancy brass ever will — though a good rod sure helps!",
			"I remember pulling a Giant Marlin off this very dock before half these stalls were built.",
		},
		postStoryLines = {
			"Heh! You've outfished even my tallest tales. A true Master Angler of the Harbor!",
			"Save a spot in your Aquarium for whatever mystery swims up next!",
		},
	},
	{
		id = "DirectorLorenzo",
		name = "Director Lorenzo",
		title = "Messina Trading Co. Director",
		zone = "Messina",
		position = Vector3.new(3825, 10.80, -4378),
		lookAt = Vector3.new(3825, 10.80, -4360),
		yawDeg = 0,
		shirtColor = Color3.fromRGB(196, 152, 58),
		pantsColor = Color3.fromRGB(36, 42, 58),
		hatId = 0,
		hairId = 0,
		greeting = "Benvenuto to the Messina Maritime Trading Company! Our port town thrives on bold captains who brave the Strait.",
		loreLines = {
			"Complete Company Contracts to earn huge Coin, XP, and Pearl payouts — plus access to our +10% Export Desk!",
			"Keep an eye on Charybdis's swirling currents and the Boiling Trench out in the channel.",
		},
		idleLines = {
			"Buongiorno! Our Messina ledger stays balanced thanks to disciplined harbor captains.",
			"Bring Captain Maris's charter papers once you're ready for official Trading Company contracts.",
			"Capo Peloro's currents reward steady hands and brave hulls.",
		},
		postStoryLines = {
			"Our finest partner in the Strait! Use our +10% Export Desk whenever your hold is brimming.",
			"From Messina to Fishing Harbor, your trading fleet sets the gold standard!",
		},
	},
	{
		id = "KeeperElena",
		name = "Keeper Elena",
		title = "Torre Faro Keeper",
		zone = "Messina",
		position = Vector3.new(3955, 6.30, -4188),
		lookAt = Vector3.new(3948, 6.30, -4170),
		yawDeg = 165,
		shirtColor = Color3.fromRGB(64, 152, 178),
		pantsColor = Color3.fromRGB(48, 56, 74),
		hatId = 0,
		hairId = 0,
		greeting = "I keep Torre Faro's beam sweeping over the strait. Mind the 10-second tidal surge around Charybdis!",
		loreLines = {
			"During the Lull, the whirlpools ease — that's your golden window to steer close and cast for Swordfish.",
			"Use your Boat Boost (`Shift` or Boost button) if the current ever pulls too hard.",
			"Rumor has it the mountain behind town hides a narrow stone crevice on its far southwestern rocks...",
		},
		idleLines = {
			"I polish Torre Faro's brass lens every morning so no captain loses sight of the strait.",
			"Hear that low hum across the water? The tide changes every ten seconds between Surge and Lull.",
			"Storm or sunshine, the lighthouse beam never sleeps.",
		},
		postStoryLines = {
			"Torre Faro's beam shines brighter with a fearless captain crossing the strait!",
			"Keep an eye on the swells out there — and thanks for keeping the sea lanes lively.",
		},
	},
	{
		id = "ExplorerSofia",
		name = "Explorer Sofia",
		title = "Aeolian Relic Hunter",
		zone = "Messina",
		position = Vector3.new(4530, 5.80, -5350),
		lookAt = Vector3.new(4514, 5.80, -5350),
		yawDeg = -90,
		shirtColor = Color3.fromRGB(142, 92, 168),
		pantsColor = Color3.fromRGB(68, 54, 42),
		hatId = 0,
		hairId = 0,
		greeting = "You made it to Aeolian Treasure Island! Watch your footing among the palm groves and volcanic boulders.",
		loreLines = {
			"Three chests rotate across the island — two Relic Chests and the Aeolian Grand Vault!",
			"Weave past the lava rocks and look for the golden glow.",
			"Watch the southeastern volcanic flank — explorers say a tight basalt fissure leads deep beneath the caldera.",
		},
		idleLines = {
			"Careful around the basalt ridges — the volcanic stone stays warm even under ocean spray!",
			"I've mapped half these palm coves, and the tide still washes up new brass relics.",
			"Enjoying the island breeze? Keep your eyes peeled for golden glints between the boulders.",
		},
		postStoryLines = {
			"You've conquered the Aeolian coves like a seasoned treasure hunter!",
			"If you ever spot another shimmer near the caldera rocks, don't hesitate to investigate!",
		},
	},
}

local ById: { [string]: NpcSpec } = {}
for _, spec in ipairs(List) do
	ById[spec.id] = spec
end

return {
	List = List,
	ById = ById,
}
