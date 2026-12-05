-- GroupBeacon: options window and slash commands.
local _, ns = ...
local L = ns.L

local win

local function Checkbox(parent, y, label, key, after)
  local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
  cb:SetSize(24, 24)
  cb:SetPoint("TOPLEFT", parent, "TOPLEFT", 14, y)
  local text = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  text:SetPoint("LEFT", cb, "RIGHT", 4, 0)
  text:SetText(label)
  cb:SetScript("OnClick", function(self)
    ns.db[key] = self:GetChecked() and true or false
    if after then after() end
    ns.RefreshAll()
  end)
  cb.key = key
  return cb
end

local function Stepper(parent, y, label, key, minV, maxV)
  local text = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  text:SetPoint("TOPLEFT", parent, "TOPLEFT", 18, y - 4)
  local value = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  value:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -78, y - 4)
  local function Show() value:SetText(string.format("%d%%", ns.db[key] * 100 + 0.5)) end
  local function Step(delta)
    ns.db[key] = math.min(maxV, math.max(minV, math.floor((ns.db[key] + delta) * 10 + 0.5) / 10))
    Show()
    ns.RefreshAll()
  end
  local minus = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  minus:SetSize(26, 22)
  minus:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -44, y)
  minus:SetText("-")
  minus:SetScript("OnClick", function() Step(-0.1) end)
  local plus = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  plus:SetSize(26, 22)
  plus:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -14, y)
  plus:SetText("+")
  plus:SetScript("OnClick", function() Step(0.1) end)
  text:SetText(label)
  return { Refresh = Show }
end

local function Build()
  win = CreateFrame("Frame", "GroupBeaconOptions", UIParent, "BackdropTemplate")
  win:SetSize(470, 482)
  win:SetPoint("CENTER")
  win:SetFrameStrata("DIALOG")
  win:SetClampedToScreen(true)
  win:SetMovable(true)
  win:EnableMouse(true)
  win:RegisterForDrag("LeftButton")
  win:SetScript("OnDragStart", win.StartMoving)
  win:SetScript("OnDragStop", win.StopMovingOrSizing)
  win:SetBackdrop({
    bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    edgeSize = 14, insets = { left = 4, right = 4, top = 4, bottom = 4 },
  })
  win:SetBackdropBorderColor(0.4, 0.8, 1, 1)
  table.insert(UISpecialFrames, "GroupBeaconOptions")   -- Esc closes it

  local title = win:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  title:SetPoint("TOP", 0, -14)
  title:SetText("|cff66ccff" .. L.title .. "|r")

  local close = CreateFrame("Button", nil, win, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", -2, -2)

  win.checks = {}
  local y = -44
  local function Add(label, key, after)
    table.insert(win.checks, Checkbox(win, y, label, key, after))
    y = y - 28
  end
  Add(L.optEnabled, "enabled")
  Add(L.optBubbles, "bubbles")
  Add(L.optRaid, "raid")
  Add(L.optHideName, "hideBlizzName")
  Add(L.optHealth, "health")
  Add(L.optDistance, "distance")
  Add(L.optFar, "farPlates")
  Add(L.optInstance, "keepInInstance")
  Add(L.optFarMarkers, "farMarkers")
  Add(L.optEdge, "edge")
  Add(L.optEdgeLabel, "edgeLabel")
  Add(L.optMinimap, "minimap")
  Add(L.optTest, "test")
  y = y - 6
  win.steppers = {
    Stepper(win, y, L.scale, "scale", 0.6, 2.0),
  }
  win:Hide()
end

local function Sync()
  for _, cb in ipairs(win.checks) do cb:SetChecked(ns.db[cb.key]) end
  for _, s in ipairs(win.steppers) do s.Refresh() end
end

local function Toggle()
  if not win then Build() end
  if win:IsShown() then win:Hide() else Sync() win:Show() end
end
ns.ToggleOptions = Toggle

local function Set(key, value)
  ns.db[key] = value
  if win and win:IsShown() then Sync() end
  ns.RefreshAll()
end

SLASH_GROUPBEACON1 = "/beacon"
SLASH_GROUPBEACON2 = "/gbeacon"
SLASH_GROUPBEACON3 = "/маяк"
SlashCmdList.GROUPBEACON = function(msg)
  msg = strlower(strtrim(msg or ""))
  if msg == "" or msg == "config" or msg == "options" then
    Toggle()
  elseif msg == "on" then
    Set("enabled", true)
  elseif msg == "off" then
    Set("enabled", false)
  elseif msg == "test" then
    Set("test", not ns.db.test)
  elseif msg == "minimap" then
    Set("minimap", not ns.db.minimap)
  elseif msg == "debug" then
    ns.Debug()
  elseif msg == "reset" then
    local restore = ns.db.cvarRestore
    wipe(GroupBeaconDB)
    for k, v in pairs(ns.defaults) do
      GroupBeaconDB[k] = type(v) == "table" and {} or v
    end
    GroupBeaconDB.cvarRestore = restore
    if win and win:IsShown() then Sync() end
    ns.RefreshAll()
    ns.Print(L.reset)
  else
    ns.Print(L.help)
  end
end
