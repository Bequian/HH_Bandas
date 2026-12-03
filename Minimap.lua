-- =====================================================================
--  HH Bandas - Botón del minimapa + menú de addons (compartimento)
-- =====================================================================
local H = HHBandas
local ICON = "Interface\\AddOns\\HH_Bandas\\Media\\icon"

local function OpenMain() H:Toggle() end

local function OpenLeader()
    if H.Lider and H.me and IsInGuild() and H:IsOfficer(H.me) then
        H.Lider:Toggle()
    else
        H:Toggle()
    end
end

local function FillTooltip(tt)
    tt:AddLine("|cffff8000HH|r Bandas")
    tt:AddLine("Clic izquierdo: abrir bandas", 1, 1, 1)
    if H.me and IsInGuild() and H:IsOfficer(H.me) then
        tt:AddLine("Clic derecho: panel del líder", 1, 1, 1)
    end
    tt:AddLine("Arrastrar: mover el botón", 0.7, 0.7, 0.7)
end

-- ---------------------------------------------------------------------
--  Botón alrededor del minimapa
-- ---------------------------------------------------------------------
local btn

local function UpdatePosition()
    local angle = math.rad(HHBandasDB.minimap.angle or 210)
    local radius = (Minimap:GetWidth() / 2) + 10
    btn:ClearAllPoints()
    btn:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

local function CreateButton()
    HHBandasDB.minimap = HHBandasDB.minimap or { angle = 210, hide = false }

    btn = CreateFrame("Button", "HHBandasMinimapButton", Minimap)
    btn:SetSize(31, 31)
    btn:SetFrameStrata("MEDIUM")
    btn:SetFrameLevel(8)
    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    btn:RegisterForDrag("LeftButton")
    btn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    local bg = btn:CreateTexture(nil, "BACKGROUND")
    bg:SetSize(24, 24)
    bg:SetPoint("CENTER")
    bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")

    local icon = btn:CreateTexture(nil, "ARTWORK")
    icon:SetSize(20, 20)
    icon:SetPoint("CENTER")
    icon:SetTexture(ICON)

    local border = btn:CreateTexture(nil, "OVERLAY")
    border:SetSize(50, 50)
    border:SetPoint("TOPLEFT")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

    btn:SetScript("OnClick", function(_, mouse)
        if mouse == "RightButton" then OpenLeader() else OpenMain() end
    end)
    btn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        FillTooltip(GameTooltip)
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", GameTooltip_Hide)

    -- Arrastrar alrededor del minimapa (guarda el ángulo)
    btn:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local px, py = GetCursorPosition()
            local scale = Minimap:GetEffectiveScale()
            px, py = px / scale, py / scale
            HHBandasDB.minimap.angle = math.deg(math.atan2(py - my, px - mx))
            UpdatePosition()
        end)
    end)
    btn:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)

    UpdatePosition()
    btn:SetShown(not HHBandasDB.minimap.hide)
end

function H:ToggleMinimap()
    HHBandasDB.minimap.hide = not HHBandasDB.minimap.hide
    if btn then btn:SetShown(not HHBandasDB.minimap.hide) end
    H:Print("Botón del minimapa: " .. (HHBandasDB.minimap.hide and "oculto" or "visible"))
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", CreateButton)

-- ---------------------------------------------------------------------
--  Menú de addons del minimapa (compartimento, ver ## AddonCompartmentFunc en el .toc)
-- ---------------------------------------------------------------------
function HHBandas_OnAddonCompartmentClick(_, mouse)
    if mouse == "RightButton" then OpenLeader() else OpenMain() end
end

function HHBandas_OnAddonCompartmentEnter(_, frame)
    GameTooltip:SetOwner(frame, "ANCHOR_LEFT")
    FillTooltip(GameTooltip)
    GameTooltip:Show()
end

function HHBandas_OnAddonCompartmentLeave()
    GameTooltip:Hide()
end
