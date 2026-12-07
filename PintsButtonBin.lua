-- Pint's Button Bin: gathers the add-on buttons from around the minimap into one button.
-- Left-click it to show or hide them; drag it with the middle mouse button (or Alt + drag).  /pmb
local ADDON = ...
-- Compatibility: WoW Forever runs on the modern game client, where these older functions moved or were renamed.
local GetMouseFocus = GetMouseFocus or function() local t = GetMouseFoci and GetMouseFoci(); return t and t[1] end

local BIN = {}
_G.PintsButtonBin = BIN

local DEFAULTS = {
	columns = 5, cell = 34, scale = 1, closeOnClick = true, hover = false, pos = nil,
	include = {}, ignore = {},
}
local db
local function Print(m) print("|cffd4a017Pint's Button Bin:|r " .. m) end

-- the game's own minimap pieces are never collected
-- (AddonCompartmentFrame: the game's own add-on menu - the square with a number - opens a list that the bin
-- closing straight away hid again, so it stays on the minimap)
local BLIZZARD = { "^AddonCompartment", "^Minimap", "^MiniMap", "^GameTime", "^TimeManager", "^QueueStatus", "^LFG", "^MiniMapBattlefield", "^Battlefield",
	"^MinimapCluster", "^PintsButtonBin" }
-- map pins, arrows and overlays from other add-ons aren't buttons to collect either
local NOT_BUTTONS = { "Pin%d", "Pin$", "Pin_", "Disc", "Overlay", "Arrow", "Node", "Blip", "POI", "Ping" }

local bin, panel
local collected, order, saved = {}, {}, {}
local placing = false

---------------------------------------------------------------- deciding what to collect
local function Matches(name, list) for _, p in ipairs(list) do if name:find(p) then return true end end return false end
local function Clickable(f)
	if f.IsObjectType and f:IsObjectType("Button") then return true end
	return f.GetScript and (f:GetScript("OnClick") or f:GetScript("OnMouseUp") or f:GetScript("OnMouseDown")) and true or false
end
local function Wanted(f)
	local name = f.GetName and f:GetName()
	if not name or collected[name] then return false end
	if db.ignore[name] then return false end
	if db.include[name] then return true end
	if f:IsForbidden() or (f.IsProtected and f:IsProtected()) then return false end
	if Matches(name, BLIZZARD) then return false end
	if name:find("^LibDBIcon10_") then return true end
	if (name:find("MinimapButton$") or name:find("MiniMapButton$")) and Clickable(f) then return true end
	if Matches(name, NOT_BUTTONS) then return false end
	if not Clickable(f) then return false end
	local w, h = f:GetSize()
	if not (w and h) or w < 14 or w > 48 or math.abs(w - h) > 8 then return false end
	return true
end

---------------------------------------------------------------- laying the buttons out in the panel
-- some add-ons dim their buttons until the minimap is hovered (a fade animation, a darker or greyed icon);
-- in the bin every button is shown at full strength
function BIN.Brighten(b)
	for _, k in ipairs({ "fadeOut", "fadeIn", "FadeOut", "FadeIn" }) do local a = b[k]; if type(a) == "table" and a.Stop then pcall(a.Stop, a) end end
	for _, r in ipairs({ b:GetRegions() }) do
		if r.IsObjectType and r:IsObjectType("Texture") then
			if r:GetDrawLayer() ~= "HIGHLIGHT" then r:SetAlpha(1) end
			if r.SetDesaturated then r:SetDesaturated(false) end
			local vr, vg, vb = r:GetVertexColor()
			if vr and vr == vg and vg == vb and vr < 1 then r:SetVertexColor(1, 1, 1) end   -- greyed out evenly: undo
		end
	end
