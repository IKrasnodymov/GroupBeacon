-- GroupBeacon: name bubbles hung on friendly nameplates.
-- Nameplates exist for every unit within nameplate range, even behind walls;
-- the game only fades them. Our bubble ignores that fade, so allies stay
-- visible through walls and terrain.
local _, ns = ...
local L = ns.L

local RAID_ICONS = "Interface\\TargetingFrame\\UI-RaidTargetingIcons"
local LEADER_ICON = "Interface\\GroupFrame\\UI-Group-LeaderIcon"

------------------------------------------------------------------------------
-- CVars: friendly nameplates must be on, otherwise there is nothing to hang
-- a bubble on. They are turned on only while you are in a group (or in test
-- mode); originals are saved and put back when you leave the group or turn
-- the addon off.
------------------------------------------------------------------------------
local FRIENDLY_CVARS = { "nameplateShowFriends", "nameplateShowFriendlyPlayers", "nameplateShowAll" }
local RANGE_CVARS = { "nameplateMaxDistance", "nameplatePlayerMaxDistance" }

local GetCVarValue = (C_CVar and C_CVar.GetCVar) or GetCVar
local SetCVarValue = (C_CVar and C_CVar.SetCVar) or SetCVar

local function InGroupInstance()
  local inInstance, kind = IsInInstance()
  return inInstance and (kind == "party" or kind == "raid" or kind == "scenario")
end

local function ApplyCVars()
  local db = ns.db
  local wanted = {}
  local active = db.enabled and db.bubbles
  local needed = IsInGroup() or db.test
  if active and needed and (db.keepInInstance or not InGroupInstance()) then
    for _, name in ipairs(FRIENDLY_CVARS) do wanted[name] = "1" end
  end
  if active and needed and db.farPlates then
    for _, name in ipairs(RANGE_CVARS) do
      local original = tonumber(db.cvarRestore[name] or GetCVarValue(name) or "")
      if original and original < 60 then wanted[name] = "60" end
    end
  end

  local function Apply(name)
    local current = GetCVarValue(name)
    if current == nil then return end            -- this client has no such CVar
    local want = wanted[name]
    if want then
      if current ~= want then
        if db.cvarRestore[name] == nil then db.cvarRestore[name] = current end
        pcall(SetCVarValue, name, want)
      end
    elseif db.cvarRestore[name] ~= nil then
      pcall(SetCVarValue, name, db.cvarRestore[name])
      db.cvarRestore[name] = nil
    end
  end
  for _, name in ipairs(FRIENDLY_CVARS) do Apply(name) end
  for _, name in ipairs(RANGE_CVARS) do Apply(name) end
end

function ns.ApplyCVars(quiet)
  if not ns.OutOfCombat("cvars", ApplyCVars) and not quiet then ns.Print(L.combat) end
end

-- Did we turn friendly plates on ourselves? Then the player never asked to
-- see strangers' plates, and those stay invisible: only the group is marked.
local function ForcedFriendly()
  local r = ns.db.cvarRestore
  return r.nameplateShowFriends == "0" or r.nameplateShowFriendlyPlayers == "0"
end

------------------------------------------------------------------------------
-- Bubble widget
------------------------------------------------------------------------------
local bubbles = {}   -- plate -> bubble
local pool = {}

local BACKDROP = {
  bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
  edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
  edgeSize = 12,
  insets = { left = 3, right = 3, top = 3, bottom = 3 },
}

