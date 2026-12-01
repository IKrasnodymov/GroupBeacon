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
-- a bubble on. Originals are saved and put back when the addon is turned off.
------------------------------------------------------------------------------
local FRIENDLY_CVARS = { "nameplateShowFriends", "nameplateShowFriendlyPlayers", "nameplateShowAll" }
local RANGE_CVAR, RANGE_VALUE = "nameplateMaxDistance", "60"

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
  if active and (db.keepInInstance or not InGroupInstance()) then
    for _, name in ipairs(FRIENDLY_CVARS) do wanted[name] = "1" end
  end
  if active and db.farPlates then wanted[RANGE_CVAR] = RANGE_VALUE end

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
  Apply(RANGE_CVAR)
end

function ns.ApplyCVars()
  if not ns.OutOfCombat("cvars", ApplyCVars) then ns.Print(L.combat) end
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

local function CreateBubble()
  local f = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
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

local function GroupTokenFor(unit)
  if IsInRaid() then
    for i = 1, 40 do
      local t = "raid" .. i
      if ns.IsTrue(UnitIsUnit, unit, t) then return t end
    end
  else
    for i = 1, 4 do
      local t = "party" .. i
      if ns.IsTrue(UnitIsUnit, unit, t) then return t end
    end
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
  b.icon:ClearAllPoints()
  if b.icon:IsShown() then
    b.icon:SetPoint("LEFT", b, "LEFT", x, 0)
    x = x + 16 + 3
  end
  b.name:ClearAllPoints()
  b.name:SetPoint("LEFT", b, "LEFT", x, 0)
  local width = x + TextWidth(b.name, 80)
  b.dist:ClearAllPoints()
  local dw = b.dist:IsShown() and TextWidth(b.dist, 0) or 0
  if dw > 0 then
    b.dist:SetPoint("LEFT", b.name, "RIGHT", 6, 0)
    width = width + 6 + dw
  end
  b:SetWidth(math.max(40, width + 8))
end

local function UpdateDistance(b)
  if not ns.db.distance then
    b.dist:Hide()
    return
  end
  local dist = ns.Locate(b.groupUnit)
  local text, r, g, bl = ns.DistanceText(b.groupUnit, dist)
  b.dist:SetText(text)
  b.dist:SetTextColor(r, g, bl)
  b.dist:SetShown(text ~= "")
end

local function Paint(b, unit)
  local r, g, bl = ns.ClassColor(unit)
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
  b:SetScale(ns.db.scale)
  UpdateDistance(b)
  Layout(b)
end

local function BlizzName(plate)
  local uf = plate.UnitFrame
  if not uf or (uf.IsForbidden and uf:IsForbidden()) then return nil end
  local fs = uf.name or uf.Name
  if type(fs) == "table" and fs.SetAlpha then return fs end
end

local function Release(plate)
  local b = bubbles[plate]
  if not b then return end
  b.pulse:Stop()
  b:Hide()
  b:SetParent(UIParent)
  b:ClearAllPoints()
  bubbles[plate] = nil
  table.insert(pool, b)
  local name = BlizzName(plate)
  if name and name.SetAlpha then pcall(name.SetAlpha, name, 1) end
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
    return
  end
  local b = bubbles[plate]
  if not b then
    b = table.remove(pool) or CreateBubble()
    b:SetParent(plate)
    if b.SetIgnoreParentAlpha then b:SetIgnoreParentAlpha(true) end  -- stay bright behind walls
    b:ClearAllPoints()
    b:SetPoint("BOTTOM", plate, "TOP", 0, 4)
    b:Show()
    b.pulse:Play()
    bubbles[plate] = b
  end
  b.unit = unit
  b.groupUnit = GroupTokenFor(unit)
  Paint(b, unit)
  local name = BlizzName(plate)
  if name and name.SetAlpha then pcall(name.SetAlpha, name, ns.db.hideBlizzName and 0 or 1) end
end

-- Is there a bubble for this group unit inside the screen right now?
function ns.BubbleOnScreen(groupUnit)
  for _, b in pairs(bubbles) do
    if b.groupUnit and b:IsVisible() and ns.IsTrue(UnitIsUnit, b.groupUnit, groupUnit) then
      local ok, x, y = pcall(b.GetCenter, b)
      if not ok or x == nil or ns.IsSecret(x) then return true end
      local s = b:GetEffectiveScale() / UIParent:GetEffectiveScale()
      x, y = x * s, y * s
      return x > 0 and y > 0 and x < UIParent:GetWidth() and y < UIParent:GetHeight()
    end
  end
  return false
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
  Release(C_NamePlate.GetNamePlateForUnit(unit))
end)
ns.On("PLAYER_ENTERING_WORLD", function()   -- also fires entering/leaving instances
  C_Timer.After(0.5, function()
    ns.ApplyCVars()
    RefreshAll()
  end)
end)
ns.On("ZONE_CHANGED_NEW_AREA", function() ns.ApplyCVars() end)
ns.On("GROUP_ROSTER_UPDATE", RefreshAll)
ns.On("RAID_TARGET_UPDATE", RefreshAll)
ns.On("PARTY_LEADER_CHANGED", RefreshAll)
ns.On("PLAYER_TARGET_CHANGED", function() if ns.db and ns.db.test then RefreshAll() end end)
-- Live distance, death and raid-mark changes in the bubbles.
C_Timer.NewTicker(0.25, function()
  if not ns.db or not ns.db.enabled then return end
  for _, b in pairs(bubbles) do
    if b.unit then
      local ok, err = pcall(Paint, b, b.unit)
      if not ok then geterrorhandler()(err) end
    end
  end
end)
