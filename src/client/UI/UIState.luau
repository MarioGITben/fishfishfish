--!strict

-- Central UI Visibility State Coordinator (design.md §12):
-- Guarantees strictly ONE menu open at a time, dims/fades HUD while a menu is open,
-- and tracks fishing / boat / cutscene states across all ScreenGui layers.

local Players = game:GetService("Players")

export type MenuId = "Bag" | "Index" | "Quests" | "Shop" | "BaitShop" | "TradingBeggar" | "Aquarium" | "Chest" | "Settings" | "Daily" | "AutoRods" | "Leaderboard" | "Teleport" | "CatchFilter" | "MazePuzzle" | "Shipwright" | "Admin"

export type Snapshot = {
	activeMenu: MenuId?,
	menuDockOpen: boolean,
	isFishing: boolean,
	isInBoat: boolean,
	isCutscene: boolean,
	hudDimmed: boolean,
	hudHidden: boolean,
}

local UIState = {}

local state: Snapshot = {
	activeMenu = nil,
	menuDockOpen = false,
	isFishing = false,
	isInBoat = false,
	isCutscene = false,
	hudDimmed = false,
	hudHidden = false,
}

local listeners: { (Snapshot) -> () } = {}

local function syncHudHiddenAttrs()
	local lp = Players.LocalPlayer
	if lp then
		lp:SetAttribute("_HudHidden", state.hudHidden)
		lp:SetAttribute("_DrivingHudHidden", state.hudHidden)
	end
end

local function notify()
	state.hudDimmed = (state.activeMenu ~= nil) or state.isCutscene
	syncHudHiddenAttrs()
	local snap: Snapshot = {
		activeMenu = state.activeMenu,
		menuDockOpen = state.menuDockOpen,
		isFishing = state.isFishing,
		isInBoat = state.isInBoat,
		isCutscene = state.isCutscene,
		hudDimmed = state.hudDimmed,
		hudHidden = state.hudHidden,
	}
	for _, cb in ipairs(listeners) do
		task.spawn(cb, snap)
	end
end

function UIState.get(): Snapshot
	return {
		activeMenu = state.activeMenu,
		menuDockOpen = state.menuDockOpen,
		isFishing = state.isFishing,
		isInBoat = state.isInBoat,
		isCutscene = state.isCutscene,
		hudDimmed = state.hudDimmed,
		hudHidden = state.hudHidden,
	}
end

function UIState.openMenu(menuId: MenuId)
	if state.activeMenu == menuId then
		state.activeMenu = nil
	else
		state.activeMenu = menuId
		state.hudHidden = false
	end
	state.menuDockOpen = false
	notify()
end

function UIState.closeMenu()
	if state.activeMenu ~= nil or state.menuDockOpen then
		state.activeMenu = nil
		state.menuDockOpen = false
		notify()
	end
end

function UIState.toggleMenuDock(force: boolean?)
	local nextOpen = if force ~= nil then force else not state.menuDockOpen
	if nextOpen then
		state.activeMenu = nil
		state.hudHidden = false
	end
	state.menuDockOpen = nextOpen
	notify()
end

function UIState.setHudHidden(hidden: boolean)
	if state.hudHidden ~= hidden then
		state.hudHidden = hidden
		if hidden then
			state.activeMenu = nil
			state.menuDockOpen = false
		end
		notify()
	end
end

function UIState.toggleHudHidden(): boolean
	UIState.setHudHidden(not state.hudHidden)
	return state.hudHidden
end

function UIState.setFishing(active: boolean)
	if state.isFishing ~= active then
		state.isFishing = active
		if active then
			state.menuDockOpen = false
		end
		notify()
	end
end

function UIState.setInBoat(inBoat: boolean)
	if state.isInBoat ~= inBoat then
		state.isInBoat = inBoat
		notify()
	end
end

function UIState.setCutscene(active: boolean)
	if state.isCutscene ~= active then
		state.isCutscene = active
		if active then
			state.activeMenu = nil
			state.menuDockOpen = false
		end
		notify()
	end
end

function UIState.isMenuOpen(menuId: MenuId): boolean
	return state.activeMenu == menuId
end

function UIState.onChanged(cb: (Snapshot) -> ())
	table.insert(listeners, cb)
	task.defer(cb, UIState.get())
end

function UIState._resetForTest()
	state.activeMenu = nil
	state.menuDockOpen = false
	state.isFishing = false
	state.isInBoat = false
	state.isCutscene = false
	state.hudDimmed = false
	state.hudHidden = false
	syncHudHiddenAttrs()
end

return UIState