-- A bubble: (class) [raid icon] Name  23 yd, a thin health line along the
-- bottom and a tail pointing down at the character.
function ns.NewBubble(parent)
  local f = CreateFrame("Frame", nil, parent or UIParent, "BackdropTemplate")
  f:EnableMouse(false)
  f:SetBackdrop(BACKDROP)
  f:SetBackdropColor(0.04, 0.04, 0.07, 0.85)
  f:SetHeight(22)

  -- Soft pulsing glow behind the bubble: easy to spot in a crowd.
  f.glow = f:CreateTexture(nil, "BACKGROUND", nil, -8)
  f.glow:SetTexture(ns.MEDIA .. "Glow")
  f.glow:SetPoint("TOPLEFT", -18, 14)
  f.glow:SetPoint("BOTTOMRIGHT", 18, -16)
  f.glow:SetBlendMode("ADD")
  local pulse = f.glow:CreateAnimationGroup()
  pulse:SetLooping("BOUNCE")
  local a = pulse:CreateAnimation("Alpha")
  a:SetFromAlpha(0.25)
  a:SetToAlpha(0.7)
  a:SetDuration(1.1)
  a:SetSmoothing("IN_OUT")
  f.pulse = pulse

  -- Speech-bubble tail pointing at the character.
  f.tail = f:CreateTexture(nil, "ARTWORK")
  f.tail:SetTexture(ns.MEDIA .. "Tail")
  f.tail:SetSize(16, 8)
  f.tail:SetPoint("TOP", f, "BOTTOM", 0, 3)

  -- Health bar under the name: the bubble is the ally's whole nameplate now,
  -- Blizzard's own plate is hidden underneath.
  f.health = CreateFrame("StatusBar", nil, f)
  f.health:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
  f.health:SetStatusBarColor(0.2, 0.85, 0.3, 1)
  f.health:SetMinMaxValues(0, 1)
  f.health:SetValue(1)
  f.health:SetHeight(5)
  f.health:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 20, 5)
  f.health:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -6, 5)
  f.health.bg = f.health:CreateTexture(nil, "BACKGROUND")
  f.health.bg:SetAllPoints()
  f.health.bg:SetColorTexture(0, 0, 0, 0.7)

  -- Class icon in a ring, sitting on the left edge of the bubble.
  f.badge = ns.CreateClassBadge(f, 24)
  f.badge.icon:SetPoint("CENTER", f, "LEFT", 4, 0)

  f.icon = f:CreateTexture(nil, "OVERLAY")
  f.icon:SetTexture(RAID_ICONS)
  f.icon:SetSize(16, 16)

  f.leader = f:CreateTexture(nil, "OVERLAY")
  f.leader:SetTexture(LEADER_ICON)
  f.leader:SetSize(12, 12)
  f.leader:SetPoint("BOTTOM", f.badge.icon, "TOP", 0, -2)

  f.name = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  f.name:SetShadowOffset(1, -1)
  f.name:SetShadowColor(0, 0, 0, 1)
  f.name:SetWordWrap(false)

  f.dist = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  f.dist:SetShadowOffset(1, -1)
  return f
end

