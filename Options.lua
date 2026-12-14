-- GroupBeacon: options window and slash commands.
local _, ns = ...
local L = ns.L

local win
local ru = GetLocale() == "ruRU"
local function T(russian, english)
  return ru and russian or english
end

local function Target()
  if ns.IsGroupMate("target") then return ns.Identity("target") end
end

local function Customize(kind, color)
  local key = Target()
  if not key then
    ns.Print(T("Выбери сопартийца в цель.", "Target a group member."))
    return
  end
  if kind == "favorite" then
    if ns.db.favorite == key then
      ns.db.favorite = nil
    else
      ns.db.favorite = key
    end
  else
    ns.db.colors[key] = color
  end
  ns.RefreshAll()
end

local function Button(parent, label, x, y, width, click)
  local btn = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  btn:SetPoint("TOPLEFT", x, y)
  btn:SetSize(width, 24)
  btn:SetText(label)
  btn:SetScript("OnClick", click)
  return btn
end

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

local function Stepper(parent, y, label, key, minV, maxV, step)
  local text = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  text:SetPoint("TOPLEFT", parent, "TOPLEFT", 18, y - 4)
  local value = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  value:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -78, y - 4)
  local function Show()
    if key == "range" then
      value:SetText(ns.db.range .. " " .. L.yd)
    else
      value:SetText(string.format("%.0f%%", ns.db[key] * 100))
    end
  end
  local function Step(delta)
    ns.db[key] = math.min(maxV, math.max(minV, math.floor((ns.db[key] + delta) * 10 + 0.5) / 10))
    Show()
    ns.RefreshAll()
  end
  local minus = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  minus:SetSize(26, 22)
  minus:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -44, y)
  minus:SetText("-")
  minus:SetScript("OnClick", function() Step(-(step or .1)) end)
  local plus = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  plus:SetSize(26, 22)
  plus:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -14, y)
  plus:SetText("+")
  plus:SetScript("OnClick", function() Step(step or .1) end)
  text:SetText(label)
  return { Refresh = Show }
end

local function Build()
  win = CreateFrame("Frame", "GroupBeaconOptions", UIParent, "BackdropTemplate")
  win:SetSize(800, 452)
  win:SetScale(math.min(1, UIParent:GetWidth() / 816, UIParent:GetHeight() / 468))
  win:SetScript("OnShow", function() ns.EditAnchors(true) end)
  win:SetScript("OnHide", function() ns.EditAnchors(false) end)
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
  Add(L.optEdge, "edge")
  Add(L.optFixed, "fixedPointers")
  Add(L.optEdgeLabel, "edgeLabel")
  Add(L.optMinimap, "minimap")
  Add(L.optTest, "test")
  local panel = CreateFrame("Frame", nil, win)
  panel:SetPoint("TOPRIGHT", -8, -40)
  panel:SetSize(338, 398)
  local function Extra(offset, label, key)
    table.insert(win.checks, Checkbox(panel, offset, label, key))
  end
  Extra(-4, T("Радар группы", "Group radar"), "radar")
  Extra(-32, T("Увеличивать баблы с расстоянием", "Scale bubbles with distance"), "smart")
  Extra(-60, T("Дальше (+) и ближе (-)", "Moving away (+) or closer (-)"), "movement")
  win.steppers = {
    Stepper(panel, -94, T("Дальность", "Range"), "range", 50, 200, 10),
    Stepper(panel, -122, T("Размер баблов", "Bubble size"), "scale", .6, 2),
    Stepper(panel, -150, T("Размер стрелок", "Arrow size"), "pointerScale", .6, 2),
    Stepper(panel, -178, T("Размер радара", "Radar size"), "radarScale", .6, 2),
    Stepper(panel, -206, T("Непрозрачность", "Opacity"), "opacity", .3, 1),
  }
  local target = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  target:SetPoint("TOPLEFT", 18, -245)
  local fav = Button(panel, "", 18, -266, 166, function() Customize("favorite") end)
  Button(panel, T("Цвет класса", "Class color"), 190, -266, 132, function() Customize("color") end)
  local function UpdateTarget()
    if not ns.db then return end
    local key = Target()
    local name = key and ns.Safe(UnitName, "target")
    target:SetText(name or T("Выбери сопартийца в цель", "Target a group member"))
    local c = ns.db.colors[key]
    if c then target:SetTextColor(c[1], c[2], c[3]) else target:SetTextColor(1, 1, 1) end
    if key and ns.db.favorite == key then
      fav:SetText(T("Убрать из избранного", "Unfavorite"))
    else
      fav:SetText(T("В избранное", "Set favorite"))
    end
  end
  ns.On("PLAYER_TARGET_CHANGED", UpdateTarget)
  ns.On("GROUP_ROSTER_UPDATE", UpdateTarget)
  table.insert(ns.refreshers, UpdateTarget)
  win.updateTarget = UpdateTarget
  local palette = {
    {1,.34,.32}, {1,.62,.18}, {1,.9,.25}, {.42,1,.42},
    {.2,1,.9}, {.35,.72,1}, {.76,.53,1}, {1,.42,.8},
  }
  for i, color in ipairs(palette) do
    local swatch = CreateFrame("Button", nil, panel)
    swatch:SetSize(32, 22)
    swatch:SetPoint("TOPLEFT", 20 + (i-1)*38, -298)
    local fill = swatch:CreateTexture(nil, "ARTWORK")
    fill:SetAllPoints()
    fill:SetColorTexture(color[1], color[2], color[3], 1)
    swatch:SetScript("OnClick", function() Customize("color", color) end)
  end
  local hint = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  hint:SetPoint("TOPLEFT", 18, -333)
  hint:SetWidth(300)
  hint:SetText(T("Пока настройки открыты, перетащи плашки «Радар» и «Стрелки».", "Drag the Radar and Arrows handles while options are open."))
  Button(panel, T("Вернуть на место", "Reset positions"), 18, -365, 180, function()
    ns.db.radarPos, ns.db.stripPos = nil, nil
    ns.RefreshAll()
  end)
  win:Hide()
end

local function Sync()
  win.updateTarget()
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
