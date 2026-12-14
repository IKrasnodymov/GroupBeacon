-- GroupBeacon: shared state, saved settings, safe unit helpers and positions.
local ADDON, ns = ...

ns.MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"
do
  local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
  local ok, v = pcall(get or function() end, ADDON, "Version")
  ns.VERSION = (ok and v) or "?"
end

------------------------------------------------------------------------------
-- Locale
------------------------------------------------------------------------------
local RU = GetLocale() == "ruRU"
ns.L = RU and {
  yd = "ярд", dead = "мёртв", offline = "офф", far = "далеко", near = "рядом",
  demo = "Тест",
  title = "GroupBeacon — маяк группы",
  optEnabled = "Включить аддон",
  optBubbles = "Бабл с ником над союзниками",
  optRaid = "Показывать и для всего рейда (не только своей пятёрки)",
  optHideName = "Прятать табличку Blizzard (имя и полоску) под баблом",
  optHealth = "Полоска здоровья в бабле",
  optDistance = "Показывать дистанцию в бабле",
  optFar = "Дальность табличек — максимум (видно издалека)",
  optInstance = "Оставлять таблички союзников в подземельях (как у Blizzard)",
  optFixed = "Закрепить значки в ряду",
  optEdge = "Стрелки от лица персонажа для союзников без бабла",
  optEdgeLabel = "Ник и дистанция рядом с этими стрелками",
  optTest = "Тест бабла, стрелки и радара",
  scale = "Размер баблов и стрелок",
  optMinimap = "Значок у миникарты",
  mmOn = "Включён", mmOff = "Выключен",
  mmHint = "ЛКМ — настройки, ПКМ — вкл/выкл, перетащить — сдвинуть по краю карты.",
  combat = "В бою нельзя — применю после боя.",
  loaded = "загружен. Настройки: |cffffd100/маяк|r или |cffffd100/beacon|r",
  help = "/маяк — настройки, /маяк on|off, /маяк test, /маяк debug, /маяк minimap, /маяк reset",
  reset = "Настройки сброшены.",
} or {
  yd = "yd", dead = "dead", offline = "offline", far = "far", near = "near",
  demo = "Test",
  title = "GroupBeacon",
  optEnabled = "Enable addon",
  optBubbles = "Name bubble above group members",
  optRaid = "Show for the whole raid (not only your subgroup)",
  optHideName = "Hide Blizzard's plate (name and bar) under the bubble",
  optHealth = "Health line in the bubble",
  optDistance = "Show distance in the bubble",
  optFar = "Max nameplate range (see allies from afar)",
  optInstance = "Keep Blizzard's friendly names inside dungeons",
  optFixed = "Keep icons in a fixed row",
  optEdge = "Character-relative arrows for allies without a bubble",
  optEdgeLabel = "Name and distance next to those arrows",
  optTest = "Preview bubble, arrow and radar",
  scale = "Bubble and arrow size",
  optMinimap = "Minimap button",
  mmOn = "Enabled", mmOff = "Disabled",
  mmHint = "Left click: options, right click: on/off, drag: move around the map.",
  combat = "Not possible in combat - will apply after combat.",
  loaded = "loaded. Options: |cffffd100/beacon|r",
  help = "/beacon - options, /beacon on|off, /beacon test, /beacon debug, /beacon minimap, /beacon reset",
  reset = "Settings reset.",
}
local L = ns.L

function ns.Print(msg)
  print("|cff66ccffGroupBeacon|r " .. tostring(msg))
end

------------------------------------------------------------------------------
-- Settings
------------------------------------------------------------------------------
ns.defaults = {
  enabled = true,
  bubbles = true,
  raid = true,
  hideBlizzName = true,
  distance = true,
  farPlates = true,
  keepInInstance = true,
  fixedPointers = true,
  edge = true,              -- arrows on the screen edge for off-screen allies
  edgeLabel = true,        -- name + distance next to those arrows
  health = true,            -- thin health line in the bubble
  scale = 1.0,
  pointerScale = 1,
  radarScale = 1,
  opacity = 1,
  range = 200,
  radar = true,
  smart = true,
  movement = true,
  colors = {},
  minimap = true,           -- round button on the minimap edge
  minimapAngle = 40,        -- its position, degrees (40 = upper right)
  test = false,
  cvarRestore = {},         -- original values of CVars we changed
}

local function CopyDefaults(dst, src)
  for k, v in pairs(src) do
    if dst[k] == nil then
      dst[k] = type(v) == "table" and CopyDefaults({}, v) or v
    end
  end
  return dst
end

------------------------------------------------------------------------------
-- Events: tiny dispatcher so every file can listen.
------------------------------------------------------------------------------
local handlers = {}
local eventFrame = CreateFrame("Frame")
eventFrame:SetScript("OnEvent", function(_, event, ...)
  for _, fn in ipairs(handlers[event]) do
    local ok, err = pcall(fn, ...)
    if not ok then geterrorhandler()(err) end
  end
end)