local function GroupTokens()
  local list = {}
  if IsInRaid() then
    for i = 1, GetNumGroupMembers() do list[#list + 1] = "raid" .. i end
  else
    for i = 1, 4 do list[#list + 1] = "party" .. i end
  end
  return list
end
ns.GroupTokens = GroupTokens

local function PlateFor(unit)
  if not (C_NamePlate and C_NamePlate.GetNamePlateForUnit) then return nil end
  local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, unit)
  if ok and plate and not ns.IsSecret(plate) then return plate end
end

-- partyN / raidN for a nameplate unit. Asking the game for each group member's
-- plate is the most reliable match; UnitIsUnit / GUID / name are fallbacks.
local function GroupTokenFor(unit, plate)
  local tokens = GroupTokens()
  if plate then
    for _, t in ipairs(tokens) do
      if PlateFor(t) == plate then return t end
    end
  end
  local guid = ns.Safe(UnitGUID, unit)
  local name = ns.Safe(GetUnitName, unit, true)
  for _, t in ipairs(tokens) do
    if ns.IsTrue(UnitIsUnit, unit, t) then return t end
    if guid and ns.Safe(UnitGUID, t) == guid then return t end
    if name and ns.Safe(GetUnitName, t, true) == name then return t end
  end
  return unit
end

local function SetRaidIcon(tex, index)
  if not index or ns.IsSecret(index) or index < 1 or index > 8 then
    tex:Hide()
    return false
  end
  local col, row = (index - 1) % 4, math.floor((index - 1) / 4)
  tex:SetTexCoord(col * 0.25, (col + 1) * 0.25, row * 0.25, (row + 1) * 0.25)
  tex:Show()
  return true
end

local function TextWidth(fs, fallback)
  local ok, w = pcall(fs.GetStringWidth, fs)
  if ok and w and not ns.IsSecret(w) and w > 0 then return w end
  return fallback
end

-- Lay out (class) [raid icon] Name  23 yd
local function Layout(b)
  local x = 22                       -- room for the class badge on the left edge
  local withBar = b.health:IsShown()
  local row = withBar and 4 or 0     -- text row sits above the health bar
  b:SetHeight(withBar and 30 or 22)
  b.icon:ClearAllPoints()
  if b.icon:IsShown() then
    b.icon:SetPoint("LEFT", b, "LEFT", x, row)
    x = x + 16 + 3
  end
  b.name:ClearAllPoints()
  b.name:SetPoint("LEFT", b, "LEFT", x, row)
  local width = x + TextWidth(b.name, 80)
  b.dist:ClearAllPoints()
  local dw = b.dist:IsShown() and TextWidth(b.dist, 0) or 0
  if dw > 0 then
    b.dist:SetPoint("LEFT", b.name, "RIGHT", 6, 0)
    width = width + 6 + dw
  end
  b:SetWidth(math.max(40, width + 8))
end

local function UpdateDistance(b, groupUnit, sample)
  if not ns.db.distance then
    b.dist:Hide()
    return
  end
  local text, r, g, bl = ns.DistanceText(groupUnit, sample.dist, sample.trend)
  b.dist:SetText(text)
  b.dist:SetTextColor(r, g, bl)
  b.dist:SetShown(text ~= "")
end

-- Health values may be secrets in combat; a StatusBar accepts them as they are.
local function UpdateHealth(b, unit, dead)
  if not ns.db.health or dead then
    b.health:Hide()
    return
  end
  local okMax, max = pcall(UnitHealthMax, unit)
  local okCur, cur = pcall(UnitHealth, unit)
  if not (okMax and okCur and max and cur) then
    b.health:Hide()
    return
  end
  if not pcall(b.health.SetMinMaxValues, b.health, 0, max) or not pcall(b.health.SetValue, b.health, cur) then
    b.health:Hide()
    return
  end
  b.health:Show()
end

-- Paint bubble b for unit (any token); groupUnit (partyN/raidN) is used for distance.
function ns.PaintBubble(b, unit, groupUnit)
  groupUnit = groupUnit or unit
  local sample = ns.Sample(groupUnit)
  b:SetShown(not sample.hidden)
  if sample.hidden then return end
  local favorite, r, g, bl = ns.Style(groupUnit)
  local dead = ns.IsTrue(UnitIsDeadOrGhost, unit) or ns.Safe(UnitIsConnected, unit) == false
  if dead then r, g, bl = r * 0.5, g * 0.5, bl * 0.5 end
  b.name:SetText(UnitName(unit))          -- may be a secret value: SetText accepts it
  b.name:SetTextColor(r, g, bl)
  b:SetBackdropBorderColor(r, g, bl, 1)
  b.tail:SetVertexColor(r, g, bl, 1)
  b.glow:SetVertexColor(r, g, bl)
  ns.SetClassBadge(b.badge, unit, r, g, bl, dead)
  SetRaidIcon(b.icon, ns.Safe(GetRaidTargetIndex, unit))
  b.leader:SetShown(ns.IsTrue(UnitIsGroupLeader, unit))
  local scale = ns.db.scale
  if ns.db.smart and sample.dist then
    scale = scale * (.85 + .35 * math.min(sample.dist / 40, 1))
  end
  b:SetScale(scale * (favorite and 1.25 or 1))
  b:SetAlpha(ns.db.opacity)
  UpdateDistance(b, groupUnit, sample)
  UpdateHealth(b, unit, dead)
  Layout(b)
end

------------------------------------------------------------------------------
-- Blizzard's own plate under the bubble (name + health bar + level): hidden
-- for group members so there is one marker per ally, not two.
------------------------------------------------------------------------------
local function BlizzFrame(plate)
  local uf = plate and plate.UnitFrame
  if type(uf) ~= "table" or not uf.SetAlpha then return nil end
  if uf.IsForbidden and uf:IsForbidden() then return nil end
  return uf
end

local hiddenFrames, hooked = {}, {}

-- If Blizzard fades its plate back in, put it out again right away.
local function HookAlpha(uf)
  if hooked[uf] or not hooksecurefunc then return end
  hooked[uf] = true
  local busy = false
  hooksecurefunc(uf, "SetAlpha", function(self, a)
    if busy or not hiddenFrames[self] or ns.IsSecret(a) or a == 0 then return end
    busy = true
    pcall(self.SetAlpha, self, 0)
    busy = false
  end)
end

local function SetBlizzHidden(plate, hidden)
  local uf = BlizzFrame(plate)
  if not uf then return end
  hiddenFrames[uf] = hidden and true or nil
  if hidden then HookAlpha(uf) end
  local want = hidden and 0 or 1
  local ok, cur = pcall(uf.GetAlpha, uf)
  if ok and not ns.IsSecret(cur) and cur == want then return end
  pcall(uf.SetAlpha, uf, want)
end

local function Release(plate)
  local b = bubbles[plate]
  if not b then return end
  b.pulse:Stop()
  b:Hide()
  b:SetParent(UIParent)
  b:ClearAllPoints()
  b.anchor, b.plate, b.unit, b.groupUnit = nil, nil, nil, nil
  bubbles[plate] = nil
  table.insert(pool, b)
  SetBlizzHidden(plate, false)
end

local function ShouldShow(unit)
  local db = ns.db
  if not db or not db.enabled then return false end
  if db.test and ns.IsTrue(UnitIsUnit, unit, "target") then return true end
  return db.bubbles and ns.IsGroupMate(unit)
end

local function UpdatePlate(plate, unit)
  if not plate or (plate.IsForbidden and plate:IsForbidden()) then return end
  unit = unit or plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
  local ok, show = pcall(ShouldShow, unit)
  if not (ok and show) then
    Release(plate)
    local hide = ns.db and ns.db.enabled and ForcedFriendly()
      and unit and not ns.IsTrue(UnitCanAttack, "player", unit)
    SetBlizzHidden(plate, hide)
    return
  end
  local b = bubbles[plate]
  if not b then
    b = table.remove(pool) or ns.NewBubble()
    b:SetParent(plate)
    if b.SetIgnoreParentAlpha then b:SetIgnoreParentAlpha(true) end  -- stay bright behind walls
    b:Show()
    b.pulse:Play()
    bubbles[plate] = b
  end
  -- With Blizzard's plate hidden the bubble takes its exact place; otherwise
  -- it sits above it.
  local anchor = ns.db.hideBlizzName and "CENTER" or "TOP"
  if b.anchor ~= anchor then
    b:ClearAllPoints()
    if anchor == "CENTER" then
      b:SetPoint("CENTER", plate, "CENTER", 0, 4)
    else
      b:SetPoint("BOTTOM", plate, "TOP", 0, 4)
    end
    b.anchor = anchor
  end
  b.plate = plate
  b.unit = unit
  b.groupUnit = GroupTokenFor(unit, plate)
  ns.PaintBubble(b, unit, b.groupUnit)
  SetBlizzHidden(plate, ns.db.hideBlizzName and b:IsShown())
end

------------------------------------------------------------------------------
-- Queries for Pointers.lua
------------------------------------------------------------------------------
-- The bubble that belongs to a group unit (partyN/raidN), if it has one.
function ns.BubbleFor(groupUnit)
  local plate = PlateFor(groupUnit)
  if plate and bubbles[plate] then return bubbles[plate] end
  for _, b in pairs(bubbles) do
    if b.groupUnit == groupUnit then return b end
  end
end

-- Centre of a bubble in UIParent coordinates, or nil when the game hides it.
function ns.BubbleCenter(b)
  if not (b and b:IsVisible()) then return nil end
  local ok, x, y = pcall(b.GetCenter, b)
  if not ok or x == nil or ns.IsSecret(x) or ns.IsSecret(y) then return nil end
  local s = b:GetEffectiveScale() / UIParent:GetEffectiveScale()
  return x * s, y * s
end

-- Is this group unit's bubble on screen? (true when shown but position unknown)
function ns.BubbleOnScreen(groupUnit)
  local b = ns.BubbleFor(groupUnit)
  if not (b and b:IsVisible()) then return false end
  local x, y = ns.BubbleCenter(b)
  if not x then return true end
  return x > 0 and y > 0 and x < UIParent:GetWidth() and y < UIParent:GetHeight()
end

-- Blizzard's plate state for a group unit (for /beacon debug).
function ns.BlizzState(groupUnit)
  local plate = PlateFor(groupUnit)
  if not plate then return "no plate" end
  local uf = plate.UnitFrame
  if type(uf) ~= "table" then return "no unitframe" end
  if uf.IsForbidden and uf:IsForbidden() then return "forbidden" end
  local ok, a = pcall(uf.GetAlpha, uf)
  return (ok and not ns.IsSecret(a) and type(a) == "number") and string.format("alpha %.1f", a) or "alpha ?"
end

function ns.DebugPlates()
  local n = 0
  for _ in pairs(bubbles) do n = n + 1 end
  return n
end

local function RefreshAll()
  if not (C_NamePlate and C_NamePlate.GetNamePlates) then return end
  for plate in pairs(bubbles) do Release(plate) end
  for _, plate in ipairs(C_NamePlate.GetNamePlates()) do UpdatePlate(plate) end
end
ns.RefreshPlates = RefreshAll
table.insert(ns.refreshers, function()
  ns.ApplyCVars()
  RefreshAll()
end)

------------------------------------------------------------------------------
-- Events
------------------------------------------------------------------------------
ns.On("NAME_PLATE_UNIT_ADDED", function(unit)
  UpdatePlate(C_NamePlate.GetNamePlateForUnit(unit), unit)
end)
ns.On("NAME_PLATE_UNIT_REMOVED", function(unit)
  local plate = C_NamePlate.GetNamePlateForUnit(unit)
  Release(plate)
  SetBlizzHidden(plate, false)
end)
ns.On("PLAYER_ENTERING_WORLD", function()   -- also fires entering/leaving instances
  C_Timer.After(0.5, function()
    ns.ApplyCVars()
    RefreshAll()
  end)
end)
ns.On("ZONE_CHANGED_NEW_AREA", function() ns.ApplyCVars() end)
ns.On("GROUP_ROSTER_UPDATE", function()
  ns.ApplyCVars(true)   -- friendly plates on when you join a group, off when you leave
  RefreshAll()
end)
ns.On("RAID_TARGET_UPDATE", RefreshAll)
ns.On("PARTY_LEADER_CHANGED", RefreshAll)
ns.On("PLAYER_TARGET_CHANGED", function() if ns.db and ns.db.test then RefreshAll() end end)
-- Live distance, health, death and raid-mark changes in the bubbles. Blizzard
-- may reset its plate's alpha, so the hide is re-applied here too.
C_Timer.NewTicker(0.25, function()
  if not ns.db or not ns.db.enabled then return end
  for plate, b in pairs(bubbles) do
    if b.unit then
      local ok, err = pcall(ns.PaintBubble, b, b.unit, b.groupUnit)
      if not ok then geterrorhandler()(err) end
      SetBlizzHidden(plate, ns.db.hideBlizzName and b:IsShown())
    end
  end
end)
