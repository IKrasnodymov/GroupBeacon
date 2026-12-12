-- Exact bubbles live on nameplates. Other allies get direction indicators.
local _, ns = ...
local L = ns.L

local EDGE, EDGE_LABEL = 40, 70   -- distance from the screen edge (pixels), without / with label
local MAX_TRACK_DISTANCE = 200    -- yards
local ARROW = 34

local layer = CreateFrame("Frame", "GroupBeaconPointers", UIParent)
layer:SetAllPoints(UIParent)
layer:SetFrameStrata("MEDIUM")
layer:EnableMouse(false)

local pointers = {}  -- unit token -> edge pointer
local status = {}    -- unit token -> last decision (for /beacon debug)

------------------------------------------------------------------------------
-- Edge pointer widget
------------------------------------------------------------------------------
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
local function Place(p, angle, slot, count)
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
  if ns.db.fixedPointers then
    -- Keep the icon still while the player turns. Wrap large raids into rows.
    local cell = ns.db.edgeLabel and 152 or 88
    local columns = math.max(1, math.floor(w * 0.8 / cell))
    local row = math.floor((slot - 1) / columns)
    local inRow = math.min(columns, count - row * columns)
    x = ((slot - 1) % columns - (inRow - 1) / 2) * cell
    p:SetPoint("CENTER", layer, "TOP", x, -48 - row * (ns.db.edgeLabel and 124 or 88))
  else
    p:SetPoint("CENTER", layer, "CENTER", x, y)
  end
  local orbit = ARROW * 0.88       -- arrow sits just outside the ring
  p.shadow:ClearAllPoints()
  p.shadow:SetPoint("CENTER", p, "CENTER", dx * orbit, dy * orbit)
  p.arrow:SetRotation(angle)
  p.shadow:SetRotation(angle)
  -- Label sits on the screen-centre side of the arrow so it never leaves the screen.
  p.label:SetShown(ns.db.edgeLabel and true or false)
  if not ns.db.edgeLabel then return end
  p.label:ClearAllPoints()
  if ns.db.fixedPointers then
    p.label:SetPoint("TOP", p, "CENTER", 0, -44)
    return
  end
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

local pending = {}

local function UpdateUnit(unit)
  if ns.BubbleOnScreen(unit) then
    status[unit] = "bubble"
    return
  end
  local dist, angle = ns.Locate(unit)
  if dist and dist > MAX_TRACK_DISTANCE then
    status[unit] = "out of range"
    return
  end
  if not angle then
    status[unit] = "no position"
    return
  end
  local r, g, b = ns.ClassColor(unit)
  local text, dr, dg, dbl = ns.DistanceText(unit, dist)
  local dead = ns.IsTrue(UnitIsDeadOrGhost, unit)
  if dead then r, g, b = r * 0.5, g * 0.5, b * 0.5 end
  local p = Acquire(unit)
  Paint(p, unit, UnitName(unit), r, g, b, text, dr, dg, dbl, dead)
  p.angle = angle
  pending[#pending + 1] = p
  status[unit] = ns.db.fixedPointers and "top" or "edge"
end

-- `/маяк test`: a fake ally circling around you, so the look can be checked solo.
local function UpdateDemo()
  local angle = (GetTime() * 0.6) % (2 * math.pi)
  local p = Acquire("demo")
  Paint(p, "player", L.demo, 0.25, 0.78, 0.92, "120 " .. L.yd, 1, 0.45, 0.35)
  p.angle = angle
  pending[#pending + 1] = p
end

local function Live(unit)
  return ns.IsTrue(UnitExists, unit) and ns.Safe(UnitIsConnected, unit) ~= false
    and not ns.IsTrue(UnitIsUnit, unit, "player")
end

local elapsed = 0
layer:SetScript("OnUpdate", function(_, delta)
  elapsed = elapsed + delta
  if elapsed < 0.03 then return end
  elapsed = 0
  for _, p in pairs(pointers) do p.seen = false end
  wipe(pending)
  wipe(status)
  local db = ns.db
  if db and db.enabled and db.edge then
    if IsInGroup() then
      local tokens = (IsInRaid() and not db.raid) and { "party1", "party2", "party3", "party4" } or ns.GroupTokens()
      for _, unit in ipairs(tokens) do
        if Live(unit) then
          local ok, err = pcall(UpdateUnit, unit)
          if not ok then geterrorhandler()(err) end
        end
      end
    end
    if db.test then UpdateDemo() end
    for slot, p in ipairs(pending) do
      Place(p, p.angle, slot, #pending)
    end
  end
  for _, p in pairs(pointers) do
    if not p.seen and p:IsShown() then
      p.pulse:Stop()
      p:Hide()
    end
  end
end)

------------------------------------------------------------------------------
-- `/beacon debug`: what the addon sees for every group member.
------------------------------------------------------------------------------
function ns.Debug()
  ns.Print(string.format("v%s, plates with bubbles: %d", ns.VERSION, ns.DebugPlates()))
  for _, unit in ipairs(ns.GroupTokens()) do
    if ns.IsTrue(UnitExists, unit) then
      local dist, angle = ns.Locate(unit)
      local b = ns.BubbleFor(unit)
      local x, y = ns.BubbleCenter(b)
      ns.Print(string.format("%s %s: dist %s, angle %s, bubble %s%s, blizz %s -> %s", unit,
        tostring(ns.Safe(UnitName, unit) or "?"),
        dist and string.format("%.0f", dist) or "?",
        angle and string.format("%.0f°", math.deg(angle + math.pi) % 360 - 180) or "?",
        b and (b:IsVisible() and "shown" or "hidden") or "none",
        x and string.format(" at %.0f,%.0f", x, y) or "",
        ns.BlizzState(unit), status[unit] or "-"))
    end
  end
end