end
local layoutAfterCombat
local function Layout()
	if not panel then return end
	-- (the panel is a secure frame so it can open and close in a fight; it can only be laid out outside one)
	if InCombatLockdown() then layoutAfterCombat = true; return end
	placing = true
	local shown = {}
	for _, name in ipairs(order) do
		local b = collected[name]
		if b and b.pbinWanted ~= false and b:IsShown() then shown[#shown + 1] = b end
	end
	table.sort(shown, function(a, b) return a:GetName() < b:GetName() end)
	local cols, cell = math.max(1, db.columns), db.cell
	for i, b in ipairs(shown) do
		local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
		b:ClearAllPoints()
		b:SetPoint("CENTER", panel, "TOPLEFT", 8 + cell / 2 + col * cell, -8 - cell / 2 - row * cell)
		-- (LibDBIcon 56 and later pin their buttons' layer - medium, level 8 - so they stayed behind the panel's dark
		-- background: unpin, lift above the panel)
		if b.SetFixedFrameStrata then b:SetFixedFrameStrata(false) end
		if b.SetFixedFrameLevel then b:SetFixedFrameLevel(false) end
		b:SetFrameStrata("FULLSCREEN"); b:SetFrameLevel(20)
		if b.EnableMouse then b:EnableMouse(true) end
		-- full brightness: some add-ons fade their minimap buttons until you hover the minimap
		if b.SetIgnoreParentAlpha then b:SetIgnoreParentAlpha(true) end
		b:SetAlpha(1)
		BIN.Brighten(b)
	end
	local n = #shown
	local rows = math.max(1, math.ceil(n / cols))
	panel:SetSize(16 + math.min(math.max(n, 1), cols) * cell, 16 + rows * cell)
	panel.empty:SetShown(n == 0)
	bin.count:SetText(n > 0 and n or "")
	-- open toward the middle of the screen
	panel:ClearAllPoints()
	local x, y = bin:GetCenter()
	local W, H = UIParent:GetSize()
	if x and y then
		local right, up = x < W / 2, y < H / 2
		panel:SetPoint((up and "BOTTOM" or "TOP") .. (right and "LEFT" or "RIGHT"), bin, (up and "TOP" or "BOTTOM") .. (right and "LEFT" or "RIGHT"), 0, up and 2 or -2)
	else
		panel:SetPoint("TOPRIGHT", bin, "BOTTOMRIGHT", 0, -2)
	end
	placing = false
end
BIN.Layout = Layout
local layoutPending
local function LayoutSoon()
	if layoutPending then return end
	layoutPending = true
	C_Timer.After(0, function() layoutPending = nil; Layout() end)
end

local function Collect(f)
	local name = f:GetName()
	collected[name] = f
	order[#order + 1] = name
	-- remember where it was, to put it back if it's ignored later
	local pts = {}
	for i = 1, f:GetNumPoints() do pts[i] = { f:GetPoint(i) } end
	saved[name] = { parent = f:GetParent(), points = pts, strata = f:GetFrameStrata() }
	f:SetParent(panel)
	-- its own add-on may try to move it back onto the minimap; put it back in the grid instead
	if not f.pbinHooked then
		f.pbinHooked = true
		hooksecurefunc(f, "SetPoint", function(self) if collected[self:GetName() or ""] == self and not placing then LayoutSoon() end end)
		f:HookScript("OnShow", function(self) if collected[self:GetName() or ""] == self then LayoutSoon() end end)
		f:HookScript("OnHide", function(self) if collected[self:GetName() or ""] == self then LayoutSoon() end end)
		pcall(f.HookScript, f, "OnClick", function(self) if collected[self:GetName() or ""] == self and db.closeOnClick and panel:IsShown() then C_Timer.After(0.05, function() if not InCombatLockdown() then panel:Hide() end end) end end)
		if f.SetMovable then pcall(f.SetMovable, f, false) end
		hooksecurefunc(f, "SetAlpha", function(self, a)
			if collected[self:GetName() or ""] == self and a < 1 and not self.pbinAlpha then self.pbinAlpha = true; self:SetAlpha(1); self.pbinAlpha = nil end
		end)
	end
end
local function Release(name)
	local f = collected[name]
	if not f then return end
	collected[name] = nil
	for i, n in ipairs(order) do if n == name then table.remove(order, i); break end end
	local s = saved[name]
	if s then
		placing = true
		f:SetParent(s.parent or Minimap); f:ClearAllPoints()
		for _, p in ipairs(s.points) do f:SetPoint(unpack(p)) end
		if f.SetFixedFrameStrata then f:SetFixedFrameStrata(false) end
		if s.strata then f:SetFrameStrata(s.strata) end
		placing = false
	end
	LayoutSoon()
end

function BIN.Scan()
	if not db or InCombatLockdown() then return end
	local found = 0
	for _, holder in ipairs({ Minimap, MinimapBackdrop, MinimapCluster }) do
		if holder then
			for _, f in ipairs({ holder:GetChildren() }) do
				if Wanted(f) then Collect(f); found = found + 1 end
			end
		end
	end
	-- buttons asked for by name, wherever they live
	for name in pairs(db.include) do
		local f = _G[name]
		if f and not collected[name] and type(f) == "table" and f.GetObjectType then Collect(f); found = found + 1 end
	end
	if found > 0 then LayoutSoon() end
	return found
end

---------------------------------------------------------------- the bin button and its panel
local function SavePos()
	local p, _, rp, x, y = bin:GetPoint()
	db.pos = { p, rp, x, y }
end
local function Build()
	-- a secure button: its left-click shows or hides the panel in the game's protected code, so it works in a fight
	-- (Pint's Bags lays a secure button over its own minimap button; once that's in the bin, the game only lets
	-- secure code open or close the panel during combat)
	bin = CreateFrame("Button", "PintsButtonBinButton", UIParent, "SecureHandlerClickTemplate")
	bin:SetSize(28, 28); bin:SetFrameStrata("MEDIUM"); bin:SetFrameLevel(10)
	bin:SetClampedToScreen(true); bin:SetMovable(true)
	bin:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	bin:RegisterForDrag("LeftButton", "MiddleButton")
	local ring = bin:CreateTexture(nil, "OVERLAY"); ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder"); ring:SetSize(48, 48); ring:SetPoint("TOPLEFT", -2, 2)
	local bg = bin:CreateTexture(nil, "BACKGROUND"); bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background"); bg:SetSize(22, 22); bg:SetPoint("CENTER", 1, -1)
	bin.icon = bin:CreateTexture(nil, "ARTWORK"); bin.icon:SetTexture("Interface\\Icons\\INV_Misc_Bag_07"); bin.icon:SetSize(18, 18); bin.icon:SetPoint("CENTER", 1, -1)
	bin.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
	bin:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
	bin.count = bin:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall"); bin.count:SetPoint("BOTTOMRIGHT", 4, -2)
	if db.pos then bin:SetPoint(db.pos[1], UIParent, db.pos[2], db.pos[3], db.pos[4])
	else bin:SetPoint("TOPRIGHT", Minimap, "BOTTOMLEFT", 6, 6) end
	bin:SetScale(db.scale)

	bin:SetScript("OnDragStart", function(self, button)
		if InCombatLockdown() then return end
		if button == "MiddleButton" or IsAltKeyDown() then self.dragging = true; self:StartMoving() end
	end)
	bin:SetScript("OnDragStop", function(self) if self.dragging then self.dragging = nil; self:StopMovingOrSizing(); SavePos(); Layout() end end)
	-- left-click: look for new buttons first (outside a fight), then the secure handler opens or closes the panel
	bin:SetScript("PreClick", function(_, b) if b == "LeftButton" then BIN.Scan() end end)
	bin:SetScript("PostClick", function(_, b) if b == "RightButton" then BIN.ToggleOptions() end end)
	bin:SetScript("OnEnter", function(self)
		if db.hover and not InCombatLockdown() then BIN.Scan(); panel:Show() end
		GameTooltip:SetOwner(self, "ANCHOR_LEFT")
		GameTooltip:AddLine("Pint's Button Bin")
		GameTooltip:AddLine("Click: show or hide the minimap buttons", 1, 1, 1)
		GameTooltip:AddLine("Right-click: options", 1, 1, 1)
		GameTooltip:AddLine("Middle-drag or Alt-drag: move", 0.6, 0.6, 0.6)
		GameTooltip:Show()
	end)
	bin:SetScript("OnLeave", function() GameTooltip:Hide() end)

	panel = CreateFrame("Frame", "PintsButtonBinPanel", UIParent, "BackdropTemplate,SecureHandlerBaseTemplate")
	panel:SetFrameStrata("DIALOG"); panel:SetClampedToScreen(true); panel:EnableMouse(false)
	panel:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", tile = true, tileSize = 16, edgeSize = 14, insets = { left = 4, right = 4, top = 4, bottom = 4 } })
	panel:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
	panel:SetBackdropColor(0.06, 0.06, 0.06, 1)
	panel:SetScale(db.scale)
	panel.empty = panel:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall"); panel.empty:SetPoint("CENTER"); panel.empty:SetText("none yet")
	panel:Hide()
	panel:SetScript("OnShow", function() Layout(); C_Timer.After(0.3, function() for _, b in pairs(collected) do BIN.Brighten(b); b:SetAlpha(1) end end) end)
	bin:SetFrameRef("panel", panel)
	bin:SetAttribute("_onclick", [=[
		if button ~= "LeftButton" then return end
		local p = self:GetFrameRef("panel")
		if p:IsShown() then p:Hide() else p:Show() end
	]=])
	-- in hover mode, close once the mouse has left both the bin and the panel for a moment
	panel:SetScript("OnUpdate", function(self, e)
		if not db.hover then return end
		if self:IsMouseOver(4, -4, -4, 4) or bin:IsMouseOver() then self.away = 0 else
			self.away = (self.away or 0) + e
			if self.away > 0.6 and not InCombatLockdown() then self:Hide(); self.away = 0 end
		end
	end)
	-- Escape closes it (outside a fight; in one, click the bin)
	hooksecurefunc("CloseSpecialWindows", function() if panel:IsShown() and not InCombatLockdown() then panel:Hide() end end)
end

---------------------------------------------------------------- options
local opt
function BIN.ToggleOptions()
	if not opt then
		opt = CreateFrame("Frame", "PintsButtonBinOptions", UIParent, "BasicFrameTemplateWithInset")
		opt:SetSize(300, 250); opt:SetPoint("CENTER"); opt:SetFrameStrata("FULLSCREEN_DIALOG")
		opt:SetMovable(true); opt:EnableMouse(true); opt:RegisterForDrag("LeftButton")
		opt:SetScript("OnDragStart", opt.StartMoving); opt:SetScript("OnDragStop", opt.StopMovingOrSizing)
		tinsert(UISpecialFrames, "PintsButtonBinOptions")
		local t = opt:CreateFontString(nil, "OVERLAY", "GameFontHighlight"); t:SetPoint("TOP", 0, -5); t:SetText("|cffd4a017Pint's|r Button Bin")
		local function check(y, label, key)
			local c = CreateFrame("CheckButton", nil, opt, "UICheckButtonTemplate"); c:SetSize(22, 22); c:SetPoint("TOPLEFT", 16, y)
			local l = c:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); l:SetPoint("LEFT", c, "RIGHT", 2, 0); l:SetText(label)
			c:SetScript("OnShow", function(self) self:SetChecked(db[key] and true or false) end)
			c:SetScript("OnClick", function(self) db[key] = self:GetChecked() and true or false end)
		end
		local function stepper(y, label, key, lo, hi, step, fmt, after)
			local l = opt:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); l:SetPoint("TOPLEFT", 20, y - 4); l:SetText(label)
			local m = CreateFrame("Button", nil, opt, "UIPanelButtonTemplate"); m:SetSize(20, 18); m:SetPoint("TOPLEFT", 160, y); m:SetText("-")
			local v = opt:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall"); v:SetPoint("LEFT", m, "RIGHT", 2, 0); v:SetWidth(44)
			local p = CreateFrame("Button", nil, opt, "UIPanelButtonTemplate"); p:SetSize(20, 18); p:SetPoint("LEFT", v, "RIGHT", 2, 0); p:SetText("+")
			local function show() v:SetText((fmt or tostring)(db[key])) end
			local function go(d)
				if InCombatLockdown() then Print("after the fight."); return end
				db[key] = math.max(lo, math.min(hi, math.floor((db[key] + d) * 100 + 0.5) / 100)); show(); if after then after() end; Layout() end
			m:SetScript("OnClick", function() go(-step) end); p:SetScript("OnClick", function() go(step) end)
			opt:HookScript("OnShow", show)
		end
		check(-32, "Close after clicking a button", "closeOnClick")
		check(-54, "Open when the mouse is over the bin", "hover")
		stepper(-84, "Buttons per row", "columns", 1, 12, 1)
		stepper(-108, "Spacing", "cell", 26, 48, 1)
		stepper(-132, "Size", "scale", 0.5, 2, 0.05, function(x) return math.floor(x * 100 + 0.5) .. "%" end, function() bin:SetScale(db.scale); panel:SetScale(db.scale) end)
		local scan = CreateFrame("Button", nil, opt, "UIPanelButtonTemplate"); scan:SetSize(120, 22); scan:SetPoint("TOPLEFT", 16, -164); scan:SetText("Look again")
		scan:SetScript("OnClick", function() local n = BIN.Scan() or 0; Print(n > 0 and ("collected " .. n .. " more.") or "no new buttons found.") end)
		local reset = CreateFrame("Button", nil, opt, "UIPanelButtonTemplate"); reset:SetSize(120, 22); reset:SetPoint("LEFT", scan, "RIGHT", 8, 0); reset:SetText("Reset position")
		reset:SetScript("OnClick", function() if InCombatLockdown() then Print("after the fight."); return end; db.pos = nil; bin:ClearAllPoints(); bin:SetPoint("TOPRIGHT", Minimap, "BOTTOMLEFT", 6, 6); Layout() end)
		local help = opt:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall"); help:SetPoint("TOPLEFT", 16, -196); help:SetWidth(268); help:SetJustifyH("LEFT")
		help:SetText("/pmb list - what's collected\n/pmb ignore <name>  /pmb include <name> - by button name (hover it with /fstack to see its name)")
		opt:Hide()
	end
	opt:SetShown(not opt:IsShown())
