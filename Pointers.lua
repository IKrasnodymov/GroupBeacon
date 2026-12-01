-- GroupBeacon: edge-of-screen pointers. Anyone in your group who has no
-- bubble on screen (behind you, off to the side, or too far for a nameplate)
-- gets an arrow on the screen edge pointing their way, with name and distance.
local _, ns = ...
local L = ns.L

local EDGE, EDGE_LABEL = 40, 70   -- distance from the screen edge (pixels), without / with label
local ARROW = 34

local layer = CreateFrame("Frame", "GroupBeaconPointers", UIParent)
layer:SetAllPoints(UIParent)
layer:SetFrameStrata("MEDIUM")
layer:EnableMouse(false)

local pointers = {}  -- unit token -> pointer

local function CreatePointer()
  local p = CreateFrame("Frame", nil, layer)
  p:SetSize(ARROW, ARROW)
  p:EnableMouse(false)

  p.glow = p:CreateTexture(nil, "BACKGROUND")
  p.glow:SetTexture(ns.MEDIA .. "Glow")
  p.glow:SetPoint("CENTER")
  p.glow:SetSize(ARROW * 2, ARROW * 2)
  p.glow:SetBlendMode("ADD")
  local pulse = p.glow:CreateAnimationGroup()
  pulse:SetLooping("BOUNCE")
  local a = pulse:CreateAnimation("Alpha")
  a:SetFromAlpha(0.2)
  a:SetToAlpha(0.65)
  a:SetDuration(0.9)
  a:SetSmoothing("IN_OUT")
  p.pulse = pulse

  -- Class icon in a ring; a small arrow runs around it, pointing at the ally.
  p.badge = ns.CreateClassBadge(p, ARROW, "ARTWORK")
  p.badge.icon:SetPoint("CENTER")

  p.shadow = p:CreateTexture(nil, "OVERLAY", nil, 1)
  p.shadow:SetTexture(ns.MEDIA .. "Arrow")
  p.shadow:SetSize(ARROW * 0.7, ARROW * 0.7)
  p.shadow:SetVertexColor(0, 0, 0, 0.85)

  p.arrow = p:CreateTexture(nil, "OVERLAY", nil, 2)
  p.arrow:SetTexture(ns.MEDIA .. "Arrow")
  p.arrow:SetSize(ARROW * 0.55, ARROW * 0.55)
  p.arrow:SetPoint("CENTER", p.shadow, "CENTER")

  p.label = CreateFrame("Frame", nil, p, "BackdropTemplate")
  p.label:SetBackdrop({
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    edgeSize = 10, insets = { left = 2, right = 2, top = 2, bottom = 2 },
  })
  p.label:SetBackdropColor(0.04, 0.04, 0.07, 0.8)
  p.label:SetHeight(32)

  p.name = p.label:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  p.name:SetPoint("TOP", 0, -4)
  p.name:SetWordWrap(false)
  p.dist = p.label:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  p.dist:SetPoint("BOTTOM", 0, 4)
  return p
end

local function Width(region, fallback)
  local ok, w = pcall(region.GetStringWidth or region.GetWidth, region)
  if ok and w and not ns.IsSecret(w) and w > 0 then return w end
  return fallback
end

