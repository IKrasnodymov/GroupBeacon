-- GroupBeacon: markers for allies that have no bubble on screen.
--  * Far ally in front of you (beyond nameplate range): a bubble on the
--    horizon in their direction, so you see where they are in the world.
--  * Ally behind you or off to the side: their class icon on the screen edge
--    with a small arrow pointing their way.
-- The game gives no camera direction, so the horizon position is estimated
-- from your facing and corrected by any ally bubble that is on screen.
local _, ns = ...
local L = ns.L

local EDGE, EDGE_LABEL = 40, 70   -- distance from the screen edge (pixels), without / with label
local MAX_TRACK_DISTANCE = 200    -- yards
local ARROW = 34
local FAR_REPAINT = 0.25          -- seconds between repaints of a far bubble

local layer = CreateFrame("Frame", "GroupBeaconPointers", UIParent)
layer:SetAllPoints(UIParent)
layer:SetFrameStrata("MEDIUM")
layer:EnableMouse(false)

local pointers = {}  -- unit token -> edge pointer
local far = {}       -- unit token -> far bubble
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

local function AcquireFar(unit)
  local b = far[unit]
  if not b then
    b = ns.NewBubble(layer)
    far[unit] = b
  end
  if not b:IsShown() then
    b:Show()
    b.pulse:Play()
    b.painted = nil
  end
  b.seen = true
  return b
end

------------------------------------------------------------------------------
-- Camera estimate. Screen x of a point `a` radians left of the camera's
-- direction is centre - tan(a) * k. The camera is assumed to look where you
-- face, plus `yaw`, which is learnt from ally bubbles that are on screen.
------------------------------------------------------------------------------
local cam = { yaw = 0, horizon = nil, seen = 0 }

local function WrapAngle(a)
  return (a + math.pi) % (2 * math.pi) - math.pi
end

local function HalfFov()
  local v = tonumber(ns.Safe((C_CVar and C_CVar.GetCVar) or GetCVar, "cameraFov") or "")
  if not v or v < 30 or v > 150 then v = 90 end
  return math.rad(v) / 2
end

local function Calibrate(units, angles, dists, now)
  local W, H = layer:GetWidth(), layer:GetHeight()
  local k = (W / 2) / math.tan(HalfFov())
  local sum, n, top = 0, 0, nil
  for _, unit in ipairs(units) do
    local angle = angles[unit]
    local b = angle and ns.BubbleFor(unit)
    local x, y = ns.BubbleCenter(b)
    -- The camera hangs behind you, so very close allies would skew the estimate.
    local d = dists[unit]
    if x and d and d > 15 and x > 0 and x < W and y > 0 and y < H then
      local wgt = math.min(d, 60)
      sum = sum + WrapAngle(angle - math.atan((W / 2 - x) / k)) * wgt
      n = n + wgt
      if not top or y > top then top = y end
    end
  end
  if n > 0 then
    cam.yaw = cam.yaw + WrapAngle(sum / n - cam.yaw) * 0.3
    -- Far allies stand higher on screen than the highest near bubble.
    local want = math.min(H * 0.88, top + 24 * ns.db.scale)
    cam.horizon = cam.horizon and (cam.horizon + (want - cam.horizon) * 0.2) or want
    cam.seen = now
  elseif now - cam.seen > 3 then
    cam.yaw = cam.yaw * 0.95       -- the camera usually swings back behind you
  end
end

-- Screen position for a far ally, or nil when outside the view.
local function Project(angle)
  local W, H = layer:GetWidth(), layer:GetHeight()
  local half = HalfFov()
  local a = WrapAngle(angle - cam.yaw)
  if math.abs(a) > half - math.rad(6) then return nil end
  local k = (W / 2) / math.tan(half)
  local x = W / 2 - math.tan(a) * k
  local y = cam.horizon or H * ns.db.horizon
  return x, y
end

------------------------------------------------------------------------------
-- Per-frame update
------------------------------------------------------------------------------
local placed = {}

