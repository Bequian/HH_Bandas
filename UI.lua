-- =====================================================================
--  HH Bandas - Interfaz para miembros  (/hhb)
-- =====================================================================
local H = HHBandas
local UI = {}
H.UI = UI

-- ---------------------------------------------------------------------
--  Ayudantes de interfaz (también los usa el addon del líder)
-- ---------------------------------------------------------------------
function UI.Window(name, title, w, h, defX)
    local f = CreateFrame("Frame", name, UIParent, "BasicFrameTemplateWithInset")
    f:SetSize(w, h)
    f:SetFrameStrata("HIGH")
    f:SetToplevel(true)            -- al hacer clic, la ventana pasa al frente
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relPoint, x, y = self:GetPoint()
        HHBandasDB.pos = HHBandasDB.pos or {}
        HHBandasDB.pos[name] = { point, relPoint, x, y }   -- recuerda dónde la dejaste
    end)
    f:SetClampedToScreen(true)
    f.defX = defX or 0
    UI.PlaceWindow(f)
    f:SetScale(HHBandasDB.opts.scale or 1)
    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.title:SetPoint("TOP", 0, -5)
    f.title:SetText(title)
    f:Hide()
    tinsert(UISpecialFrames, name) -- se cierra con ESC
    UI.windows = UI.windows or {}
    UI.windows[name] = f
    return f
end

-- Posición guardada o, si no hay, una por defecto (miembro a la izquierda, líder a la derecha)
function UI.PlaceWindow(f)
    f:ClearAllPoints()
    local pos = HHBandasDB.pos and HHBandasDB.pos[f:GetName()]
    if pos then
        f:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
    else
        f:SetPoint("CENTER", UIParent, "CENTER", f.defX, 0)
    end
end

function UI.ApplyScale(scale)
    HHBandasDB.opts.scale = scale
    for _, f in pairs(UI.windows or {}) do f:SetScale(scale) end
end

function UI.ResetPositions()
    HHBandasDB.pos = nil
    for _, f in pairs(UI.windows or {}) do UI.PlaceWindow(f) end
end

function UI.Button(parent, text, w, h, onClick)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(w or 100, h or 22)
    b:SetText(text)
    if onClick then b:SetScript("OnClick", onClick) end
    return b
end

-- Botón "seleccionable" (queda iluminado cuando está activo)
function UI.Toggle(parent, text, w, h, onClick)
    local b = UI.Button(parent, text, w, h, onClick)
    function b:SetActive(on)
        if on then self:LockHighlight() else self:UnlockHighlight() end
        local fs = self:GetFontString()
        if fs then fs:SetTextColor(on and 0.2 or 1, on and 1 or 0.82, on and 0.2 or 0) end
    end
    return b
end

function UI.Label(parent, text, font)
    local fs = parent:CreateFontString(nil, "OVERLAY", font or "GameFontNormal")
    fs:SetText(text or "")
    fs:SetJustifyH("LEFT")
    return fs
end

function UI.Edit(parent, w, maxLetters)
    local e = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    e:SetSize(w or 100, 20)
    e:SetAutoFocus(false)
    if maxLetters then e:SetMaxLetters(maxLetters) end
    e:SetScript("OnEscapePressed", e.ClearFocus)
    e:SetScript("OnEnterPressed", e.ClearFocus)
    return e
end