-- Place pointer p for a unit `angle` radians from straight ahead (+ = left).
local function Place(p, angle)
  local scale = ns.db.scale
  p:SetScale(scale)
  local w, h = layer:GetWidth() / scale, layer:GetHeight() / scale
  local edge = ns.db.edgeLabel and EDGE_LABEL or EDGE
  local hw, hh = w / 2 - edge, h / 2 - edge
  -- Ahead is the top of the screen, behind is the bottom, left is left.
  local dx, dy = -math.sin(angle), math.cos(angle)
  local t = math.min(hw / math.max(math.abs(dx), 1e-3), hh / math.max(math.abs(dy), 1e-3))
  local x, y = dx * t, dy * t
  p:ClearAllPoints()
  p:SetPoint("CENTER", layer, "CENTER", x, y)
  local orbit = ARROW * 0.88       -- arrow sits just outside the ring
  p.shadow:ClearAllPoints()
  p.shadow:SetPoint("CENTER", p, "CENTER", dx * orbit, dy * orbit)
  p.arrow:SetRotation(angle)
  p.shadow:SetRotation(angle)
  -- Label sits on the screen-centre side of the arrow so it never leaves the screen.
  p.label:SetShown(ns.db.edgeLabel and true or false)
  if not ns.db.edgeLabel then return end
  p.label:ClearAllPoints()
  local lw = Width(p.label, 100) / 2
  p.label:SetPoint("CENTER", p, "CENTER", -dx * (lw + 30), -dy * 48)
end

local function Paint(p, unit, name, r, g, b, distText, dr, dg, db, dim)
  ns.SetClassBadge(p.badge, unit, r, g, b, dim)
  p.arrow:SetVertexColor(r, g, b)
  p.glow:SetVertexColor(r, g, b)
  p.label:SetBackdropBorderColor(r, g, b, 0.9)
  p.name:SetText(name)
  p.name:SetTextColor(r, g, b)
  p.dist:SetText(distText)
  p.dist:SetTextColor(dr, dg, db)
  p.label:SetWidth(math.max(Width(p.name, 80), Width(p.dist, 0)) + 16)
end

local function Acquire(key)
  local p = pointers[key]
  if not p then
    p = CreatePointer()
    pointers[key] = p
  end
  if not p:IsShown() then
    p:Show()
    p.pulse:Play()
  end
  p.seen = true
  return p
end

local function GroupUnits()
  local units = {}
  if IsInRaid() and ns.db.raid then
    for i = 1, GetNumGroupMembers() do
      local u = "raid" .. i
      if not ns.IsTrue(UnitIsUnit, u, "player") then units[#units + 1] = u end
    end
  else
    for i = 1, 4 do units[#units + 1] = "party" .. i end
  end
  return units
end

local function UpdateUnit(unit)
  if not ns.IsTrue(UnitExists, unit) then return end
  if ns.Safe(UnitIsConnected, unit) == false then return end
  if ns.BubbleOnScreen and ns.BubbleOnScreen(unit) then return end
  local dist, angle = ns.Locate(unit)
  if not angle then return end                      -- position hidden by the game
  local r, g, b = ns.ClassColor(unit)
  local text, dr, dg, db = ns.DistanceText(unit, dist)
  local dead = ns.IsTrue(UnitIsDeadOrGhost, unit)
  if dead then r, g, b = r * 0.5, g * 0.5, b * 0.5 end
  local p = Acquire(unit)
  Paint(p, unit, UnitName(unit), r, g, b, text, dr, dg, db, dead)
  Place(p, angle)
end

-- `/маяк test`: a fake ally circling around you, so the look can be checked solo.
local function UpdateDemo()
  local angle = (GetTime() * 0.6) % (2 * math.pi)
  local p = Acquire("demo")
  Paint(p, "player", L.demo, 0.25, 0.78, 0.92, "120 " .. L.yd, 1, 0.45, 0.35)
  Place(p, angle)
end

local elapsed = 0
layer:SetScript("OnUpdate", function(_, delta)
  elapsed = elapsed + delta
  if elapsed < 0.03 then return end
  elapsed = 0
  for _, p in pairs(pointers) do p.seen = false end
  local db = ns.db
  if db and db.enabled and db.edge then
    if IsInGroup() then
      for _, unit in ipairs(GroupUnits()) do
        local ok, err = pcall(UpdateUnit, unit)
        if not ok then geterrorhandler()(err) end
      end
    end
    if db.test then UpdateDemo() end
  end
  for _, p in pairs(pointers) do
    if not p.seen and p:IsShown() then
      p.pulse:Stop()
      p:Hide()
    end
  end
end)