local function PlaceFar(b, x, y)
  local scale = ns.db.scale
  local w = Width(b, 120) * scale
  local h = 30 * scale
  for _ = 1, 8 do                 -- stack instead of overlapping
    local hit = false
    for _, r in ipairs(placed) do
      if math.abs(r.x - x) < (r.w + w) / 2 and math.abs(r.y - y) < h then
        y = r.y + h
        hit = true
      end
    end
    if not hit then break end
  end
  placed[#placed + 1] = { x = x, y = y, w = w }
  b:ClearAllPoints()
  b:SetPoint("BOTTOM", layer, "BOTTOMLEFT", x / scale, y / scale)
end

local function UpdateUnit(unit, angle, dist, now)
  if ns.BubbleOnScreen(unit) then
    status[unit] = "bubble"
    return
  end
  if not angle then
    status[unit] = "no position"
    return
  end
  local db = ns.db
  if db.farMarkers and not (ns.BubbleFor(unit)) then
    local x, y = Project(angle)
    if x then
      local b = AcquireFar(unit)
      if not b.painted or now - b.painted > FAR_REPAINT then
        ns.PaintBubble(b, unit, unit)
        b.painted = now
      end
      PlaceFar(b, x, y)
      status[unit] = string.format("far %.0f,%.0f", x, y)
      return
    end
  end
  if not db.edge then
    status[unit] = "hidden"
    return
  end
  local r, g, b = ns.ClassColor(unit)
  local text, dr, dg, dbl = ns.DistanceText(unit, dist)
  local dead = ns.IsTrue(UnitIsDeadOrGhost, unit)
  if dead then r, g, b = r * 0.5, g * 0.5, b * 0.5 end
  local p = Acquire(unit)
  Paint(p, unit, UnitName(unit), r, g, b, text, dr, dg, dbl, dead)
  Place(p, angle)
  status[unit] = "edge"
end

-- `/маяк test`: a fake ally circling around you, so the look can be checked solo.
local function UpdateDemo()
  local angle = (GetTime() * 0.6) % (2 * math.pi)
  local p = Acquire("demo")
  Paint(p, "player", L.demo, 0.25, 0.78, 0.92, "120 " .. L.yd, 1, 0.45, 0.35)
  Place(p, angle)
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
  for _, b in pairs(far) do b.seen = false end
  wipe(placed)
  local db = ns.db
  if db and db.enabled and (db.edge or db.farMarkers) then
    if IsInGroup() then
      local now = GetTime()
      local units, angles, dists = {}, {}, {}
      local tokens = (IsInRaid() and not db.raid) and { "party1", "party2", "party3", "party4" } or ns.GroupTokens()
      for _, unit in ipairs(tokens) do
        if Live(unit) then
          local dist, angle = ns.Locate(unit)
          if dist and dist > MAX_TRACK_DISTANCE then
            status[unit] = "out of range"
          else
            units[#units + 1] = unit
            dists[unit], angles[unit] = dist, angle
          end
        end
      end
      Calibrate(units, angles, dists, now)
      for _, unit in ipairs(units) do
        local ok, err = pcall(UpdateUnit, unit, angles[unit], dists[unit], now)
        if not ok then geterrorhandler()(err) end
      end
    end
    if db.test and db.edge then UpdateDemo() end
  end
  for _, p in pairs(pointers) do
    if not p.seen and p:IsShown() then
      p.pulse:Stop()
      p:Hide()
    end
  end
  for _, b in pairs(far) do
    if not b.seen and b:IsShown() then
      b.pulse:Stop()
      b:Hide()
    end
  end
end)

------------------------------------------------------------------------------
-- `/beacon debug`: what the addon sees for every group member.
------------------------------------------------------------------------------
function ns.Debug()
  ns.Print(string.format("v%s, plates with bubbles: %d, camera yaw %.0f°, horizon %s, fov %.0f°",
    ns.VERSION, ns.DebugPlates(), math.deg(cam.yaw),
    cam.horizon and string.format("%.0f", cam.horizon) or "default", math.deg(HalfFov() * 2)))
  for _, unit in ipairs(ns.GroupTokens()) do
    if ns.IsTrue(UnitExists, unit) then
      local dist, angle = ns.Locate(unit)
      local b = ns.BubbleFor(unit)
      local x, y = ns.BubbleCenter(b)
      ns.Print(string.format("%s %s: dist %s, angle %s, bubble %s%s, blizz %s -> %s", unit,
        tostring(ns.Safe(UnitName, unit) or "?"),
        dist and string.format("%.0f", dist) or "?",
        angle and string.format("%.0f°", math.deg(WrapAngle(angle))) or "?",
        b and (b:IsVisible() and "shown" or "hidden") or "none",
        x and string.format(" at %.0f,%.0f", x, y) or "",
        ns.BlizzState(unit), status[unit] or "-"))
    end
  end
end
