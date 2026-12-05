-- GroupBeacon: round button on the minimap edge. Left click opens the
-- options, right click toggles the addon, drag moves it around the minimap.
local _, ns = ...
local L = ns.L

local ICON = ns.MEDIA .. "Icon"
local button

local function Place()
  local a = math.rad(ns.db.minimapAngle or 40)
  local r = (Minimap:GetWidth() / 2) + 5
  button:ClearAllPoints()
  button:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * r, math.sin(a) * r)
end

local function FollowCursor()
  local mx, my = Minimap:GetCenter()
  local scale = Minimap:GetEffectiveScale()
  local cx, cy = GetCursorPosition()
  cx, cy = cx / scale, cy / scale
  ns.db.minimapAngle = math.deg(math.atan2(cy - my, cx - mx)) % 360
  Place()
end

local function Tooltip(self)
  GameTooltip:SetOwner(self, "ANCHOR_LEFT")
  GameTooltip:AddLine("|cff66ccffGroupBeacon|r " .. ns.VERSION)
  GameTooltip:AddLine(ns.db.enabled and L.mmOn or L.mmOff, 1, 1, 1)
  GameTooltip:AddLine(L.mmHint, 0.8, 0.8, 0.8, true)
  GameTooltip:Show()
end

local function Build()
  button = CreateFrame("Button", "GroupBeaconMinimapButton", Minimap)
  button:SetSize(31, 31)
  button:SetFrameStrata("MEDIUM")
  button:SetFrameLevel(8)
  button:SetMovable(true)
  button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  button:RegisterForDrag("LeftButton")
  button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

  local bg = button:CreateTexture(nil, "BACKGROUND")
  bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
  bg:SetSize(20, 20)
  bg:SetPoint("CENTER", 0, 1)

  button.icon = button:CreateTexture(nil, "ARTWORK")
  button.icon:SetTexture(ICON)
  button.icon:SetSize(20, 20)
  button.icon:SetPoint("CENTER", 0, 1)

  local border = button:CreateTexture(nil, "OVERLAY")
  border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  border:SetSize(53, 53)
  border:SetPoint("TOPLEFT")

  button:SetScript("OnClick", function(self, which)
    if which == "RightButton" then
      ns.db.enabled = not ns.db.enabled
      ns.RefreshAll()
      ns.Print(ns.db.enabled and L.mmOn or L.mmOff)
      if GameTooltip:IsOwned(self) then Tooltip(self) end
    else
      ns.ToggleOptions()
    end
  end)
  button:SetScript("OnDragStart", function(self)
    self:SetScript("OnUpdate", FollowCursor)
    GameTooltip:Hide()
  end)
  button:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
  button:SetScript("OnEnter", Tooltip)
  button:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

function ns.UpdateMinimapButton()
  if not ns.db or not Minimap then return end
  if not ns.db.minimap then
    if button then button:Hide() end
    return
  end
  if not button then Build() end
  button.icon:SetDesaturated(not ns.db.enabled)
  Place()
  button:Show()
end
table.insert(ns.refreshers, ns.UpdateMinimapButton)

ns.On("PLAYER_LOGIN", ns.UpdateMinimapButton)

-- Addon compartment (the addon list button by the minimap on newer clients).
function GroupBeacon_OnCompartmentClick()
  ns.ToggleOptions()
end
