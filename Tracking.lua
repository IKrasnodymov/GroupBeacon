-- Share position samples between nameplates, the radar and direction arrows.
local _, ns = ...
local samples = {}

function ns.Identity(unit)
  return ns.Safe(UnitGUID, unit) or ns.Safe(GetUnitName, unit, true)
end

function ns.Style(unit)
  local key = ns.Identity(unit)
  local favorite = key and ns.db.favorite == key
  local c = ns.db.colors[key]
  if c then return favorite, c[1], c[2], c[3] end
  return favorite, ns.ClassColor(unit)
end

local function Reset()
  wipe(samples)
end
ns.On("GROUP_ROSTER_UPDATE", Reset)
ns.On("PLAYER_ENTERING_WORLD", Reset)
ns.On("ZONE_CHANGED_NEW_AREA", Reset)
table.insert(ns.refreshers, Reset)

function ns.Sample(unit)
  local now = GetTime()
  local s = samples[unit]
  if s and now < s.nextUpdate then return s end
  if not s then
    s = {}
    samples[unit] = s
  end
  s.nextUpdate = now + 0.09
  local d, angle, reason = ns.Locate(unit)
  if ns.Safe(UnitInPhase, unit) == false then reason = "zone" end
  if ns.Safe(UnitIsConnected, unit) == false then reason = "offline" end
  if reason then d, angle = nil, nil end
  s.dist, s.angle = d, angle
  -- Drop at the configured maximum. Require a small return margin to avoid flicker.
  if d then
    s.out = d > ns.db.range or (s.out and d > ns.db.range - 3)
  else
    s.out = false
  end
  s.hidden = reason or (s.out and "out of range")
  if not d or s.hidden or not ns.db.movement then
    s.base, s.trend = nil, nil
  elseif not s.base then
    s.base, s.time = d, now
  elseif now - s.time >= .55 then
    local delta = d - s.base
    s.trend = nil
    if now - s.time < 1.5 and math.abs(delta) >= 1 then
      s.trend = delta > 0 and " +" or " -"
    end
    s.base, s.time = d, now
  end
  return s
end
