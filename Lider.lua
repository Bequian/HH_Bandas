-- =====================================================================
--  HH Bandas - Líder: lógica (crear bandas, armar grupos, invitar)
-- =====================================================================
local H = HHBandas
local L = {}
H.Lider = L

local function DB() return HHBandasDB end

-- ---------------------------------------------------------------------
--  Bandas
-- ---------------------------------------------------------------------
function L:NewId()
    return ("%x%02x"):format(H:Now(), math.random(0, 255))
end

-- "05/12" + "21:00" -> fecha (si ya pasó, asume el próximo año)
function L:ParseDate(d, t)
    local day, month = (d or ""):match("^(%d%d?)/(%d%d?)$")
    local hour, min = (t or ""):match("^(%d%d?):(%d%d)$")
    if not day or not hour then return nil end
    local now = date("*t")
    local ts = time({ year = now.year, month = tonumber(month), day = tonumber(day), hour = tonumber(hour), min = tonumber(min), sec = 0 })
    if ts and ts < time() - 86400 then
        ts = time({ year = now.year + 1, month = tonumber(month), day = tonumber(day), hour = tonumber(hour), min = tonumber(min), sec = 0 })
    end
    return ts
end

function L:CanLead()
    if not IsInGuild() then
        H:Print("No estás en una hermandad.")
        return false
    end
    if not H:IsOfficer(H.me) then
        H:Print("|cffff4040Tu rango no es de oficial:|r los miembros ignorarán las bandas que publiques.")
        return false
    end
    return true
end

function L:BroadcastEvent(ev)
    H:Send("EVT", ev.id, ev.v, H:Clean(ev.name), ev.size, ev.when, ev.tanks, ev.heals, ev.status, H:Clean(ev.note), ev.minlvl or 0)
end

function L:SaveEvent(data)
    if not L:CanLead() then return end
    local ev = data.id and DB().events[data.id]
    local isNew = not ev
    if ev and ev.leader and H:Norm(ev.leader) ~= H:Norm(H.me) then
        H:Print("|cffffd100Ojo:|r estás editando la banda creada por " .. H:Display(ev.leader) .. ".")
    end
    if not ev then
        ev = { id = L:NewId(), v = 0, leader = H.me, status = "A" }
        DB().events[ev.id] = ev
    end
    ev.v = (ev.v or 0) + 1
    ev.name, ev.size, ev.when = data.name, data.size, data.when
    ev.tanks, ev.heals, ev.note = data.tanks, data.heals, data.note or ""
    ev.status = data.status or ev.status or "A"
    ev.minlvl = data.minlvl or ev.minlvl or 0
    L:BroadcastEvent(ev)
    H:Fire("EVENTS")
    H:Print("Banda publicada: " .. ev.name .. " - " .. H:FormatDate(ev.when))
    -- quien crea la banda queda inscrito automáticamente como "Voy"
    if isNew then
        if H:HasProfile() then
            H:SignUp(ev.id, "S")
        else
            H:Print("Completa tu perfil en /hhb para quedar inscrito en tu propia banda.")
        end
    end
    return ev
end

function L:CancelEvent(id)
    local ev = DB().events[id]
    if not ev or not L:CanLead() then return end
    ev.status = (ev.status == "X") and "A" or "X"
    ev.v = (ev.v or 0) + 1
    L:BroadcastEvent(ev)
    H:Fire("EVENTS")
end

function L:DeleteEvent(id)
    if not L:CanLead() then return end
    H:Send("EVTDEL", id)
    H:DeleteEvent(id)
    H:Fire("EVENTS")
end

-- Responder a miembros que se conectan y piden la lista de bandas
H.RespondEvents = function()
    for _, ev in pairs(DB().events) do L:BroadcastEvent(ev) end
end

function L:RequestSignups() H:Send("REQSIGN") end
function L:RequestProfiles() H:Send("REQPROF") end