end

---------------------------------------------------------------- slash
SLASH_PINTSBUTTONBIN1 = "/pmb"
SLASH_PINTSBUTTONBIN2 = "/pintsbuttonbin"
SlashCmdList.PINTSBUTTONBIN = function(msg)
	local cmd, arg = (msg or ""):match("^%s*(%S*)%s*(.-)%s*$")
	cmd = (cmd or ""):lower()
	if cmd == "include" and arg ~= "" then db.include[arg] = true; db.ignore[arg] = nil; BIN.Scan(); Print("will collect " .. arg .. ".")
	elseif cmd == "uninclude" and arg ~= "" then db.include[arg] = nil; Release(arg); Print("no longer collecting " .. arg .. " by name.")
	elseif cmd == "unincludeall" then for n in pairs(db.include) do Release(n) end; wipe(db.include); Print("cleared the include list.")
	elseif cmd == "ignore" and arg ~= "" then db.ignore[arg] = true; db.include[arg] = nil; Release(arg); Print(arg .. " stays on the minimap.")
	elseif cmd == "unignore" and arg ~= "" then db.ignore[arg] = nil; BIN.Scan(); Print(arg .. " can be collected again.")
	elseif cmd == "unignoreall" then wipe(db.ignore); BIN.Scan(); Print("cleared the ignore list.")
	elseif cmd == "list" then
		local c = {}; for n in pairs(collected) do c[#c + 1] = n end; table.sort(c)
		Print("collected (" .. #c .. "): " .. (#c > 0 and table.concat(c, ", ") or "none"))
		local i = {}; for n in pairs(db.include) do i[#i + 1] = n end
		local g = {}; for n in pairs(db.ignore) do g[#g + 1] = n end
		if #i > 0 then Print("included by name: " .. table.concat(i, ", ")) end
		if #g > 0 then Print("ignored: " .. table.concat(g, ", ")) end
	elseif cmd == "diag" then
		-- hover a collected button (panel open) and type /pmb diag: says what's under the mouse and how each button is set
		local foci = GetMouseFoci and GetMouseFoci() or { GetMouseFocus and GetMouseFocus() }
		for _, f in ipairs(foci) do if f then Print("under the mouse: " .. tostring(f.GetName and f:GetName() or "?") .. " (" .. tostring(f.GetFrameStrata and f:GetFrameStrata()) .. " " .. tostring(f.GetFrameLevel and f:GetFrameLevel()) .. ")") end end
		for n, b in pairs(collected) do
			Print(("%s: shown %s mouse %s strata %s level %d alpha %.2f/%.2f"):format(n, tostring(b:IsVisible()), tostring(b.IsMouseEnabled and b:IsMouseEnabled()),
				b:GetFrameStrata(), b:GetFrameLevel(), b:GetAlpha(), b:GetEffectiveAlpha()))
		end
	elseif cmd == "ring" then
		local function N(f) return f and ((f.GetDebugName and f:GetDebugName()) or (f.GetName and f:GetName()) or "unnamed") or "not found" end
		local r = BIN.ring or {}
		local h = {}; for _, f in ipairs(r.header or {}) do h[#h + 1] = N(f) end
		Print("ring layout " .. (db.ringLayout ~= false and "on" or "off") .. (r.why and (" - " .. r.why) or ""))
		Print("bar pieces moved: " .. (#h > 0 and table.concat(h, ", ") or "none"))
		local l = {}; for _, x in ipairs(r.level or {}) do l[#l + 1] = N(x[1]) end
		Print("kept level with the zone: " .. (#l > 0 and table.concat(l, ", ") or "none"))
		Print("mail: " .. N(r.mail) .. "   moon: " .. N(r.moon))
	elseif cmd == "ringoff" or cmd == "ringon" then db.ringLayout = (cmd == "ringon"); if db.ringLayout then BIN.RingLayout() end; Print("minimap ring layout " .. (db.ringLayout and "on." or "off - /reload to put the minimap back."))
	elseif cmd == "options" or cmd == "" then BIN.ToggleOptions()
	elseif cmd == "off-mbb" then local off = (C_AddOns and C_AddOns.DisableAddOn) or DisableAddOn; pcall(off, "MinimapButtonButton"); Print("MinimapButtonButton switched off - /reload to finish.")
	else Print("/pmb - options   /pmb list   /pmb include|uninclude|ignore|unignore <name>   /pmb unincludeall|unignoreall") end
end

---------------------------------------------------------------- events
local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED"); ev:RegisterEvent("PLAYER_LOGIN"); ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:SetScript("OnEvent", function(_, e, a1)
	if e == "ADDON_LOADED" then
		if a1 == ADDON then
			PintsButtonBinDB = PintsButtonBinDB or {}
			db = PintsButtonBinDB
			for k, v in pairs(DEFAULTS) do if db[k] == nil then db[k] = (type(v) == "table") and {} or v end end
		elseif bin then
			C_Timer.After(1, BIN.Scan)     -- an add-on loaded later may add a button
		end
	elseif e == "PLAYER_LOGIN" then
		Build()
		-- add-ons make their buttons at different times; look a few times
		for _, t in ipairs({ 0.5, 3, 10, 30 }) do C_Timer.After(t, BIN.Scan) end
	elseif e == "PLAYER_REGEN_ENABLED" then
		BIN.Scan()
		if layoutAfterCombat then layoutAfterCombat = nil; Layout() end
	end
end)
---------------------------------------------------------------- the minimap's bar and buttons on its ring
-- (WoW Forever) the bar above the minimap - zone name, clock, calendar, search - comes down to sit across the top of
-- the ring, and the mail icon sits on the ring opposite the moon button, level with it.
-- The pieces are found by where they are, not by name (the frame names differ between game versions): everything of
-- the minimap cluster's that sits above the ring is the bar; the moon is the round button on the ring at about half
-- past one. The minimap itself is held where it is first (on the modern client it hangs from the bar). Out of combat
-- only; anything the game moves back is put back on the ring. /pmb ring says what was moved; /pmb ringoff, ringon.
local pinned, placing = {}, false
local function Scale(f) return (f.GetEffectiveScale and f:GetEffectiveScale()) or (f:GetParent() and f:GetParent():GetEffectiveScale()) or 1 end
local function Pin(f, place)
	if not f or (f.IsForbidden and f:IsForbidden()) then return end
	pinned[f] = place
	placing = true; pcall(function() f:ClearAllPoints(); place(f) end); placing = false
	if not f.pintsPinHook then
		f.pintsPinHook = true
		hooksecurefunc(f, "SetPoint", function(self)
			if placing or not pinned[self] or db.ringLayout == false then return end
			C_Timer.After(0, function()
				if InCombatLockdown() or not pinned[self] then return end
				placing = true; pcall(function() self:ClearAllPoints(); pinned[self](self) end); placing = false
			end)
		end)
	end
end
-- hold f at a spot given in screen pixels, measured from the minimap's bottom-left corner (keeping its size)
local function PinAt(f, sx, sy)
	local w, h = f:GetSize()
	Pin(f, function(x)
		local fs = Scale(x)
		x:SetPoint("CENTER", Minimap, "BOTTOMLEFT", sx / fs, sy / fs)
		if w and w > 0 and h and h > 0 then x:SetSize(w, h) end
	end)
end
local function Center(f)   -- screen pixels from the minimap's bottom-left
	local x, y = f:GetCenter()
	if not x then return end
	local fs, ms = Scale(f), Minimap:GetEffectiveScale()
	return x * fs - Minimap:GetLeft() * ms, y * fs - Minimap:GetBottom() * ms
end
local function RingXY(clock)   -- a spot on the ring, screen pixels from the minimap's bottom-left
	local ms = Minimap:GetEffectiveScale()
	local w = Minimap:GetWidth() * ms
	local r = w / 2 + 6 * ms
	local a = math.rad(90 - clock * 30)
	return w / 2 + r * math.cos(a), Minimap:GetHeight() * ms / 2 + r * math.sin(a)
end
BIN.ring = {}
function BIN.RingLayout()
	if not (db and Minimap and MinimapCluster) or db.ringLayout == false then return end
	if type(issecretvalue) ~= "function" then return end      -- (WoW Forever only: Classic Era keeps its minimap)
	if InCombatLockdown() then BIN.ringWait = true; return end
	if not (Minimap:GetLeft() and Minimap:GetWidth() > 0) then return end
	local ring = BIN.ring
	local ms = Minimap:GetEffectiveScale()
	local W, H = Minimap:GetWidth() * ms, Minimap:GetHeight() * ms
	local skip = { [Minimap] = true, [_G.PintsButtonBinButton or Minimap] = true }
	-- the mail icon
	ring.mail = ring.mail or (MinimapCluster.IndicatorFrame and MinimapCluster.IndicatorFrame.MailFrame) or _G.MiniMapMailFrame or MinimapCluster.MailFrame
	-- the moon: the game's day/night button (GameTimeFrame) when it's a round button on the ring, else whatever round
	-- button sits on the ring at about half past one
	local gt = _G.GameTimeFrame
	if not ring.moon and gt and gt:IsVisible() and not (gt.IsForbidden and gt:IsForbidden()) then
		local gx, gy = Center(gt)
		local gw, gh = gt:GetSize()
		if gx and gy < H + 10 * ms and gw and math.abs(gw - gh) < 10 then ring.moon = gt end
	end
	if not ring.moon then
		local best, bestD
		for _, h in ipairs({ Minimap, MinimapCluster, MinimapBackdrop }) do
			for _, f in ipairs(h and { h:GetChildren() } or {}) do
				if not skip[f] and f ~= ring.mail and f:IsVisible() and not (f.IsForbidden and f:IsForbidden()) then
					local fw, fh = f:GetSize()
					local x, y = Center(f)
					if x and fw and fw * Scale(f) >= 16 and fw * Scale(f) <= 60 and math.abs(fw - fh) < 10 then
						local dx, dy = x - W / 2, y - H / 2
						local dist, ang = math.sqrt(dx * dx + dy * dy), math.deg(math.atan2(dy, dx))
						if dist > W / 2 - 14 * ms and dist < W / 2 + 40 * ms and ang > 15 and ang < 75 then
							if not bestD or math.abs(ang - 45) < bestD then best, bestD = f, math.abs(ang - 45) end
						end
					end
				end
			end
		end
		ring.moon = best
	end
	-- the bar: the cluster's pieces above the top of the ring (not the mail icon), first time only
	if not ring.header then
		ring.header = {}
		local zt = MinimapCluster.ZoneTextButton or _G.MinimapZoneTextButton
		local function Above(f)
			if skip[f] or f == ring.mail or f == ring.moon or (f.IsForbidden and f:IsForbidden()) then return false end
			if f.IsVisible and not f:IsVisible() then return false end
			local x, y = Center(f)
			return x and y > H + 2 and x > -W * 0.5 and x < W * 1.5
		end
		for _, f in ipairs({ MinimapCluster:GetChildren() }) do
			-- (a holder of several indicators - the mail among them - stays: only the mail moves)
			if Above(f) and not (ring.mail and ring.mail:GetParent() == f) then ring.header[#ring.header + 1] = f end
		end
		for _, r in ipairs({ MinimapCluster:GetRegions() }) do if Above(r) then ring.header[#ring.header + 1] = r end end
		local zx, zy = zt and Center(zt)
		if not zy then
			-- (no zone line found: the bar is the highest piece)
			for _, f in ipairs(ring.header) do local _, y = Center(f); if y and (not zy or y > zy) then zy = y end end
		end
		if not zy then ring.why = "no bar found above the minimap"; return end
		-- the zone line sits on top of the ring (the ring's frame reaches ~10 pixels past the map)
		ring.drop = zy - (H + 15 * ms)
		-- every small button level with the zone line before the move (search, clock, calendar - wherever they hang
		-- from), so they can be kept level with it after
		local level, seen = {}, {}
		local function Walk(f, depth)
			for _, c in ipairs({ f:GetChildren() }) do
				if not seen[c] and c ~= Minimap and c ~= ring.mail and c ~= ring.moon and not (c.IsForbidden and c:IsForbidden()) then
					seen[c] = true
					if c:IsVisible() then
						local cw = c:GetWidth() * Scale(c)
						local cx, cy = Center(c)
						if cx and cw <= 60 * ms and math.abs(cy - zy) < 14 * ms then level[#level + 1] = { c, cx, cy } end
					end
					if depth < 3 then Walk(c, depth + 1) end
				end
			end
		end
		Walk(MinimapCluster, 1)
		ring.level = level
		-- (everything measured before the minimap moves: asking where a frame is after it moved gives the new spot)
		local spots = {}
		for _, f in ipairs(ring.header) do local fx, fy = Center(f); if fx then spots[#spots + 1] = { f, fx, fy } end end
		if ring.moon then ring.moonAt = { Center(ring.moon) } end
		-- the minimap is held by the cluster rather than by the bar, and raised by as much as the bar came down: the bar
		-- stays at its old height (just under Pint's Panel) and the ring comes up to meet it
		local x, y = Minimap:GetCenter(); local cx, cy = MinimapCluster:GetCenter()
		local cs = MinimapCluster:GetEffectiveScale()
		local ox, oy = (x * ms - cx * cs) / ms, (y * ms - cy * cs) / ms + ring.drop / ms
		Pin(Minimap, function(f) f:SetPoint("CENTER", MinimapCluster, "CENTER", ox, oy) end)
		for _, sp in ipairs(spots) do PinAt(sp[1], sp[2], sp[3] - ring.drop) end
		for _, l in ipairs(level) do PinAt(l[1], l[2], l[3] - ring.drop) end
	end
	-- the moon at half past one, the mail opposite it at half past ten
	if ring.moon then local x, y = RingXY(1.5); PinAt(ring.moon, x, y) end
	if ring.mail then local x, y = RingXY(10.5); PinAt(ring.mail, x, y) end
	ring.why = nil
end
do
	local rf = CreateFrame("Frame")
	rf:RegisterEvent("PLAYER_ENTERING_WORLD"); rf:RegisterEvent("PLAYER_REGEN_ENABLED")
	rf:SetScript("OnEvent", function(_, e)
		if e == "PLAYER_REGEN_ENABLED" then if BIN.ringWait then BIN.ringWait = nil; BIN.RingLayout() end return end
		-- (the game finishes laying out the minimap a moment after logging in)
		C_Timer.After(2, BIN.RingLayout)
	end)
end