function ns.On(event, fn)
  if not handlers[event] then
    handlers[event] = {}
    eventFrame:RegisterEvent(event)
  end
  table.insert(handlers[event], fn)
end

-- Work that needs to happen out of combat (CVars, secure frames).
local afterCombat = {}
function ns.OutOfCombat(key, fn)
  if InCombatLockdown() then
    afterCombat[key] = fn
    return false
  end
  fn()
  return true
end
ns.On("PLAYER_REGEN_ENABLED", function()
  local queued = afterCombat
  afterCombat = {}
  for _, fn in pairs(queued) do fn() end
end)

------------------------------------------------------------------------------
-- Safe unit helpers. WoW Forever runs on the modern client, which hides some
-- unit data from addons ("secret values") in combat and inside instances.
-- A secret can be shown with SetText but cannot be compared or used in math.
------------------------------------------------------------------------------
local issecretvalue = issecretvalue
local function IsSecret(v) return issecretvalue ~= nil and issecretvalue(v) end
ns.IsSecret = IsSecret

function ns.Safe(fn, ...)
  if not fn then return nil end
  local ok, v = pcall(fn, ...)
  if ok and not IsSecret(v) then return v end
end

function ns.IsTrue(fn, ...)
  return ns.Safe(fn, ...) == true
end

function ns.ClassColor(unit)
  local ok, _, class = pcall(UnitClass, unit)
  if ok and not IsSecret(class) and class then
    local c = (CUSTOM_CLASS_COLORS and CUSTOM_CLASS_COLORS[class]) or RAID_CLASS_COLORS[class]
    if c then return c.r, c.g, c.b end
  end
  return 0.4, 0.8, 1.0
end

------------------------------------------------------------------------------
-- Class badge: the round class icon with a ring in the class colour.
------------------------------------------------------------------------------
local CLASS_CIRCLES = "Interface\\TargetingFrame\\UI-Classes-Circles"
local FALLBACK_TCOORDS = {
  WARRIOR = { 0, .25, 0, .25 },      MAGE = { .25, .5, 0, .25 },
  ROGUE = { .5, .75, 0, .25 },       DRUID = { .75, 1, 0, .25 },
  HUNTER = { 0, .25, .25, .5 },      SHAMAN = { .25, .5, .25, .5 },
  PRIEST = { .5, .75, .25, .5 },     WARLOCK = { .75, 1, .25, .5 },
  PALADIN = { 0, .25, .5, .75 },     DEATHKNIGHT = { .25, .5, .5, .75 },
  MONK = { .5, .75, .5, .75 },       DEMONHUNTER = { .75, 1, .5, .75 },
  EVOKER = { 0, .25, .75, 1 },
}

function ns.CreateClassBadge(parent, size, layer)
  local badge = {}
  badge.bg = parent:CreateTexture(nil, layer or "OVERLAY", nil, 1)
  badge.bg:SetTexture(ns.MEDIA .. "Glow")
  badge.bg:SetVertexColor(0, 0, 0, 0.9)
  badge.bg:SetSize(size * 1.35, size * 1.35)
  badge.icon = parent:CreateTexture(nil, layer or "OVERLAY", nil, 2)
  badge.icon:SetSize(size, size)
  badge.bg:SetPoint("CENTER", badge.icon, "CENTER")
  badge.ring = parent:CreateTexture(nil, layer or "OVERLAY", nil, 3)
  badge.ring:SetTexture(ns.MEDIA .. "Ring")
  badge.ring:SetSize(size * 1.3, size * 1.3)
  badge.ring:SetPoint("CENTER", badge.icon, "CENTER")
  return badge
end

-- Use a skull in place of the class icon for a fallen ally.
function ns.SetClassBadge(badge, unit, r, g, b, dim)
  if dim then
    badge.icon:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_8")
    badge.icon:SetTexCoord(0, 1, 0, 1)
    badge.icon:SetVertexColor(1, 1, 1)
    badge.ring:SetVertexColor(1, .25, .2, 1)
    return
  end
  local ok, _, class = pcall(UnitClass, unit)
  local coords = ok and not IsSecret(class) and class
    and ((CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]) or FALLBACK_TCOORDS[class])
  if coords then
    badge.icon:SetTexture(CLASS_CIRCLES)
    badge.icon:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
    badge.icon:SetVertexColor(1, 1, 1)
  else  -- class hidden by the game: a plain dot in the colour we have
    badge.icon:SetTexture(ns.MEDIA .. "Glow")
    badge.icon:SetTexCoord(0, 1, 0, 1)
    badge.icon:SetVertexColor(r, g, b)
  end
  if badge.icon.SetDesaturated then badge.icon:SetDesaturated(dim and true or false) end
  badge.ring:SetVertexColor(r, g, b, 1)