-- Inscripción manual para quien no tiene el addon
function L:ManualSign(id, name, class, role)
    if not L:CanLead() or not name or name == "" then return end
    name = H:FullName(name)
    -- busca el nombre exacto en la hermandad (sin importar mayúsculas)
    for gname in pairs(H.guild) do
        if gname:lower() == name:lower() then name = gname break end
    end
    local g = H:GuildInfo(name)
    local ev = DB().events[id]
    if g and not H:MeetsLevel(ev, g.level) then
        H:Print(("%s es nivel %d y la banda requiere nivel %d."):format(H:Short(name), g.level, ev.minlvl))
        return
    end
    class = class or (g and g.class) or "WARRIOR"
    local spec = 1
    for i, s in ipairs(H:GetSpecs(class)) do
        if s.r[1] == role then spec = i break end
    end
    H:StoreSign(id, name, "S", class, spec, role, true)
    H:Send("MSIGN", id, name, "S", class, spec, H.ROLE_CODE[role])
    H:Fire("SIGN")
end

-- ---------------------------------------------------------------------
--  Asignaciones (Confirmado / Banca / grupo)
-- ---------------------------------------------------------------------
function L:Assign(id) DB().assign[id] = DB().assign[id] or {} return DB().assign[id] end

-- Clic en un inscrito: sin asignar -> Confirmado -> Banca -> sin asignar
function L:CycleAssign(id, name)
    local a = L:Assign(id)
    local cur = a[name]
    if not cur then a[name] = { st = "C" }
    elseif cur.st == "C" then a[name] = { st = "B" }
    else a[name] = nil end
    L:QueueAssignSend(id)
    H:Fire("ASSIGN")
end

local function SortedBy(sg, list)
    table.sort(list, function(x, y) return (sg[x].t or 0) < (sg[y].t or 0) end)
    return list
end

