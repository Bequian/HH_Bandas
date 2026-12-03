-- =====================================================================
--  HH Bandas - Líder: interfaz  (/hhl)
-- =====================================================================
local H = HHBandas
local L = H.Lider
local UI = H.UI

local win
local sel          -- id de la banda seleccionada
local mode = "config"
local panels = {}

local function DB() return HHBandasDB end
local function CurEvent() return sel and DB().events[sel] end

local function Refresh()
    if not win or not win:IsShown() then return end
    win.events:SetData(H:SortedEvents())
    for k, p in pairs(panels) do
        p:SetShown(k == mode)
    end
    for k, b in pairs(win.tabs) do b:SetActive(k == mode) end
    local ev = CurEvent()
    win.tabs.signups:SetEnabled(ev ~= nil)
    win.tabs.groups:SetEnabled(ev ~= nil)
    if panels[mode] and panels[mode].Refresh then panels[mode]:Refresh() end
end
L.Refresh = Refresh

local function SetMode(m) mode = m Refresh() end

-- ---------------------------------------------------------------------
--  Panel: Configurar banda
-- ---------------------------------------------------------------------
local function BuildConfig(parent)
    local p = CreateFrame("Frame", nil, parent)
    p:SetAllPoints()
    local size = 40

    local t = UI.Label(p, "Nombre de la banda")
    t:SetPoint("TOPLEFT", 10, -10)
    p.name = UI.Edit(p, 260, 40)
    p.name:SetPoint("TOPLEFT", 16, -28)

    local x = 10
    for i, pr in ipairs(H.PRESETS) do
        local b = UI.Button(p, pr.k, 60, 20, function()
            p.name:SetText(pr.n)
            p:SetRaidSize(pr.size, true)
        end)
        b:SetPoint("TOPLEFT", x + (i - 1) * 64, -54)
    end

    local ts = UI.Label(p, "Tamaño")
    ts:SetPoint("TOPLEFT", 10, -88)
    p.sizeBtns = {}
    for i, n in ipairs({ 10, 20, 40 }) do
        local b = UI.Toggle(p, n .. " jugadores", 100, 22, function() p:SetRaidSize(n, true) end)
        b:SetPoint("TOPLEFT", 10 + (i - 1) * 104, -106)
        p.sizeBtns[n] = b
    end

    local td = UI.Label(p, "Fecha (dd/mm)")
    td:SetPoint("TOPLEFT", 10, -140)
    p.date = UI.Edit(p, 60, 5)
    p.date:SetPoint("TOPLEFT", 16, -158)
    local th = UI.Label(p, "Hora (hh:mm)")
    th:SetPoint("TOPLEFT", 120, -140)
    p.hour = UI.Edit(p, 60, 5)
    p.hour:SetPoint("TOPLEFT", 126, -158)
    local tl = UI.Label(p, "Nivel mínimo")
    tl:SetPoint("TOPLEFT", 230, -140)
    p.minlvl = UI.Edit(p, 40, 2)
    p.minlvl:SetNumeric(true)
    p.minlvl:SetPoint("TOPLEFT", 236, -158)

    local tt = UI.Label(p, "Tanques")
    tt:SetPoint("TOPLEFT", 10, -190)
    p.tanks = UI.Edit(p, 40, 2)
    p.tanks:SetNumeric(true)
    p.tanks:SetPoint("TOPLEFT", 16, -208)
    local thl = UI.Label(p, "Healers")
    thl:SetPoint("TOPLEFT", 120, -190)
    p.heals = UI.Edit(p, 40, 2)
    p.heals:SetNumeric(true)
    p.heals:SetPoint("TOPLEFT", 126, -208)
    p.dps = UI.Label(p, "", "GameFontHighlight")
    p.dps:SetPoint("TOPLEFT", 230, -210)
    local function UpdDps()
        local d = size - (tonumber(p.tanks:GetText()) or 0) - (tonumber(p.heals:GetText()) or 0)
        p.dps:SetText(H.ROLE_ICON.DPS .. " DPS: " .. d)
    end
    p.tanks:SetScript("OnTextChanged", UpdDps)
    p.heals:SetScript("OnTextChanged", UpdDps)

    local tn = UI.Label(p, "Nota (requisitos, punto de encuentro, etc.)")
    tn:SetPoint("TOPLEFT", 10, -240)
    p.note = UI.Edit(p, 480, 120)
    p.note:SetPoint("TOPLEFT", 16, -258)

    p.publish = UI.Button(p, "Publicar", 140, 26, function()
        local when = L:ParseDate(p.date:GetText(), p.hour:GetText())
        local name = strtrim(p.name:GetText() or "")
        if name == "" then H:Print("Ponle un nombre a la banda.") return end
        if not when then H:Print("Fecha u hora inválida. Usa dd/mm y hh:mm, ej: 05/12 y 21:00.") return end
        local ev = L:SaveEvent({
            id = sel, name = name, size = size, when = when,
            tanks = tonumber(p.tanks:GetText()) or 0, heals = tonumber(p.heals:GetText()) or 0,
            minlvl = tonumber(p.minlvl:GetText()) or 0,
            note = p.note:GetText(),
        })
        if ev then sel = ev.id Refresh() end
    end)
    p.publish:SetPoint("TOPLEFT", 10, -300)

    p.cancel = UI.Button(p, "Cancelar banda", 140, 26, function()
        if sel then L:CancelEvent(sel) end
    end)
    p.cancel:SetPoint("LEFT", p.publish, "RIGHT", 8, 0)

    p.delete = UI.Button(p, "Borrar", 100, 26, function()
        if sel then L:DeleteEvent(sel) sel = nil Refresh() end
    end)
    p.delete:SetPoint("LEFT", p.cancel, "RIGHT", 8, 0)

    p.help = UI.Label(p, "Los miembros con HH Bandas reciben la banda al instante. Los que estén\ndesconectados la recibirán al entrar si hay un oficial con este addon conectado.", "GameFontDisableSmall")
    p.help:SetPoint("TOPLEFT", 10, -345)

    p.owner = UI.Label(p, "", "GameFontHighlight")
    p.owner:SetPoint("TOPRIGHT", -16, -10)

    function p:SetRaidSize(n, resetComp)
        size = n
        for k, b in pairs(self.sizeBtns) do b:SetActive(k == n) end
        if resetComp then
            local c = H.DEFAULT_COMP[n]
            self.tanks:SetText(tostring(c[1]))
            self.heals:SetText(tostring(c[2]))
        end
        UpdDps()
    end

    function p:Refresh()
        local ev = CurEvent()
        if ev and (self.loadedId ~= ev.id or self.loadedV ~= ev.v) then
            -- solo recarga los campos al cambiar de banda (no pisa lo que estás escribiendo)
            self.loadedId, self.loadedV = ev.id, ev.v
            self.name:SetText(ev.name)
            self.date:SetText(date("%d/%m", ev.when))
            self.hour:SetText(date("%H:%M", ev.when))
            self.minlvl:SetText(tostring(ev.minlvl or 0))
            self:SetRaidSize(ev.size, false)
            self.tanks:SetText(tostring(ev.tanks))
            self.heals:SetText(tostring(ev.heals))
            self.note:SetText(ev.note or "")
        end
        if ev then
            local mine = ev.leader and H:Norm(ev.leader) == H:Norm(H.me)
            self.owner:SetText("Creada por: " .. (mine and "|cff33ff33ti|r" or ("|cffffd100" .. (ev.leader and H:Display(ev.leader) or "?") .. "|r")))
            self.publish:SetText("Actualizar")
            self.cancel:SetText(ev.status == "X" and "Reactivar banda" or "Cancelar banda")
            self.cancel:Enable()
            self.delete:Enable()
        else
            self.owner:SetText("|cffaaaaaaBanda nueva|r")
            self.publish:SetText("Publicar")
            self.cancel:Disable()
            self.delete:Disable()
            UpdDps()
        end
    end

    function p:Clear()
        self.name:SetText("")
        self.date:SetText(date("%d/%m"))
        self.hour:SetText("21:00")
        self.minlvl:SetText("60")
        self.note:SetText("")
        self:SetRaidSize(40, true)
        self.loadedId, self.loadedV = nil, nil
    end
    return p
