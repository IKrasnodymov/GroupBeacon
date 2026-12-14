local _, ns = ...
local RU = GetLocale() == "ruRU"
local anchors = {}
local function Anchor(key, point, x, y, label)
  local f = CreateFrame("Frame", nil, UIParent)
  f:SetSize(112, 24)
  if key == "radarPos" then f:SetClampRectInsets(-42, 42, 85, -98) end
  f:SetMovable(true)
  f:SetClampedToScreen(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local cx, cy = self:GetCenter()
    ns.db[key] = { cx / UIParent:GetWidth(), cy / UIParent:GetHeight() }
  end)
  local bg = f:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints()
  bg:SetColorTexture(.04, .25, .35, .95)
  local text = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  text:SetPoint("CENTER")
  text:SetText(label)
  function f:Restore()
    self:ClearAllPoints()
    local pos = ns.db[key]
    if pos then
      self:SetPoint("CENTER", UIParent, "BOTTOMLEFT", pos[1] * UIParent:GetWidth(), pos[2] * UIParent:GetHeight())
    else
      self:SetPoint("CENTER", UIParent, point, x, y)
    end
  end
  function f:Edit(enabled)
    self:EnableMouse(enabled)
    bg:SetShown(enabled)
    text:SetShown(enabled)
  end
  f:Edit(false)
  anchors[#anchors + 1] = f
  return f
end

ns.strip = Anchor("stripPos", "TOP", 0, -48, RU and "Стрелки" or "Arrows")
local center = Anchor("radarPos", "RIGHT", -145, -60, RU and "Радар" or "Radar")
local radar = CreateFrame("Frame", "GroupBeaconRadar", UIParent)
radar:SetPoint("CENTER", center, "CENTER")
radar:SetSize(164, 164)
radar:EnableMouse(false)
radar:Hide()
local function Texture(parent, file, size, level, r, g, b, alpha)
  local t = parent:CreateTexture(nil, level)
  t:SetTexture(ns.MEDIA .. file)
  t:SetSize(size, size)
  t:SetPoint("CENTER")
  t:SetVertexColor(r, g, b, alpha)
  return t
end
Texture(radar, "Disc", 164, "BACKGROUND", .02, .05, .09, .58)
Texture(radar, "Ring", 88, "BORDER", .6, .84, 1, .14)
Texture(radar, "Arrow", 16, "OVERLAY", 1, 1, 1, 1)
local range = radar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
range:SetPoint("TOP", radar, "BOTTOM", 0, 0)
local function Restore()
  if not ns.db then return end
  for _, f in ipairs(anchors) do f:Restore() end
  radar:SetScale(ns.db.radarScale)
  radar:SetAlpha(ns.db.opacity)
  range:SetText(ns.db.range .. " " .. ns.L.yd)
end
ns.AfterLoad(Restore)
ns.On("DISPLAY_SIZE_CHANGED", Restore)
table.insert(ns.refreshers, Restore)
function ns.EditAnchors(edit)
  for _, f in ipairs(anchors) do
    f:SetFrameStrata(edit and "HIGH" or "MEDIUM")
    f:Edit(edit)
  end
end

local dots = {}
local used = 0

-- Keep the pin at its true position and offset crowded initials only.
local function LabelPosition(x, y)
  for attempt = 0, 24 do
    local offset = 19 * math.ceil(attempt / 8)
    local angle = attempt * math.pi / 4
    local px, py = x + offset * math.cos(angle), y + offset * math.sin(angle)
    local free = px*px + py*py >= 16*16 and px*px + py*py <= 77*77
    if free then
      for i = 1, used - 1 do
        local other = dots[i]
        if (other.x-px)^2 + (other.y-py)^2 < 19^2 then
          free = false
          break
        end
      end
      if free then return px, py end
    end
  end
  return x, y
end
function ns.RadarPoint(name, dist, angle, favorite, r, g, b, dead)
  used = used + 1
  local dot = dots[used]
  if not dot then
    dot = CreateFrame("Frame", nil, radar)
    dot:SetSize(18, 18)
    dot.pin = Texture(radar, "Disc", 6, "ARTWORK", 1, 1, 1, 1)
    dot.bg = Texture(dot, "Disc", 18, "BACKGROUND", 0, 0, 0, .9)
    dot.label = dot:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    dot.label:SetPoint("CENTER")
    dots[used] = dot
  end
  local radius = 72 * math.min(dist / ns.db.range, 1)
  local x, y = -math.sin(angle) * radius, math.cos(angle) * radius
  dot.x, dot.y = LabelPosition(x, y)
  dot.pin:ClearAllPoints()
  dot.pin:SetPoint("CENTER", radar, "CENTER", x, y)
  dot.pin:SetVertexColor(r, g, b)
  dot.pin:Show()
  local scale = favorite and 1.3 or 1
  dot:SetScale(scale)
  dot:ClearAllPoints()
  dot:SetPoint("CENTER", radar, "CENTER", dot.x / scale, dot.y / scale)
  dot.bg:SetVertexColor(r, g, b, 1)
  local initial = name and name:match("^.[\128-\191]*") or "?"
  dot.label:SetText(dead and "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_8:15|t" or initial)
  local ink = .3*r + .6*g + .1*b > .55 and .05 or 1
  dot.label:SetTextColor(ink, ink, ink)
  dot:Show()
end

function ns.FinishRadar()
  radar:SetShown(used > 0)
  for i = used + 1, #dots do
    dots[i]:Hide()
    dots[i].pin:Hide()
  end
  used = 0
end
