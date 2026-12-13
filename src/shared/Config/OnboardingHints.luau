--!strict

-- Post-Tutorial Beginner Tab Onboarding Registry (shown once per tab for Lv.1-8 after Tutorial Step 5,
-- and replayable anytime via the '?' header button on every Wood-and-Brass SidePanel!).

export type OnboardingGuideSpec = {
	menuId: string,
	hintId: string,
	title: string,
	icon3D: string,
	badgeText: string,
	bullets: { string },
	guideTargetId: string?,
	guideButtonText: string?,
}

local OnboardingHints = {}

local List: { OnboardingGuideSpec } = {
	{
		menuId = "Bag",
		hintId = "TabOnboard_Bag",
		title = "INVENTORY & GEAR",
		icon3D = "Bag",
		badgeText = "BEGINNER GUIDE",
		bullets = {
			"Switch tabs for Fish, Rods, Boats, Gear, and unlocked Titles.",
			"Upgrade your Fishing Rods directly inside the Rods tab for stronger reels.",
			"Tap the Lock icon on rare fish so you never sell trophies by accident!",
		},
	},
	{
		menuId = "Index",
		hintId = "TabOnboard_Index",
		title = "FISH INDEX & PERKS",
		icon3D = "Index",
		badgeText = "BEGINNER GUIDE",
		bullets = {
			"Every new species stays permanently discovered—even after selling it.",
			"Claim Cash & Pearl milestones as your discovered count climbs.",
			"Unlock rare species across Harbor, Coral Bay, and Messina to earn the Prismatic Rod!",
		},
	},
	{
		menuId = "Quests",
		hintId = "TabOnboard_Quests",
		title = "ISLAND QUESTS & DAILIES",
		icon3D = "Quests",
		badgeText = "BEGINNER GUIDE",
		bullets = {
			"Select between Harbor Story and Messina Company chapters at the top.",
			"Complete 12 Daily Mission rounds in a day to claim the Daily Mastery Bonus!",
			"Explore Harbor and Messina to speak with marked (!) NPCs and expand chapters to view sub-steps.",
		},
	},
	{
		menuId = "Shop",
		hintId = "TabOnboard_Shop",
		title = "HARBOR SHOP & UPGRADES",
		icon3D = "Rods",
		badgeText = "BEGINNER GUIDE",
		bullets = {
			"Browse Rods, Boats, Bags, and Harbor Trawl Nets / Offline Cap.",
			"Stronger rods unlock faster reeling and higher-rarity catches.",
			"Visit your plot's Harbor Quartermaster for Bags, Auto-Idle Boosts, and 2× Passes!",
		},
	},
	{
		menuId = "AutoRods",
		hintId = "TabOnboard_AutoRods",
		title = "PIER AUTO RODS",
		icon3D = "Auto",
		badgeText = "BEGINNER GUIDE",
		bullets = {
			"Unlock up to 3 passive Auto Rods right along your harbor pier.",
			"Assign stronger owned rods so your pier hauls rarer fish automatically.",
			"Collect catches anytime from your Auto-Catch Bucket—or while offline!",
		},
	},
	{
		menuId = "Teleport",
		hintId = "TabOnboard_Teleport",
		title = "HARBOR & ISLAND TRAVEL",
		icon3D = "Travel",
		badgeText = "BEGINNER GUIDE",
		bullets = {
			"Fast-travel instantly between My Harbor Plot and Harbor Plaza.",
			"Unlock Messina fast-travel docks by reaching Lv.12 and stepping onto each island!",
			"Need open sea? Board your boat at your pier and steer out past the harbor!",
		},
	},
	{
		menuId = "CatchFilter",
		hintId = "TabOnboard_CatchFilter",
		title = "AUTO-CATCH FILTER",
		icon3D = "Fish",
		badgeText = "BEGINNER GUIDE",
		bullets = {
			"Keep your bag clean by auto-releasing low-rarity or small fish while Auto-Fishing.",
			"Set a minimum weight (kg) threshold or pick a quick preset.",
			"Giant and Mutated trophies are protected automatically!",
		},
	},
	{
		menuId = "Aquarium",
		hintId = "TabOnboard_Aquarium",
		title = "HARBOR AQUARIUM",
		icon3D = "Fish",
		badgeText = "BEGINNER GUIDE",
		bullets = {
			"Display your favorite trophy catches live inside your glass Aquarium tank.",
			"Displayed fish earn passive Coins over time based on rarity & mutations.",
			"Upgrade your Aquarium level to unlock more display slots!",
		},
	},
	{
		menuId = "Chest",
		hintId = "TabOnboard_Chest",
		title = "STORAGE CHEST & COURIER",
		icon3D = "StorageChestIcon",
		badgeText = "BEGINNER GUIDE",
		bullets = {
			"Safely store rare or high-value fish away from your active carrying bag.",
			"Out at sea on a Trawler+? Tap COURIER to send catches straight to your chest!",
			"Upgrade your Chest capacity to stockpile fish for Hot Market Demand.",
		},
	},
	{
		menuId = "Daily",
		hintId = "TabOnboard_Daily",
		title = "DAILY STREAK REWARDS",
		icon3D = "DailyGiftBox",
		badgeText = "BEGINNER GUIDE",
		bullets = {
			"Claim a fresh reward chest every 24 hours—Coins, Pearls, and Luck Potions!",
			"Keep your daily streak alive to unlock bigger milestone days.",
			"Never miss a day: watch the green badge on your Daily menu icon.",
		},
	},
}

OnboardingHints.List = List
OnboardingHints.ByMenuId = {} :: { [string]: OnboardingGuideSpec }
OnboardingHints.ByHintId = {} :: { [string]: OnboardingGuideSpec }

for _, spec in ipairs(List) do
	OnboardingHints.ByMenuId[spec.menuId] = spec
	OnboardingHints.ByHintId[spec.hintId] = spec
end

return OnboardingHints