end

-- ---------------------------------------------------------------------
--  Panel: Inscritos
-- ---------------------------------------------------------------------
local ST_ORDER = { S = 1, Q = 2, N = 3 }
local ROLE_SORT = { TANK = 1, HEALER = 2, DPS = 3 }

local function AssignText(a)
    if not a then return "|cff888888-|r" end
    if a.st == "C" then return "|cff33ff33Confirmado|r" .. (a.g and (" G" .. a.g) or "") end
    return "|cffffd100Banca|r"
end

local function BuildSignups(parent)
    local p = CreateFrame("Frame", nil, parent)
    p:SetAllPoints()

    p.header = UI.Label(p, "", "GameFontHighlight")
    p.header:SetPoint("TOPLEFT", 10, -6)
    p.header:SetWidth(520)
    p.header2 = UI.Label(p, "", "GameFontHighlightSmall")
    p.header2:SetPoint("TOPLEFT", 10, -24)
    p.header2:SetWidth(520)

    -- encabezados en la misma posición que cada columna (lista en x=6)
    for _, c in ipairs({ { "Nombre", 4 }, { "Especialización", 160 }, { "Rol", 285 }, { "Respuesta", 330 }, { "Asignación", 410 } }) do
        local h = UI.Label(p, c[1], "GameFontNormalSmall")
        h:SetPoint("TOPLEFT", 6 + c[2], -44)
    end

    p.list = UI.ScrollList(p, 500, 196, 20,
        function(row)
            row.name = UI.Label(row, "", "GameFontHighlightSmall")
            row.name:SetPoint("LEFT", 4, 0)
            row.spec = UI.Label(row, "", "GameFontHighlightSmall")
            row.spec:SetPoint("LEFT", 160, 0)
            row.role = UI.Label(row, "", "GameFontHighlightSmall")
            row.role:SetPoint("LEFT", 290, 0)
            row.st = UI.Label(row, "", "GameFontHighlightSmall")
            row.st:SetPoint("LEFT", 330, 0)
            row.as = UI.Label(row, "", "GameFontHighlightSmall")
            row.as:SetPoint("LEFT", 410, 0)
            row:SetScript("OnClick", function(self)
                if sel then L:CycleAssign(sel, self.item.name) end
            end)
            row:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:AddLine(H:Display(self.item.name, self.item.s))
                if H:IsOnline(self.item.name) == false then GameTooltip:AddLine("Desconectado", 0.5, 0.5, 0.5) end
                local prof = DB().roster[self.item.name]
                if prof and prof.off then
                    GameTooltip:AddLine("Secundaria: " .. H:SpecName(prof.class, prof.off) .. " (" .. H.ROLE_NAME[prof.offrole or "DPS"] .. ")", 1, 1, 1)
                end
                if self.item.s.manual then GameTooltip:AddLine("Agregado manualmente", 0.7, 0.7, 0.7) end
                GameTooltip:AddLine("Clic: Confirmado > Banca > sin asignar", 0.5, 0.8, 1)
                GameTooltip:Show()
            end)
            row:SetScript("OnLeave", GameTooltip_Hide)
        end,
        function(row, it)
            local s = it.s
            row.name:SetText(H:NameTagStatus(it.name, s))
            row.spec:SetText(H:SpecName(s.class, s.spec))
            row.role:SetText(H.ROLE_ICON[s.role] or "")
            row.st:SetText(H.STATUS_NAME[s.st] or "?")
            row.as:SetText(AssignText(it.a))
        end)
    p.list:SetPoint("TOPLEFT", 6, -60)

    -- Las asignaciones se envían solas a los miembros al hacer cambios
    local y = -270
    local b1 = UI.Button(p, "Auto-armar", 250, 24, function() if sel then L:AutoBuild(sel) end end)
    b1:SetPoint("TOPLEFT", 10, y)
    local b4 = UI.Button(p, "Anunciar en /hermandad", 250, 24, function() if sel then L:Announce(sel) end end)
    b4:SetPoint("LEFT", b1, "RIGHT", 8, 0)

    local ml = UI.Label(p, "Agregar a alguien sin addon (nombre y rol):", "GameFontNormalSmall")
    ml:SetPoint("TOPLEFT", 10, y - 40)
    p.manual = UI.Edit(p, 150, 40)
    p.manual:SetPoint("TOPLEFT", 16, y - 56)
    local mx = 176
    for _, role in ipairs(H.ROLE_ORDER) do
        local b = UI.Button(p, H.ROLE_ICON[role] .. " " .. H.ROLE_NAME[role], 106, 20, function()
            if sel then
                L:ManualSign(sel, strtrim(p.manual:GetText() or ""), nil, role)
                p.manual:SetText("")
            end
        end)
        b:SetPoint("TOPLEFT", mx, y - 56)
        mx = mx + 112
    end

    function p:Refresh()
        local ev = CurEvent()
        if not ev then return end
        local sg = DB().signups[sel] or {}
        local a = DB().assign[sel] or {}
        local list, conf = {}, { TANK = 0, HEALER = 0, DPS = 0, total = 0 }
        for name, s in pairs(sg) do
            list[#list + 1] = { name = name, s = s, a = a[name] }
            if a[name] and a[name].st == "C" then
                conf[s.role] = (conf[s.role] or 0) + 1
                conf.total = conf.total + 1
            end
        end
        table.sort(list, function(x, y)
            local ox, oy = ST_ORDER[x.s.st] or 9, ST_ORDER[y.s.st] or 9
            if ox ~= oy then return ox < oy end
            local rx, ry = ROLE_SORT[x.s.role] or 9, ROLE_SORT[y.s.role] or 9
            if rx ~= ry then return rx < ry end
            return (x.s.t or 0) < (y.s.t or 0)
        end)
        self.list:SetData(list)
        local c = H:CountSignups(sel)
        self.header:SetText(("%s - %s"):format(ev.name, H:FormatDate(ev.when)))
        self.header2:SetText(("Inscritos: %d     |     Confirmados %d/%d   %s %d   %s %d   %s %d"):format(
            c.S, conf.total, ev.size,
            H.ROLE_ICON.TANK, conf.TANK, H.ROLE_ICON.HEALER, conf.HEALER, H.ROLE_ICON.DPS, conf.DPS))
    end
    return p
end

-- ---------------------------------------------------------------------
--  Panel: Grupos
-- ---------------------------------------------------------------------
local function BuildGroups(parent)
    local p = CreateFrame("Frame", nil, parent)
    p:SetAllPoints()
    p.boxes = {}
    for g = 1, 8 do
        local box = CreateFrame("Frame", nil, p)
        box:SetSize(126, 120)
        box.bg = box:CreateTexture(nil, "BACKGROUND")
        box.bg:SetAllPoints()
        box.bg:SetColorTexture(0, 0, 0, 0.35)
        local col, rowN = (g - 1) % 4, math.floor((g - 1) / 4)
        box:SetPoint("TOPLEFT", 8 + col * 130, -8 - rowN * 126)
        box.title = UI.Label(box, "Grupo " .. g, "GameFontNormal")
        box.title:SetPoint("TOPLEFT", 6, -6)
        box.slots = {}
        for i = 1, 5 do
            local b = CreateFrame("Button", nil, box)
            b:SetSize(116, 18)
            b:SetPoint("TOPLEFT", 6, -22 - (i - 1) * 19)
            b.text = UI.Label(b, "", "GameFontHighlightSmall")
            b.text:SetPoint("LEFT")
            b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
            b:SetScript("OnClick", function(self)
                if sel and self.who then L:CycleGroup(sel, self.who) end
            end)
            b:SetScript("OnEnter", function(self)
                if not self.who then return end
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:AddLine(self.who)
                GameTooltip:AddLine("Clic: mover al siguiente grupo", 0.5, 0.8, 1)
                GameTooltip:Show()
            end)
            b:SetScript("OnLeave", GameTooltip_Hide)
            box.slots[i] = b
        end
        p.boxes[g] = box
    end

    p.extra = UI.Label(p, "", "GameFontHighlightSmall")
    p.extra:SetPoint("TOPLEFT", 10, -262)
    p.extra:SetWidth(520)

    local y = -284
    local b1 = UI.Button(p, "Re-armar grupos", 166, 24, function() if sel then L:BuildGroups(sel) end end)
    b1:SetPoint("TOPLEFT", 10, y)
    local b3 = UI.Button(p, "Invitar confirmados", 166, 24, function() if sel then L:InviteConfirmed(sel) end end)
    b3:SetPoint("LEFT", b1, "RIGHT", 5, 0)
    local b4 = UI.Button(p, "Ordenar banda", 166, 24, function() if sel then L:ApplyGroups(sel) end end)
    b4:SetPoint("LEFT", b3, "RIGHT", 5, 0)

    -- Todo en uno: anuncia, invita y ordena a medida que aceptan
    local start = UI.Button(p, "Iniciar banda (anunciar + invitar + ordenar)", 508, 28, function()
        if sel then L:StartRaid(sel) end
    end)
    start:SetPoint("TOPLEFT", b1, "BOTTOMLEFT", 0, -8)

    local help = UI.Label(p, "Iniciar banda invita a los confirmados conectados, avisa quién está desconectado y\nordena los grupos solo mientras van aceptando (10 min). Gris oscuro = desconectado.", "GameFontDisableSmall")
    help:SetPoint("TOPLEFT", 10, y - 74)

    function p:Refresh()
        local ev = CurEvent()
        if not ev then return end
        local ng = math.floor(ev.size / 5)
        local sg = DB().signups[sel] or {}
        local groups, noGroup = {}, {}
        for g = 1, 8 do groups[g] = {} end
        for name, a in pairs(DB().assign[sel] or {}) do
            if a.st == "C" then
                if a.g and groups[a.g] then table.insert(groups[a.g], name) else table.insert(noGroup, name) end
            end
        end
        for g = 1, 8 do
            local box = self.boxes[g]
            box:SetShown(g <= ng or #groups[g] > 0)
            table.sort(groups[g], function(x, y)
                local rx = ROLE_SORT[(sg[x] or {}).role or "DPS"]
                local ry = ROLE_SORT[(sg[y] or {}).role or "DPS"]
                if rx ~= ry then return rx < ry end
                return x < y
            end)
            for i = 1, 5 do
                local slot, who = box.slots[i], groups[g][i]
                slot.who = who
                if who then
                    local s = sg[who] or {}
                    slot.text:SetText((H.ROLE_ICON[s.role or "DPS"] or "") .. " " .. H:NameTagStatus(who, s))
                else
                    slot.text:SetText("|cff555555vacío|r")
                end
            end
            if #groups[g] > 5 then
                for i = 6, #groups[g] do table.insert(noGroup, groups[g][i]) end
            end
        end
        local names = {}
        for _, n in ipairs(noGroup) do names[#names + 1] = H:Display(n, (DB().signups[sel] or {})[n]) end
        self.extra:SetText(#names > 0 and ("|cffff8000Sin lugar en grupo:|r " .. table.concat(names, ", ") .. "  (usa Re-armar grupos)") or "")
    end
    return p
end

-- ---------------------------------------------------------------------
--  Panel: Registro de miembros
-- ---------------------------------------------------------------------
local function BuildRoster(parent)
    local p = CreateFrame("Frame", nil, parent)
    p:SetAllPoints()
    p.header = UI.Label(p, "", "GameFontHighlight")
    p.header:SetPoint("TOPLEFT", 10, -8)

    for _, c in ipairs({ { "Nombre", 4 }, { "Nv", 135 }, { "Principal", 165 }, { "Secundaria", 305 }, { "Actualizado", 435 } }) do
        local h = UI.Label(p, c[1], "GameFontNormalSmall")
        h:SetPoint("TOPLEFT", 6 + c[2], -30)
    end

    p.list = UI.ScrollList(p, 500, 250, 20,
        function(row)
            row.name = UI.Label(row, "", "GameFontHighlightSmall")
            row.name:SetPoint("LEFT", 4, 0)
            row.lvl = UI.Label(row, "", "GameFontHighlightSmall")
            row.lvl:SetPoint("LEFT", 135, 0)
            row.main = UI.Label(row, "", "GameFontHighlightSmall")
            row.main:SetPoint("LEFT", 165, 0)
            row.off = UI.Label(row, "", "GameFontHighlightSmall")
            row.off:SetPoint("LEFT", 305, 0)
            row.t = UI.Label(row, "", "GameFontDisableSmall")
            row.t:SetPoint("LEFT", 435, 0)
        end,
        function(row, it)
            local r = it.r
            row.name:SetText(H:NameTagStatus(it.name, r))
            row.lvl:SetText(r.level or "?")
            row.main:SetText((H.ROLE_ICON[r.role] or "") .. " " .. H:SpecName(r.class, r.spec))
            row.off:SetText(r.off and ((H.ROLE_ICON[r.offrole or "DPS"] or "") .. " " .. H:SpecName(r.class, r.off)) or "|cff555555-|r")
            row.t:SetText(r.t and date("%d/%m", r.t) or "")
        end)
    p.list:SetPoint("TOPLEFT", 6, -46)

    local b = UI.Button(p, "Pedir perfiles a los conectados", 220, 22, function() L:RequestProfiles() end)
    b:SetPoint("TOPLEFT", 10, -310)

    function p:Refresh()
        local list, byRole = {}, { TANK = 0, HEALER = 0, DPS = 0 }
        for name, r in pairs(DB().roster) do
            -- muestra solo a quienes siguen en la hermandad (si la lista ya cargó)
            if not next(H.guild) or H:GuildInfo(name) then
                list[#list + 1] = { name = name, r = r }
                byRole[r.role] = (byRole[r.role] or 0) + 1
            end
        end
        table.sort(list, function(x, y)
            local rx, ry = ROLE_SORT[x.r.role] or 9, ROLE_SORT[y.r.role] or 9
            if rx ~= ry then return rx < ry end
            if x.r.class ~= y.r.class then return (x.r.class or "") < (y.r.class or "") end
            return x.name < y.name
        end)
        self.list:SetData(list)
        local total = 0
        for _ in pairs(H.guild) do total = total + 1 end
        self.header:SetText(("Registrados: %d de %d miembros   %s %d   %s %d   %s %d"):format(
            #list, total, H.ROLE_ICON.TANK, byRole.TANK, H.ROLE_ICON.HEALER, byRole.HEALER, H.ROLE_ICON.DPS, byRole.DPS))
    end
    return p
end

-- ---------------------------------------------------------------------
--  Ventana principal
-- ---------------------------------------------------------------------
local function CreateWindow()
    win = UI.Window("HHBandasLiderFrame", "HH Bandas - Panel del Líder", 790, 470, 260)

    -- Columna izquierda: lista de bandas
    local newB = UI.Button(win, "+ Nueva banda", 200, 24, function()
        sel = nil
        panels.config:Clear()
        SetMode("config")
    end)
    newB:SetPoint("TOPLEFT", 14, -32)

    win.events = UI.ScrollList(win, 200, 330, 56,
        function(row)
            row.t1 = UI.Label(row, "", "GameFontNormalSmall")
            row.t1:SetPoint("TOPLEFT", 4, -4)
            row.t1:SetWidth(190)
            row.t2 = UI.Label(row, "", "GameFontHighlightSmall")
            row.t2:SetPoint("TOPLEFT", 4, -20)
            row.t3 = UI.Label(row, "", "GameFontDisableSmall")
            row.t3:SetPoint("TOPLEFT", 4, -36)
            row:SetScript("OnClick", function(self)
                sel = self.item.id
                if mode == "roster" then mode = "signups" end
                Refresh()
            end)
        end,
        function(row, ev)
            local c = H:CountSignups(ev.id)
            local mark = (ev.id == sel) and "|cff00ff00> |r" or ""
            row.t1:SetText(mark .. (ev.status == "X" and "|cffff4040X|r " or "") .. ev.name .. " (" .. ev.size .. ")")
            row.t2:SetText(H:FormatDate(ev.when) .. "   Voy: " .. c.S .. "  T/H/D " .. c.TANK .. "/" .. c.HEALER .. "/" .. c.DPS)
            local mine = ev.leader and H:Norm(ev.leader) == H:Norm(H.me)
            row.t3:SetText("Creada por: " .. (mine and "|cff33ff33ti|r" or ("|cffffffff" .. (ev.leader and H:Display(ev.leader) or "?") .. "|r")))
        end)
    win.events:SetPoint("TOPLEFT", 12, -62)

    local rosterB = UI.Button(win, "Registro de miembros", 200, 24, function() SetMode("roster") end)
    rosterB:SetPoint("BOTTOMLEFT", 14, 12)

    local syncB = UI.Button(win, "Actualizar", 200, 24, function() H:Sync() end)
    syncB:SetPoint("BOTTOMLEFT", 14, 40)
    syncB:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Actualizar")
        GameTooltip:AddLine("Pide a los conectados las bandas, inscripciones, asignaciones y perfiles.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    syncB:SetScript("OnLeave", GameTooltip_Hide)

    -- Columna derecha: pestañas
    win.tabs = {}
    local tabs = { { "config", "Configurar" }, { "signups", "Inscritos" }, { "groups", "Grupos" } }
    for i, tdef in ipairs(tabs) do
        local b = UI.Toggle(win, tdef[2], 110, 24, function() SetMode(tdef[1]) end)
        b:SetPoint("TOPLEFT", 250 + (i - 1) * 114, -32)
        win.tabs[tdef[1]] = b
    end

    local right = CreateFrame("Frame", nil, win)
    right:SetPoint("TOPLEFT", 244, -60)
    right:SetPoint("BOTTOMRIGHT", -10, 10)
    panels.config = BuildConfig(right)
    panels.signups = BuildSignups(right)
    panels.groups = BuildGroups(right)
    panels.roster = BuildRoster(right)
    panels.config:Clear()

    H:On(function() Refresh() end)

    -- pide al juego la lista de hermandad cada 20 s para saber quién está conectado
    local elapsed = 20
    win:SetScript("OnUpdate", function(_, dt)
        elapsed = elapsed + dt
        if elapsed >= 20 then
            elapsed = 0
            if C_GuildInfo and C_GuildInfo.GuildRoster then C_GuildInfo.GuildRoster() end
        end
    end)
end

function L:Toggle()
    if not win then CreateWindow() end
    if win:IsShown() then win:Hide() return end
    if not (IsInGuild() and H:IsOfficer(H.me)) then
        H:Print("El panel del líder es solo para Lider, Mano derecha y Oficial.")
        return
    end
    win:Show()
    Refresh()
end

SLASH_HHBANDASLIDER1 = "/hhl"
SLASH_HHBANDASLIDER2 = "/hhlider"
SlashCmdList.HHBANDASLIDER = function(msg)
    if (msg or ""):lower():match("^parar") then
        L:StopRaid("Orden automático de grupos detenido.")
        return
    end
    L:Toggle()
end