-- Lista con scroll: createRow(row) arma la fila una vez, updateRow(row, item, i) la rellena
function UI.ScrollList(parent, w, h, rowH, createRow, updateRow)
    local sf = CreateFrame("ScrollFrame", nil, parent, "UIPanelScrollFrameTemplate")
    sf:SetSize(w, h)
    local content = CreateFrame("Frame", nil, sf)
    content:SetSize(w, 1)
    sf:SetScrollChild(content)
    sf.rows = {}
    function sf:SetData(data)
        for i, item in ipairs(data) do
            local row = self.rows[i]
            if not row then
                row = CreateFrame("Button", nil, content)
                row:SetSize(w, rowH)
                row:SetPoint("TOPLEFT", 0, -(i - 1) * rowH)
                row.bg = row:CreateTexture(nil, "BACKGROUND")
                row.bg:SetAllPoints()
                row.bg:SetColorTexture(1, 1, 1, (i % 2 == 0) and 0.04 or 0.08)
                row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
                createRow(row)
                self.rows[i] = row
            end
            row.item = item
            updateRow(row, item, i)
            row:Show()
        end
        for i = #data + 1, #self.rows do self.rows[i]:Hide() end
        content:SetHeight(math.max(1, #data * rowH))
    end
    return sf
end

-- Cuenta inscritos de una banda: devuelve tabla por rol para "Voy" y totales
function H:CountSignups(id)
    local c = { S = 0, Q = 0, N = 0, TANK = 0, HEALER = 0, DPS = 0 }
    for _, s in pairs(HHBandasDB.signups[id] or {}) do
        c[s.st] = (c[s.st] or 0) + 1
        if s.st == "S" then c[s.role] = (c[s.role] or 0) + 1 end
    end
    return c
end

function H:SortedEvents()
    local list = {}
    for _, ev in pairs(HHBandasDB.events) do list[#list + 1] = ev end
    table.sort(list, function(a, b) return (a.when or 0) < (b.when or 0) end)
    return list
end

-- ---------------------------------------------------------------------
--  Ventana del miembro
-- ---------------------------------------------------------------------
local win, profilePanel, bandsPanel

-- Selector de especialización + rol (se usa para principal y secundaria)
local function BuildSelector(parent, y, title, isOff)
    local sel = {}
    local lbl = UI.Label(parent, title)
    lbl:SetPoint("TOPLEFT", 16, y)

    sel.specBtns = {}
    for i = 1, 3 do
        local b = UI.Toggle(parent, "", 150, 24)
        b:SetPoint("TOPLEFT", 16 + (i - 1) * 160, y - 22)
        b:SetScript("OnClick", function()
            local key, rkey = isOff and "off" or "spec", isOff and "offrole" or "role"
            HHBandasChar[key] = i
            HHBandasChar[rkey] = H:GetSpecs(H:MyClass())[i].r[1]
            sel:Refresh()
        end)
        sel.specBtns[i] = b
    end
    if isOff then
        local none = UI.Toggle(parent, "Ninguna", 100, 24, function()
            HHBandasChar.off, HHBandasChar.offrole = nil, nil
            sel:Refresh()
        end)
        none:SetPoint("TOPLEFT", 16 + 3 * 160, y - 22)
        sel.none = none
    end

    sel.roleBtns = {}
    for i, role in ipairs(H.ROLE_ORDER) do
        local b = UI.Toggle(parent, H.ROLE_ICON[role] .. " " .. H.ROLE_NAME[role], 150, 24)
        b:SetPoint("TOPLEFT", 16 + (i - 1) * 160, y - 52)
        b:SetScript("OnClick", function()
            HHBandasChar[isOff and "offrole" or "role"] = role
            sel:Refresh()
        end)
        sel.roleBtns[role] = b
    end

    function sel:Refresh()
        local specs = H:GetSpecs(H:MyClass())
        local cur = HHBandasChar[isOff and "off" or "spec"]
        local curRole = HHBandasChar[isOff and "offrole" or "role"]
        for i = 1, 3 do
            self.specBtns[i]:SetText(specs[i].n)
            self.specBtns[i]:SetActive(cur == i)
        end
        if self.none then self.none:SetActive(cur == nil) end
        local allowed = {}
        if cur and specs[cur] then for _, r in ipairs(specs[cur].r) do allowed[r] = true end end
        for role, b in pairs(self.roleBtns) do
            b:SetEnabled(allowed[role] == true)
            b:SetActive(curRole == role and allowed[role] == true)
        end
    end
    return sel
end

local function BuildProfilePanel(parent)
    local p = CreateFrame("Frame", nil, parent)
    p:SetPoint("TOPLEFT", 8, -60)
    p:SetPoint("BOTTOMRIGHT", -8, 8)

    p.header = UI.Label(p, "", "GameFontHighlightLarge")
    p.header:SetPoint("TOPLEFT", 16, -6)

    p.main = BuildSelector(p, -44, "Especialización principal", false)
    p.off = BuildSelector(p, -144, "Especialización secundaria (opcional)", true)

    local save = UI.Button(p, "Guardar y enviar a la hermandad", 240, 26, function()
        if not H:HasProfile() then
            H:Print("Elige tu especialización principal y tu rol.")
            return
        end
        H:SendProfile()
        p.status:SetText("|cff33ff33Perfil enviado.|r Los oficiales ya pueden verte en el registro.")
    end)
    save:SetPoint("TOPLEFT", 16, -250)

    p.status = UI.Label(p, "", "GameFontHighlightSmall")
    p.status:SetPoint("TOPLEFT", 16, -290)
    p.status:SetWidth(580)

    function p:Refresh()
        local class = H:MyClass()
        local locName = UnitClass("player")
        self.header:SetText(H:ClassColor(class, UnitName("player")) .. "  -  " .. locName .. "  (nivel " .. UnitLevel("player") .. ")")
        self.main:Refresh()
        self.off:Refresh()
        if not H:HasProfile() then
            self.status:SetText("|cffff8000Aún no has registrado tu perfil.|r")
        end
    end
    return p
end

local function EventTooltip(row)
    local ev = row.item
    if not ev then return end
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    GameTooltip:AddLine(ev.name .. " (" .. ev.size .. ")")
    if ev.note ~= "" then GameTooltip:AddLine(ev.note, 1, 1, 1, true) end
    local byRole = { TANK = {}, HEALER = {}, DPS = {} }
    local maybe = {}
    for name, s in pairs(HHBandasDB.signups[ev.id] or {}) do
        local txt = H:NameTag(name, s)
        if s.st == "S" then table.insert(byRole[s.role] or byRole.DPS, txt)
        elseif s.st == "Q" then table.insert(maybe, txt) end
    end
    for _, role in ipairs(H.ROLE_ORDER) do
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(H.ROLE_ICON[role] .. " " .. H.ROLE_NAME[role] .. " (" .. #byRole[role] .. ")")
        if #byRole[role] > 0 then GameTooltip:AddLine(table.concat(byRole[role], ", "), 1, 1, 1, true) end
    end
    if #maybe > 0 then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Tal vez (" .. #maybe .. ")")
        GameTooltip:AddLine(table.concat(maybe, ", "), 1, 1, 1, true)
    end
    GameTooltip:Show()
end

local function BuildBandsPanel(parent)
    local p = CreateFrame("Frame", nil, parent)
    p:SetPoint("TOPLEFT", 8, -60)
    p:SetPoint("BOTTOMRIGHT", -8, 8)

    local useOff = CreateFrame("CheckButton", nil, p, "UICheckButtonTemplate")
    useOff:SetPoint("TOPLEFT", 10, 0)
    useOff.text = UI.Label(useOff, "Inscribirme con mi especialización secundaria", "GameFontHighlightSmall")
    useOff.text:SetPoint("LEFT", useOff, "RIGHT", 2, 0)
    p.useOff = useOff

    p.empty = UI.Label(p, "No hay bandas publicadas todavía.", "GameFontDisable")
    p.empty:SetPoint("TOP", 0, -80)

    local function Sign(row, st)
        H:SignUp(row.item.id, st, p.useOff:GetChecked())
    end

    p.list = UI.ScrollList(p, 590, 350, 80,
        function(row)
            row.title = UI.Label(row, "", "GameFontNormal")
            row.title:SetPoint("TOPLEFT", 8, -6)
            row.info = UI.Label(row, "", "GameFontHighlightSmall")
            row.info:SetPoint("TOPLEFT", 8, -26)
            row.owner = UI.Label(row, "", "GameFontDisableSmall")
            row.owner:SetPoint("TOPLEFT", 8, -42)
            row.mine = UI.Label(row, "", "GameFontHighlightSmall")
            row.mine:SetPoint("TOPLEFT", 8, -58)
            row.yes = UI.Button(row, "Voy", 114, 22, function() Sign(row, "S") end)
            row.yes:SetPoint("TOPRIGHT", -124, -6)
            row.no = UI.Button(row, "No voy", 114, 22, function() Sign(row, "N") end)
            row.no:SetPoint("LEFT", row.yes, "RIGHT", 4, 0)
            -- se activa solo cuando el líder ya envió los grupos
            row.groups = UI.Button(row, "Ver grupos", 232, 22, function() H:ShowGroups(row.item.id) end)
            row.groups:SetPoint("TOPLEFT", row.yes, "BOTTOMLEFT", 0, -6)
            row:SetScript("OnEnter", EventTooltip)
            row:SetScript("OnLeave", GameTooltip_Hide)
        end,
        function(row, ev)
            local cancelled = ev.status == "X"
            local lowLvl = not H:MeetsLevel(ev, UnitLevel("player"))
            row.title:SetText((cancelled and "|cffff4040[CANCELADA]|r " or "") .. ev.name .. "  |cffaaaaaa(" .. ev.size .. ")|r"
                .. ((ev.minlvl or 0) > 0 and ("  " .. (lowLvl and "|cffff4040" or "|cffaaaaaa") .. "Nv. " .. ev.minlvl .. "+|r") or ""))
            local c = H:CountSignups(ev.id)
            local dps = ev.size - ev.tanks - ev.heals
            row.info:SetText(("%s |cffaaaaaa(tu hora)|r  -  %s  %d/%d   %s  %d/%d   %s  %d/%d"):format(
                H:FormatDate(ev.when),
                H.ROLE_ICON.TANK, c.TANK, ev.tanks, H.ROLE_ICON.HEALER, c.HEALER, ev.heals,
                H.ROLE_ICON.DPS, c.DPS, dps))
            local s = HHBandasDB.signups[ev.id] and HHBandasDB.signups[ev.id][H.me]
            local a = HHBandasDB.assign[ev.id] and HHBandasDB.assign[ev.id][H.me]
            local declined = HHBandasChar.declined and HHBandasChar.declined[ev.id]
            local txt = s and ("Tu respuesta: " .. H.STATUS_NAME.S .. " como " .. H.ROLE_NAME[s.role])
                or (declined and ("Tu respuesta: " .. H.STATUS_NAME.N)) or "|cffaaaaaaNo has respondido|r"
            if a and a.st == "C" then txt = txt .. "   |cff33ff33Confirmado - grupo " .. (a.g or "?") .. "|r"
            elseif a and a.st == "B" then txt = txt .. "   |cffffd100Banca|r" end
            row.mine:SetText(txt)
            row.owner:SetText("Creada por: " .. (ev.leader and H:Display(ev.leader) or "?") .. (ev.note ~= "" and ("   -   " .. ev.note) or ""))
            local ready = H:HasGroups(ev.id)
            row.groups:SetEnabled(ready)
            row.groups:SetText(ready and "Ver grupos" or "Grupos aún no armados")
            row.yes:SetEnabled(not cancelled and not lowLvl)
            row.no:SetEnabled(not cancelled)
        end)
    p.list:SetPoint("TOPLEFT", 4, -34)

    function p:Refresh()
        local list = H:SortedEvents()
        self.list:SetData(list)
        self.empty:SetShown(#list == 0)
    end
    return p
end

local function ShowTab(which)
    profilePanel:SetShown(which == "profile")
    bandsPanel:SetShown(which == "bands")
    win.tabProfile:SetActive(which == "profile")
    win.tabBands:SetActive(which == "bands")
    if which == "profile" then profilePanel:Refresh() else bandsPanel:Refresh() end
end

local function CreateWindow()
    win = UI.Window("HHBandasFrame", "HH Bandas - HustlinHitmans", 640, 500, -440)
    win.tabProfile = UI.Toggle(win, "Mi perfil", 120, 24, function() ShowTab("profile") end)
    win.tabProfile:SetPoint("TOPLEFT", 16, -30)
    win.tabBands = UI.Toggle(win, "Bandas", 120, 24, function() ShowTab("bands") end)
    win.tabBands:SetPoint("LEFT", win.tabProfile, "RIGHT", 6, 0)
    win.sync = UI.Button(win, "Actualizar", 110, 24, function() H:Sync() end)
    win.sync:SetPoint("LEFT", win.tabBands, "RIGHT", 6, 0)
    win.sync:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine("Actualizar")
        GameTooltip:AddLine("Trae las bandas, inscripciones y grupos que se publicaron mientras estabas desconectado.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    win.sync:SetScript("OnLeave", GameTooltip_Hide)
    -- Solo visible para Lider, Mano derecha y Oficial
    win.leaderBtn = UI.Button(win, "Panel del líder", 140, 24, function()
        if H.Lider then H.Lider:Toggle() end
    end)
    win.leaderBtn:SetPoint("TOPRIGHT", -16, -30)
    win.leaderBtn:Hide()
    profilePanel = BuildProfilePanel(win)
    bandsPanel = BuildBandsPanel(win)
    H:On(function()
        if win:IsShown() and bandsPanel:IsShown() then bandsPanel:Refresh() end
        if H.groupsWin and H.groupsWin:IsShown() then H.groupsWin:Refresh() end
    end)
end

-- Muestra el botón del líder solo a quien tenga rango con permisos
function H:UpdateLeaderAccess()
    local ok = H.me ~= nil and IsInGuild() and H:IsOfficer(H.me)
    if win then win.leaderBtn:SetShown(ok) end
    if not ok and HHBandasLiderFrame and HHBandasLiderFrame:IsShown() then
        HHBandasLiderFrame:Hide()
    end
end

function H:Toggle(tab)
    if not win then CreateWindow() end
    H:UpdateLeaderAccess()
    if win:IsShown() and not tab then win:Hide() return end
    win:Show()
    ShowTab(tab or (H:HasProfile() and "bands" or "profile"))
end

-- ---------------------------------------------------------------------
--  Visor de grupos (solo lectura, para todos los miembros)
-- ---------------------------------------------------------------------
function H:HasGroups(id)
    for _, a in pairs(HHBandasDB.assign[id] or {}) do
        if a.st == "C" and a.g then return true end
    end
    return false
end

local function CreateGroupsWindow()
    local gw = UI.Window("HHBandasGruposFrame", "Grupos de la banda", 580, 360, 0)
    gw.header = UI.Label(gw, "", "GameFontHighlight")
    gw.header:SetPoint("TOPLEFT", 16, -32)
    gw.boxes = {}
    for g = 1, 8 do
        local box = CreateFrame("Frame", nil, gw)
        box:SetSize(132, 118)
        local col, rowN = (g - 1) % 4, math.floor((g - 1) / 4)
        box:SetPoint("TOPLEFT", 14 + col * 138, -56 - rowN * 124)
        box.bg = box:CreateTexture(nil, "BACKGROUND")
        box.bg:SetAllPoints()
        box.bg:SetColorTexture(0, 0, 0, 0.35)
        box.title = UI.Label(box, "Grupo " .. g, "GameFontNormal")
        box.title:SetPoint("TOPLEFT", 6, -5)
        box.lines = {}
        for i = 1, 5 do
            local fs = UI.Label(box, "", "GameFontHighlightSmall")
            fs:SetPoint("TOPLEFT", 6, -22 - (i - 1) * 18)
            fs:SetWidth(124)
            box.lines[i] = fs
        end
        gw.boxes[g] = box
    end
    gw.bench = UI.Label(gw, "", "GameFontHighlightSmall")
    gw.bench:SetPoint("TOPLEFT", 16, -310)
    gw.bench:SetWidth(548)

    local ROLE_SORT = { TANK = 1, HEALER = 2, DPS = 3 }
    function gw:Refresh()
        local id = self.id
        local ev = HHBandasDB.events[id]
        if not ev then self:Hide() return end
        self.header:SetText(ev.name .. " (" .. ev.size .. ")  -  " .. H:FormatDate(ev.when))
        local sg = HHBandasDB.signups[id] or {}
        local groups, bench = {}, {}
        for g = 1, 8 do groups[g] = {} end
        for name, a in pairs(HHBandasDB.assign[id] or {}) do
            if a.st == "C" and a.g and groups[a.g] then table.insert(groups[a.g], name)
            elseif a.st == "B" then table.insert(bench, H:NameTagStatus(name, sg[name])) end
        end
        local ng = math.floor(ev.size / 5)
        for g = 1, 8 do
            local box = self.boxes[g]
            box:SetShown(g <= ng)
            table.sort(groups[g], function(x, y)
                local rx = ROLE_SORT[(sg[x] or {}).role or "DPS"] or 3
                local ry = ROLE_SORT[(sg[y] or {}).role or "DPS"] or 3
                if rx ~= ry then return rx < ry end
                return x < y
            end)
            for i = 1, 5 do
                local who = groups[g][i]
                if who then
                    local s = sg[who] or {}
                    local me = H:Norm(who) == H:Norm(H.me)
                    box.lines[i]:SetText((H.ROLE_ICON[s.role or "DPS"] or "") .. " " .. H:NameTagStatus(who, s) .. (me and " |cff00ff00<|r" or ""))
                else
                    box.lines[i]:SetText("|cff555555vacío|r")
                end
            end
        end
        self.bench:SetText(#bench > 0 and ("|cffffd100Banca:|r " .. table.concat(bench, ", ")) or "")
    end
    return gw
end

function H:ShowGroups(id)
    if not H:HasGroups(id) then
        H:Print("Los grupos de esta banda aún no están armados.")
        return
    end
    if not H.groupsWin then H.groupsWin = CreateGroupsWindow() end
    H.groupsWin.id = id
    H.groupsWin:Show()
    H.groupsWin:Refresh()
end

-- ---------------------------------------------------------------------
--  Comandos
-- ---------------------------------------------------------------------
SLASH_HHBANDAS1 = "/hhb"
SLASH_HHBANDAS2 = "/hhbandas"
SlashCmdList.HHBANDAS = function(msg)
    local cmd, arg = (msg or ""):lower():match("^(%S*)%s*(.-)$")
    if cmd == "perfil" then
        H:Toggle("profile")
    elseif cmd == "rango" and tonumber(arg) then
        HHBandasDB.opts.officerRank = tonumber(arg)
        HHBandasDB.opts.rankManual = true
        H:Print("Se aceptarán bandas de rangos 0 a " .. arg .. " (0 = Lider, 1 = Mano derecha, 2 = Oficial).")
    elseif cmd == "rango" then
        HHBandasDB.opts.rankManual = nil
        HHBandasDB.opts.officerRank = H.DEFAULT_OFFICER_RANK
        H:Print("Rangos con permiso restablecidos: Lider, Mano derecha y Oficial.")
    elseif cmd == "escala" and tonumber(arg) then
        local sc = math.max(0.5, math.min(1.5, tonumber(arg)))
        UI.ApplyScale(sc)
        H:Print("Escala de las ventanas: " .. sc)
    elseif cmd == "minimapa" then
        if H.ToggleMinimap then H:ToggleMinimap() end
    elseif cmd == "reset" then
        UI.ResetPositions()
        H:Print("Posición de las ventanas restablecida.")
    elseif cmd == "diag" then
        H:Print("UnitName:", UnitName("player"), "| clave usada:", H.me or "?", "| rango:", (select(2, GetGuildInfo("player"))) or "?")
        H:Print("En la lista de hermandad:", H:GuildInfo(H.me or "") and "sí" or "NO", "| oficial:", tostring(H:IsOfficer(H.me)))
    elseif cmd == "debug" then
        HHBandasDB.opts.debug = not HHBandasDB.opts.debug
        H:Print("Depuración:", HHBandasDB.opts.debug and "activada" or "desactivada")
    elseif cmd == "ayuda" or cmd == "help" then
        H:Print("/hhb  - abrir ventana   |   /hhb perfil   |   /hhb rango N (rango máximo con permisos, por defecto 2)  |  /hhb rango (restablecer)")
        H:Print("/hhb escala 0.8 (tamaño de ventanas)  |  /hhb reset (posición de ventanas)  |  /hhb minimapa (icono)")
    else
        H:Toggle()
    end
end
