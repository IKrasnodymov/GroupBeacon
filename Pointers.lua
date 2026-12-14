-- Exact bubbles live on nameplates. Other allies get direction indicators.
local _, ns = ...
local L = ns.L

local EDGE, EDGE_LABEL = 40, 70   -- distance from the screen edge (pixels), without / with label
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
  p:SetClampedToScreen(true)
  p:SetClampRectInsets(-26, 26, 26, -60)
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
  p.name:SetWidth(132)
  p.short = p:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  p.short:SetPoint("TOP", p, "BOTTOM", 0, -23)
  p.short:SetShadowOffset(1, -1)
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
  local scale = ns.db.pointerScale
  p:SetScale(scale)
  p:SetAlpha(ns.db.opacity)
  local w, h = layer:GetWidth() / scale, layer:GetHeight() / scale
  local edge = p.showLabel and EDGE_LABEL or EDGE
  local hw, hh = w / 2 - edge, h / 2 - edge
  -- Ahead is the top of the screen, behind is the bottom, left is left.
  local dx, dy = -math.sin(angle), math.cos(angle)
  local t = math.min(hw / math.max(math.abs(dx), 1e-3), hh / math.max(math.abs(dy), 1e-3))
  local x, y = dx * t, dy * t
  p:ClearAllPoints()
  if ns.db.fixedPointers then
    -- Keep the icon still while the player turns. Wrap large raids into rows.
    local cell = ns.db.edgeLabel and 152 or 100
    local columns = math.max(1, math.floor(w * 0.8 / cell))
    local row = math.floor((slot - 1) / columns)
    local inRow = math.min(columns, count - row * columns)
    x = ((slot - 1) % columns - (inRow - 1) / 2) * cell
    p:SetPoint("CENTER", ns.strip, "CENTER", x, -row * (ns.db.edgeLabel and 124 or 112))
  else
    p:SetPoint("CENTER", layer, "CENTER", x, y)
  end
  local orbit = ARROW * 0.88       -- arrow sits just outside the ring
  p.shadow:ClearAllPoints()
  p.shadow:SetPoint("CENTER", p, "CENTER", dx * orbit, dy * orbit)
  p.arrow:SetRotation(angle)
  p.shadow:SetRotation(angle)
  -- Label sits on the screen-centre side of the arrow so it never leaves the screen.
  p.label:SetShown(p.showLabel)
  if not p.showLabel then return end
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
  p.short:SetShown(not p.showLabel)
  if not p.showLabel then
    local initials = name:match("^.[\128-\191]*.[\128-\191]*") or name
    p.short:SetText(initials .. (distText:match(" [+-]$") or ""))
    p.short:SetTextColor(r, g, b)
  end
  p.name:SetTextColor(r, g, b)
  p.dist:SetText(distText)
  p.dist:SetTextColor(dr, dg, db)
  p.label:SetWidth(math.min(144, math.max(Width(p.name, 80), Width(p.dist, 0)) + 16))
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

local function Invalidate()
  for _, p in pairs(pointers) do p.lastText = nil end
end
ns.On("GROUP_ROSTER_UPDATE", Invalidate)
table.insert(ns.refreshers, Invalidate)

local function UpdateUnit(unit, slot, count)
  local db = ns.db
  local sample = ns.Sample(unit)
  if sample.hidden then
    status[unit] = sample.hidden
    return
  end
  local favorite, r, g, b = ns.Style(unit)
  local name = ns.Safe(UnitName, unit)
  local dead = ns.IsTrue(UnitIsDeadOrGhost, unit)
  if db.radar and sample.angle then
    ns.RadarPoint(name, sample.dist, sample.angle, favorite, r, g, b, dead)
  end
  if ns.BubbleOnScreen(unit) then
    status[unit] = "bubble"
    return
  end
  if not db.edge or not sample.angle then
    status[unit] = db.edge and "no position" or "hidden"
    return
  end
  local text, dr, dg, dbl = ns.DistanceText(unit, sample.dist, sample.trend)
  local p = Acquire(unit)
  p.showLabel = db.edgeLabel
  if p.lastName ~= name or p.lastText ~= text or p.favorite ~= favorite
    or p.red ~= r or p.green ~= g or p.blue ~= b or p.dead ~= dead then
    local size = favorite and 42 or ARROW
    p.badge.icon:SetSize(size, size)
    p.badge.ring:SetSize(size * 1.3, size * 1.3)
    Paint(p, unit, name or "?", r, g, b, text, dr, dg, dbl, dead)
    p.lastName, p.lastText, p.favorite = name, text, favorite
    p.red, p.green, p.blue, p.dead = r, g, b, dead
  end
  Place(p, sample.angle, slot, count)
  status[unit] = db.fixedPointers and "top" or "edge"
end

local function UpdateDemo(slot)
  local angle = (GetTime() * .6) % (2 * math.pi)
  local dist = math.floor(ns.db.range * .6)
  if ns.db.radar then ns.RadarPoint(L.demo, dist, angle, false, .25, .78, .92, false) end
  if not ns.db.edge then return end
  local p = Acquire("demo")
  p.showLabel = ns.db.edgeLabel
  Paint(p, "player", L.demo, .25, .78, .92, dist .. " " .. L.yd, 1, .85, .3)
  Place(p, angle, slot, slot)
end

local function Live(unit)
  return ns.IsTrue(UnitExists, unit) and ns.Safe(UnitIsConnected, unit) ~= false
    and not ns.IsTrue(UnitIsUnit, unit, "player")
end

local elapsed = 0
layer:SetScript("OnUpdate", function(_, delta)
  elapsed = elapsed + delta
  if elapsed < .1 then return end
  elapsed = 0
  for _, p in pairs(pointers) do p.seen = false end
  wipe(status)
  local db = ns.db
  if db and db.enabled and (db.edge or db.radar) then
    local roster = {}
    if IsInGroup() then
      local tokens = (IsInRaid() and not db.raid) and { "party1", "party2", "party3", "party4" } or ns.GroupTokens()
      -- Reserve a slot even while an ally has a bubble or is out of range.
      for _, unit in ipairs(tokens) do
        if Live(unit) then roster[#roster + 1] = unit end
      end
    end
    local count = #roster + (db.test and 1 or 0)
    for slot, unit in ipairs(roster) do
      local ok, err = pcall(UpdateUnit, unit, slot, count)
      if not ok then geterrorhandler()(err) end
    end
    if db.test then UpdateDemo(count) end
  end
  ns.FinishRadar()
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