end

-- Is this unit somebody we want to beacon?
function ns.IsGroupMate(unit)
  if not unit or not ns.IsTrue(UnitIsPlayer, unit) then return false end
  if ns.IsTrue(UnitIsUnit, unit, "player") then return false end
  if ns.IsTrue(UnitInParty, unit) then return true end
  if ns.db.raid and ns.Safe(UnitInRaid, unit) ~= nil then return true end
  return false
end

------------------------------------------------------------------------------
-- World positions (yards). Returns north, west, instanceKey or nil.
-- UnitPosition first; fall back to the map API (open world only).
------------------------------------------------------------------------------
local function MapPosition(unit)
  if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetWorldPosFromMapPos) then return end
  local mapID = ns.Safe(C_Map.GetBestMapForUnit, "player")
  if not mapID then return end
  local pos = ns.Safe(C_Map.GetPlayerMapPosition, mapID, unit)
  if not pos then return end
  local ok, cont, world = pcall(C_Map.GetWorldPosFromMapPos, mapID, pos)
  if not ok or not world or IsSecret(cont) then return end
  local a, b = world:GetXY()
  if IsSecret(a) or IsSecret(b) or not a or not b then return end
  return a, b, "m" .. tostring(cont)
end

local function WorldPosition(unit)
  local ok, y, x, _, inst = pcall(UnitPosition, unit)
  if ok and not IsSecret(y) and not IsSecret(x) and not IsSecret(inst) and y and x then
    return y, x, "u" .. tostring(inst)
  end
end

-- Distance (yards) and direction (radians, 0 = straight ahead, + = to the left)
-- from you to unit. Either value can be nil when the game hides it.
function ns.Locate(unit)
  local py, px, pk = WorldPosition("player")
  local ty, tx, tk = WorldPosition(unit)
  if py and ty and pk ~= tk then return nil, nil, "zone" end
  if not (py and ty) then
    if C_Map and C_Map.GetBestMapForUnit then
      local here = ns.Safe(C_Map.GetBestMapForUnit, "player")
      local there = ns.Safe(C_Map.GetBestMapForUnit, unit)
      if here and there and here ~= there then return nil, nil, "zone" end
    end
    py, px, pk = MapPosition("player")
    ty, tx, tk = MapPosition(unit)
  end
  if not (py and ty) or pk ~= tk then return nil, nil end
  local dn, dw = ty - py, tx - px
  local dist = math.sqrt(dn * dn + dw * dw)
  local facing = ns.Safe(GetPlayerFacing)
  local angle = facing and (math.atan2(dw, dn) - facing) or nil
  return dist, angle
end

-- Short status text for a unit: distance, "dead", "offline" or a rough range.
function ns.DistanceText(unit, dist, trend)
  if ns.Safe(UnitIsConnected, unit) == false then return L.offline, 0.6, 0.6, 0.6 end
  if ns.IsTrue(UnitIsDeadOrGhost, unit) then return L.dead, 0.9, 0.3, 0.3 end
  if dist then
    local r, g, b = 0.45, 1, 0.45
    if dist > 80 then r, g, b = 1, 0.45, 0.35 elseif dist > 35 then r, g, b = 1, 0.85, 0.3 end
    return string.format("%d %s%s", dist + 0.5, L.yd, trend or ""), r, g, b
  end
  local inRange = ns.Safe(UnitInRange, unit)
  if inRange == true then return L.near, 0.45, 1, 0.45 end
  if inRange == false then return L.far, 1, 0.45, 0.35 end
  return "", 1, 1, 1
end

------------------------------------------------------------------------------
-- Boot
------------------------------------------------------------------------------
ns.On("ADDON_LOADED", function(name)
  if name ~= ADDON then return end
  GroupBeaconDB = GroupBeaconDB or {}
  GroupBeaconDB.pointerScale = GroupBeaconDB.pointerScale or GroupBeaconDB.scale
  GroupBeaconDB = CopyDefaults(GroupBeaconDB, ns.defaults)
  ns.db = GroupBeaconDB
  ns.db.test = false
  for _, k in ipairs({ "compass", "compassLocked", "compassPoint", "compassScale", "farMarkers", "horizon" }) do ns.db[k] = nil end
  if ns.OnLoad then for _, fn in ipairs(ns.OnLoad) do fn() end end
  ns.Print("v" .. ns.VERSION .. " " .. L.loaded)
end)

ns.OnLoad = {}
function ns.AfterLoad(fn) table.insert(ns.OnLoad, fn) end

-- Every module registers a Refresh; options call ns.RefreshAll().
ns.refreshers = {}
function ns.RefreshAll()
  for _, fn in ipairs(ns.refreshers) do
    local ok, err = pcall(fn)
    if not ok then geterrorhandler()(err) end
  end
end