-- Elige confirmados respetando cupos por rol (primero en inscribirse, primero en entrar)
function L:AutoBuild(id)
    local ev = DB().events[id]
    if not ev then return end
    local sg = DB().signups[id] or {}
    local a = L:Assign(id)

    -- quita marcas de quienes ya no van o ya no están inscritos
    for name in pairs(a) do
        local s = sg[name]
        if not s or s.st == "N" then a[name] = nil end
    end

    -- 1) Respeta lo que marcaste a mano: los Confirmados ocupan cupo, la Banca se queda en banca
    local need = { TANK = ev.tanks, HEALER = ev.heals, DPS = ev.size - ev.tanks - ev.heals }
    local total = 0
    for name, as in pairs(a) do
        if as.st == "C" then
            local r = (sg[name] and sg[name].role) or "DPS"
            need[r] = (need[r] or 0) - 1
            total = total + 1
        end
    end

    -- 2) Solo se consideran los que aún no tienen marca
    local yes, maybe = {}, {}
    for name, s in pairs(sg) do
        if not a[name] and H:MeetsLevel(ev, H:LevelOf(name, s)) then
            if s.st == "S" then yes[#yes + 1] = name elseif s.st == "Q" then maybe[#maybe + 1] = name end
        end
    end
    SortedBy(sg, yes)
    SortedBy(sg, maybe)

    local added = 0
    local function take(list, respectRole)
        for _, name in ipairs(list) do
            if total >= ev.size then return end
            local r = sg[name].role
            if not a[name] and (not respectRole or (need[r] or 0) > 0) then
                need[r] = (need[r] or 0) - 1
                a[name] = { st = "C" }
                total = total + 1
                added = added + 1
            end
        end
    end
    take(yes, true)     -- los "Voy" según cupo de su rol
    take(maybe, true)   -- los "Tal vez" según cupo
    take(yes, false)    -- si sobran cupos, rellena con cualquier "Voy"

    -- los "Voy" que no alcanzaron cupo quedan en banca
    local bench = 0
    for _, name in ipairs(yes) do
        if not a[name] then a[name] = { st = "B" } bench = bench + 1 end
    end

    L:BuildGroups(id)
    H:Print(("Auto-armado: %d/%d confirmados (%d nuevos, %d a banca). Se respetaron tus marcas manuales.")
        :format(total, ev.size, added, bench))
end

-- Reparte confirmados en grupos de 5:
-- healers uno por grupo, tanques desde el grupo 1, luego cuerpo a cuerpo y al final distancia.
function L:BuildGroups(id)
    local ev = DB().events[id]
    if not ev then return end
    local sg = DB().signups[id] or {}
    local a = L:Assign(id)
    local ng = math.floor(ev.size / 5)
    local count = {}
    for g = 1, 8 do count[g] = 0 end

    local tanks, heals, melee, ranged = {}, {}, {}, {}
    for name, as in pairs(a) do
        if as.st == "C" then
            as.g = nil
            local s = sg[name] or { role = "DPS" }
            if s.role == "TANK" then tanks[#tanks + 1] = name
            elseif s.role == "HEALER" then heals[#heals + 1] = name
            elseif H:IsMelee(s.class, s.spec) then melee[#melee + 1] = name
            else ranged[#ranged + 1] = name end
        end
    end

    local function firstFree()
        for g = 1, ng do if count[g] < 5 then return g end end
        for g = ng + 1, 8 do if count[g] < 5 then return g end end
    end
    local function put(name, g)
        a[name].g = g
        count[g] = count[g] + 1
    end

    -- healers repartidos
    local gi = 1
    for _, name in ipairs(heals) do
        local tries = 0
        while count[gi] >= 5 and tries < 8 do gi = gi % ng + 1; tries = tries + 1 end
        put(name, gi)
        gi = gi % ng + 1
    end
    for _, list in ipairs({ tanks, melee, ranged }) do
        for _, name in ipairs(list) do
            local g = firstFree()
            if g then put(name, g) end
        end
    end
    L:QueueAssignSend(id)
    H:Fire("ASSIGN")
end

-- Mover a alguien de grupo manualmente (cicla 1..N)
function L:CycleGroup(id, name)
    local ev = DB().events[id]
    local a = L:Assign(id)[name]
    if not ev or not a or a.st ~= "C" then return end
    local ng = math.floor(ev.size / 5)
    a.g = ((a.g or 0) % ng) + 1
    L:QueueAssignSend(id)
    H:Fire("ASSIGN")
end

-- Envío automático: 3 s después del último cambio manda solo lo que cambió
L.sent = {}
local sendTimers = {}
function L:QueueAssignSend(id)
    if sendTimers[id] then return end
    sendTimers[id] = true
    C_Timer.After(3, function()
        sendTimers[id] = nil
        L:SendChanges(id)
    end)
end

function L:SendChanges(id)
    if not DB().events[id] or not H:IsOfficer(H.me) then return end
    local a = L:Assign(id)
    L.sent[id] = L.sent[id] or {}
    local sent = L.sent[id]
    for name, as in pairs(a) do
        local key = as.st .. ":" .. (as.g or 0)
        if sent[name] ~= key then
            H:Send("ASG", id, name, as.st, as.g or 0)
            sent[name] = key
        end
    end
    for name in pairs(sent) do
        if not a[name] then
            H:Send("ASG", id, name, "-", 0)
            sent[name] = nil
        end
    end
end

function L:SendAssignments(id)
    if not L:CanLead() then return end
    local sg = DB().signups[id] or {}
    local a = L:Assign(id)
    local n = 0
    for name in pairs(sg) do
        local as = a[name]
        H:Send("ASG", id, name, as and as.st or "-", as and as.g or 0)
        n = n + 1
    end
    H:Print(("Enviando %d asignaciones (toma unos segundos)."):format(n))
end

-- ---------------------------------------------------------------------
--  Anuncio en el chat de hermandad
-- ---------------------------------------------------------------------
function L:Announce(id)
    local ev = DB().events[id]
    if not ev then return end
    local c = H:CountSignups(id)
    local msg = ("[HH Bandas] %s (%d) - %s (hora del organizador). Tanques %d/%d, Healers %d/%d, DPS %d/%d. Inscríbete con /hhb (ahí ves la hora en tu país)"):format(
        ev.name, ev.size, H:FormatDate(ev.when), c.TANK, ev.tanks, c.HEALER, ev.heals,
        c.DPS, ev.size - ev.tanks - ev.heals)
    local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
    send(msg, "GUILD")
end

-- ---------------------------------------------------------------------
--  Invitaciones y orden de grupos dentro de la banda
-- ---------------------------------------------------------------------
local inviteQueue = {}

local function GroupNames()
    local set = {}
    if IsInRaid() then
        for i = 1, GetNumGroupMembers() do
            local name = GetRaidRosterInfo(i)
            if name then set[H:Norm(name)] = true end
        end
    else
        for i = 1, 4 do
            local n, r = UnitName("party" .. i)
            if n then set[H:Norm(r and r ~= "" and (n .. "-" .. r) or n)] = true end
        end
    end
    return set
end

local function Invite(name)
    if C_PartyInfo and C_PartyInfo.InviteUnit then C_PartyInfo.InviteUnit(name) else InviteUnit(name) end
end

function L:ProcessInvites()
    if #inviteQueue == 0 or InCombatLockdown() then return end
    local inGroup = GroupNames()
    if not IsInRaid() then
        if IsInGroup() and UnitIsGroupLeader("player") then
            C_PartyInfo.ConvertToRaid()      -- el resto se invita al llegar GROUP_ROSTER_UPDATE
            return
        end
        if not IsInGroup() then
            -- invitamos de a poco hasta que alguien acepte y se pueda convertir a banda
            for i = 1, math.min(4, #inviteQueue) do Invite(inviteQueue[i]) end
            return
        end
        return
    end
    local delay = 0
    for _, name in ipairs(inviteQueue) do
        if not inGroup[H:Norm(name)] then
            C_Timer.After(delay, function() Invite(name) end)
            delay = delay + 0.2
        end
    end
    wipe(inviteQueue)
end

function L:InviteConfirmed(id, quiet)
    if InCombatLockdown() then H:Print("No se puede en combate.") return end
    wipe(inviteQueue)
    local inGroup = GroupNames()
    local offline = {}
    for name, as in pairs(L:Assign(id)) do
        if as.st == "C" and H:Norm(name) ~= H:Norm(H.me) and not inGroup[H:Norm(name)] then
            local rec = (DB().signups[id] or {})[name]
            if H:IsOnline(name) == false then
                offline[#offline + 1] = H:Display(name, rec)
            else
                -- invita con el nombre que el jugador envió (respeta nombre y apellido)
                local who = rec and rec.nm and (rec.nm .. "-" .. (name:match("%-([^%-]+)$") or "")) or name
                inviteQueue[#inviteQueue + 1] = (who:gsub("%-$", ""))
            end
        end
    end
    H:Print(("Invitando a %d confirmados..."):format(#inviteQueue))
    if #offline > 0 then
        H:Print("|cff808080Desconectados (sin invitar):|r " .. table.concat(offline, ", "))
    end
    L:ProcessInvites()
    return #inviteQueue, offline
end

-- Ordena la banda moviendo de a una persona por paso
local applying = false
function L:ApplyGroups(id, pass, quiet)
    pass = pass or 1
    if pass == 1 and applying then return end   -- ya hay un orden en curso
    if not IsInRaid() then if not quiet then H:Print("Debes estar en una banda.") end return end
    if not (UnitIsGroupLeader("player") or UnitIsGroupAssistant("player")) then
        if not quiet then H:Print("Necesitas ser líder o asistente de la banda.") end
        return
    end
    if InCombatLockdown() then if not quiet then H:Print("No se puede en combate.") end return end
    applying = true

    local target = {}
    for name, as in pairs(L:Assign(id)) do
        if as.st == "C" and as.g then target[H:Norm(name)] = as.g end
    end

    local current, count = {}, {}
    for g = 1, 8 do count[g] = 0 end
    for i = 1, GetNumGroupMembers() do
        local name, _, sub = GetRaidRosterInfo(i)
        if name then
            current[H:Norm(name)] = { i = i, g = sub }
            count[sub] = count[sub] + 1
        end
    end

    local moved = false
    for name, cur in pairs(current) do
        local tg = target[name]
        if tg and tg ~= cur.g then
            if count[tg] < 5 then
                SetRaidSubgroup(cur.i, tg)
                moved = true
            else
                for other, oc in pairs(current) do
                    if oc.g == tg and target[other] ~= tg then
                        SwapRaidSubgroup(cur.i, oc.i)
                        moved = true
                        break
                    end
                end
            end
            if moved then break end
        end
    end

    if moved and pass < 100 then
        C_Timer.After(0.35, function() L:ApplyGroups(id, pass + 1, quiet) end)
    else
        applying = false
        if not quiet then H:Print("Grupos de la banda ordenados.") end
    end
end

-- ---------------------------------------------------------------------
--  Iniciar banda: anuncia, invita y ordena a medida que van entrando
-- ---------------------------------------------------------------------
local session -- { id, ends }

local function ConfirmedState(id)
    local inGroup = GroupNames()
    local pending = 0
    for name, as in pairs(L:Assign(id)) do
        if as.st == "C" and H:Norm(name) ~= H:Norm(H.me)
            and H:IsOnline(name) ~= false and not inGroup[H:Norm(name)] then
            pending = pending + 1
        end
    end
    return pending
end

function L:StopRaid(msg)
    if session and msg then H:Print(msg) end
    session = nil
end

function L:StartRaid(id)
    local ev = DB().events[id]
    if not ev or not L:CanLead() then return end
    if InCombatLockdown() then H:Print("No se puede en combate.") return end
    if not H:HasGroups(id) then
        H:Print("Primero arma los grupos (Auto-armar o Re-armar grupos).")
        return
    end
    local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
    send(("[HH Bandas] Iniciando %s. Confirmados: revisen su invitación."):format(ev.name), "GUILD")

    session = { id = id, ends = GetTime() + 600 } -- ordena automáticamente durante 10 minutos
    local n = L:InviteConfirmed(id)
    if n == 0 then L:ApplyGroups(id, 1, true) end
    H:Print("Ordenaré los grupos a medida que acepten (10 min). |cff00ccff/hhl parar|r para detener.")
end

local applyPending = false
local function OnRosterChanged()
    if not session then return end
    if GetTime() > session.ends then
        L:StopRaid("Tiempo de inicio terminado: ya no ordeno grupos automáticamente.")
        return
    end
    if applyPending then return end
    applyPending = true
    C_Timer.After(1.5, function()     -- espera a que se calmen las entradas
        applyPending = false
        if not session or not IsInRaid() then return end
        L:ApplyGroups(session.id, 1, true)
        if ConfirmedState(session.id) == 0 then
            L:StopRaid("|cff33ff33Todos los confirmados conectados están en la banda.|r Usa Ordenar banda si alguien se mueve.")
        end
    end)
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("GROUP_ROSTER_UPDATE")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function(_, event)
    if event == "GROUP_ROSTER_UPDATE" then
        if #inviteQueue > 0 then C_Timer.After(0.5, function() L:ProcessInvites() end) end
        OnRosterChanged()
    elseif event == "PLAYER_LOGIN" then
        -- Al conectarse un oficial, pide inscripciones que pudo perderse
        C_Timer.After(15, function()
            if IsInGuild() and H:IsOfficer(H.me) then
                H.RespondEvents()
                L:RequestSignups()
            end
        end)
    end
end)
