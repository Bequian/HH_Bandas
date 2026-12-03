-- =====================================================================
--  HH Bandas - Núcleo (datos compartidos, comunicación por hermandad)
--  Lo usan los miembros y también el addon del líder (HH_BandasLider).
-- =====================================================================
HHBandas = HHBandas or {}
local H = HHBandas

H.PREFIX  = "HHBandas"
H.SEP     = "^"
H.VERSION = "1.0.0"

-- ---------------------------------------------------------------------
--  Roles y especializaciones
-- ---------------------------------------------------------------------
H.ROLE_ORDER = { "TANK", "HEALER", "DPS" }
H.ROLE_NAME  = { TANK = "Tanque", HEALER = "Healer", DPS = "DPS" }
H.ROLE_CODE  = { TANK = "T", HEALER = "H", DPS = "D" }
H.CODE_ROLE  = { T = "TANK", H = "HEALER", D = "DPS" }
H.ROLE_ICON  = {
    TANK   = "|A:roleicon-tiny-tank:14:14|a",
    HEALER = "|A:roleicon-tiny-healer:14:14|a",
    DPS    = "|A:roleicon-tiny-dps:14:14|a",
}

-- r = roles permitidos (el primero es el por defecto), m = cuerpo a cuerpo
H.SPECS = {
    WARRIOR = { { n = "Armas", r = { "DPS" }, m = true }, { n = "Furia", r = { "DPS" }, m = true }, { n = "Protección", r = { "TANK" } } },
    PALADIN = { { n = "Sagrado", r = { "HEALER" } }, { n = "Protección", r = { "TANK" } }, { n = "Reprensión", r = { "DPS" }, m = true } },
    HUNTER  = { { n = "Bestias", r = { "DPS" } }, { n = "Puntería", r = { "DPS" } }, { n = "Supervivencia", r = { "DPS" } } },
    ROGUE   = { { n = "Asesinato", r = { "DPS" }, m = true }, { n = "Combate", r = { "DPS" }, m = true }, { n = "Sutileza", r = { "DPS" }, m = true } },
    PRIEST  = { { n = "Disciplina", r = { "HEALER" } }, { n = "Sagrado", r = { "HEALER" } }, { n = "Sombra", r = { "DPS" } } },
    SHAMAN  = { { n = "Elemental", r = { "DPS" } }, { n = "Mejora", r = { "DPS", "TANK" }, m = true }, { n = "Restauración", r = { "HEALER" } } },
    MAGE    = { { n = "Arcano", r = { "DPS" } }, { n = "Fuego", r = { "DPS" } }, { n = "Escarcha", r = { "DPS" } } },
    WARLOCK = { { n = "Aflicción", r = { "DPS" } }, { n = "Demonología", r = { "DPS" } }, { n = "Destrucción", r = { "DPS" } } },
    DRUID   = { { n = "Equilibrio", r = { "DPS" } }, { n = "Feral", r = { "TANK", "DPS" }, m = true }, { n = "Restauración", r = { "HEALER" } } },
}
local GENERIC = { { n = "Espec. 1", r = { "DPS", "TANK", "HEALER" } }, { n = "Espec. 2", r = { "DPS", "TANK", "HEALER" } }, { n = "Espec. 3", r = { "DPS", "TANK", "HEALER" } } }

function H:GetSpecs(class) return H.SPECS[class or ""] or GENERIC end
function H:SpecName(class, idx)
    local s = H:GetSpecs(class)[tonumber(idx) or 0]
    return s and s.n or "?"
end
function H:IsMelee(class, idx)
    local s = H:GetSpecs(class)[tonumber(idx) or 0]
    return s and s.m or false
end

-- Bandas predefinidas (nombre corto -> nombre, tamaño, tanques, healers)
H.PRESETS = {
    { k = "MC",   n = "Núcleo de Magma",       size = 40 },
    { k = "Ony",  n = "Onyxia",                size = 40 },
    { k = "BWL",  n = "Guarida Alanegra",      size = 40 },
    { k = "ZG",   n = "Zul'Gurub",             size = 20 },
    { k = "AQ20", n = "Ruinas de Ahn'Qiraj",   size = 20 },
    { k = "AQ40", n = "Templo de Ahn'Qiraj",   size = 40 },
    { k = "Naxx", n = "Naxxramas",             size = 40 },
    { k = "UBRS", n = "Cumbre de Roca Negra",  size = 10 },
}
H.DEFAULT_COMP = { [10] = { 2, 3 }, [20] = { 3, 5 }, [40] = { 5, 10 } } -- tanques, healers

H.STATUS_NAME = { S = "|cff33ff33Voy|r", Q = "|cffffd100Tal vez|r", N = "|cffff4040No voy|r" }

-- ---------------------------------------------------------------------
--  Utilidades
-- ---------------------------------------------------------------------
function H:Print(...)
    print("|cffff8000[HH Bandas]|r", ...)
end

local function Realm()
    local r = GetNormalizedRealmName and GetNormalizedRealmName()
    if not r or r == "" then r = (GetRealmName() or ""):gsub("[%s%-]", "") end
    return r
end

function H:FullName(name)
    if not name or name == "" then return name end
    if not name:find("-", 1, true) then
        local r = Realm()
        if r and r ~= "" then name = name .. "-" .. r end
    end
    return name
end

-- Quita solo el reino del final ("Don Bequian-Reino" -> "Don Bequian")
function H:Short(name)
    if not name then return "?" end
    name = name:gsub("%-$", "")          -- quita un guion suelto al final ("Angelo-")
    return name:match("^(.*)%-[^%-]+$") or name
end

-- Clave para comparar nombres sin importar mayúsculas, espacios ni guiones.
-- En Forever hay nombres con nombre y apellido, y el juego no siempre los escribe igual.
function H:Norm(name)
    return ((H:FullName(name or "") or ""):lower():gsub("[%s%-]", ""))
end

-- Nombre para mostrar: el que el propio jugador envió (con espacios), o el corto
function H:Display(name, rec)
    if rec and rec.nm and rec.nm ~= "" then return rec.nm end
    local r = HHBandasDB.roster[name]
    if r and r.nm and r.nm ~= "" then return r.nm end
    return H:Short(name)
end

-- Icono de clase (recorte de la imagen de clases del juego)
function H:ClassIcon(class, size)
    local c = class and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]
    if not c then return "" end
    size = size or 14
    return ("|TInterface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES:%d:%d:0:0:256:256:%d:%d:%d:%d|t"):format(
        size, size, c[1] * 256, c[2] * 256, c[3] * 256, c[4] * 256)
end

-- Icono de clase + nombre con el color de la clase
function H:NameTag(name, rec)
    local class = rec and rec.class
    local icon = H:ClassIcon(class)
    return (icon ~= "" and (icon .. " ") or "") .. H:ClassColor(class, H:Display(name, rec))
end

-- Conectado según la lista de hermandad: true / false / nil (no se sabe)
function H:IsOnline(name)
    local g = H:GuildInfo(name)
    if g then return g.online and true or false end
    return nil
end

-- Igual que NameTag, pero en gris oscuro si está desconectado
function H:NameTagStatus(name, rec)
    if H:IsOnline(name) == false then
        local icon = H:ClassIcon(rec and rec.class)
        return (icon ~= "" and (icon .. " ") or "") .. "|cff5a5a5a" .. H:Display(name, rec) .. "|r"
    end
    return H:NameTag(name, rec)
end

function H:ClassColor(class, text)
    local c = class and C_ClassColor and C_ClassColor.GetClassColor(class)
    if c then return c:WrapTextInColorCode(text) end
    return text
end

function H:Clean(text)
    return ((text or ""):gsub("%" .. H.SEP, ""):gsub("|", ""))
end

function H:Now() return GetServerTime and GetServerTime() or time() end

function H:FormatDate(t)
    if not t or t == 0 then return "sin fecha" end
    -- "t" es un instante absoluto: date() lo muestra en la zona horaria de este PC
    return date("%d/%m %H:%M", t)
end

-- Callbacks para refrescar la interfaz
H.listeners = {}
function H:On(fn) table.insert(H.listeners, fn) end
function H:Fire(what)
    for _, fn in ipairs(H.listeners) do pcall(fn, what) end
end

-- ---------------------------------------------------------------------
--  Hermandad y permisos
-- ---------------------------------------------------------------------
H.guild = {}
H.guildByKey = {}

function H:RefreshGuild()
    if not IsInGuild() then return end
    wipe(H.guild)
    wipe(H.guildByKey)
    for i = 1, GetNumGuildMembers() do
        local name, rankName, rankIndex, level, _, _, _, _, online, _, classFile = GetGuildRosterInfo(i)
        if name then
            local info = { rank = rankIndex, rankName = rankName, level = level, online = online, class = classFile }
            H.guild[H:FullName(name)] = info
            H.guildByKey[H:Norm(name)] = info
        end
    end
end

-- Normaliza: minúsculas, sin espacios extra y sin tildes ("Líder" -> "lider")
local function NormRank(s)
    s = strtrim((s or ""):lower())
    s = s:gsub("í", "i"):gsub("Í", "i"):gsub("á", "a"):gsub("é", "e"):gsub("ó", "o"):gsub("ú", "u")
    return s
end

-- OJO: las claves van en minúscula y sin tilde
H.PERM_RANKS = { ["lider"] = true, ["mano derecha"] = true, ["oficial"] = true }
H.DEFAULT_OFFICER_RANK = 2

local function RankAllowed(rankName, rankIndex)
    if H.PERM_RANKS[NormRank(rankName)] then return true end
    return rankIndex ~= nil and rankIndex <= (HHBandasDB.opts.officerRank or H.DEFAULT_OFFICER_RANK)
end

function H:GuildInfo(name)
    return H.guild[name] or H.guildByKey[H:Norm(name)]
end

function H:IsOfficer(name)
    -- Para uno mismo se pregunta directo al juego (no depende de la lista de hermandad)
    if name == H.me then
        if IsGuildLeader and IsGuildLeader() then return true end
        local _, rankName, rankIndex = GetGuildInfo("player")
        if rankName then return RankAllowed(rankName, rankIndex) end
    end
    local g = H:GuildInfo(name)
    if not g then
        H:RefreshGuild()
        g = H:GuildInfo(name)
    end
    if not g then return false end
    return RankAllowed(g.rankName, g.rank)
end

-- ---------------------------------------------------------------------
--  Envío de mensajes (cola con pausa para no saturar)
-- ---------------------------------------------------------------------
local queue, sending = {}, false

local function Pump()
    local item = table.remove(queue, 1)
    if not item then sending = false return end
    local ok, res = pcall(C_ChatInfo.SendAddonMessage, H.PREFIX, item.msg, "GUILD")
    local success = ok and (res == nil or res == true or res == 0)
    if not success and item.tries < 5 then
        item.tries = item.tries + 1
        table.insert(queue, 1, item)
        C_Timer.After(1.5, Pump)
        return
    end
    C_Timer.After(0.25, Pump)
end

function H:Send(...)
    if not IsInGuild() then return end
    local parts = {}
    for i = 1, select("#", ...) do
        parts[i] = tostring((select(i, ...)) or "")
    end
    local msg = table.concat(parts, H.SEP)
    if #msg > 250 then msg = msg:sub(1, 250) end
    table.insert(queue, { msg = msg, tries = 0 })
    if not sending then
        sending = true
        C_Timer.After(0, Pump)
    end
end

-- ---------------------------------------------------------------------
--  Perfil propio
-- ---------------------------------------------------------------------
function H:MyClass() return select(2, UnitClass("player")) end

function H:HasProfile() return HHBandasChar.spec ~= nil and HHBandasChar.role ~= nil end

function H:SendProfile()
    if not H:HasProfile() then return end
    local p = HHBandasChar
    H:Send("PROF", H:MyClass(), p.spec, H.ROLE_CODE[p.role],
        p.off or 0, p.offrole and H.ROLE_CODE[p.offrole] or "", UnitLevel("player"), H:Clean(UnitName("player")))
    H:StoreProfile(H.me, H:MyClass(), p.spec, p.role, p.off, p.offrole, UnitLevel("player"), UnitName("player"))
end

function H:StoreProfile(name, class, spec, role, off, offrole, level, nm)
    name = H:MatchKey(HHBandasDB.roster, name)
    HHBandasDB.roster[name] = {
        class = class, spec = tonumber(spec), role = role,
        off = tonumber(off) ~= 0 and tonumber(off) or nil, offrole = offrole,
        level = tonumber(level), t = H:Now(), nm = nm ~= "" and nm or nil,
    }
end

-- Inscribirse en una banda (st = "S" voy, "Q" tal vez, "N" no voy)
-- Saca a alguien de una banda (cuando responde "No voy")
function H:RemoveSign(id, name)
    local list = HHBandasDB.signups[id]
    if list then list[H:MatchKey(list, name)] = nil end
    local a = HHBandasDB.assign[id]
    if a then a[H:MatchKey(a, name)] = nil end
end

function H:SignUp(id, st, useOff)
    if not H:HasProfile() then
        H:Print("Primero completa tu perfil (clase, especialización y rol).")
        return
    end
    local ev = HHBandasDB.events[id]
    if st ~= "N" and not H:MeetsLevel(ev, UnitLevel("player")) then
        H:Print(("Esta banda requiere nivel %d o más."):format(ev.minlvl))
        return
    end
    local p = HHBandasChar
    local spec, role = p.spec, p.role
    if useOff and p.off then spec, role = p.off, p.offrole or p.role end
    H:Send("SIGN", id, st, H:MyClass(), spec, H.ROLE_CODE[role], H:Clean(UnitName("player")), UnitLevel("player"))
    HHBandasChar.declined = HHBandasChar.declined or {}
    if st == "N" then
        H:RemoveSign(id, H.me)               -- "No voy" no queda en el listado
        HHBandasChar.declined[id] = true
    else
        H:StoreSign(id, H.me, st, H:MyClass(), spec, role, nil, UnitName("player"))
        HHBandasChar.declined[id] = nil
    end
    H:Fire("SIGN")
end

-- Si ya existe una entrada con el "mismo" nombre (distinto formato), usa esa clave
function H:MatchKey(tbl, name)
    if tbl[name] then return name end
    local k = H:Norm(name)
    for key in pairs(tbl) do
        if H:Norm(key) == k then return key end
    end
    return name
end

-- Nivel conocido de un jugador (inscripción > lista de hermandad > registro)
function H:LevelOf(name, rec)
    if rec and rec.lvl then return rec.lvl end
    local g = H:GuildInfo(name)
    if g and g.level then return g.level end
    local r = HHBandasDB.roster[name]
    return r and r.level or nil
end

-- ¿Cumple el nivel mínimo de la banda? (si no se sabe el nivel, se acepta)
function H:MeetsLevel(ev, lvl)
    local min = ev and ev.minlvl or 0
    return min <= 0 or lvl == nil or lvl >= min
end

function H:StoreSign(id, name, st, class, spec, role, manual, nm)
    HHBandasDB.signups[id] = HHBandasDB.signups[id] or {}
    local list = HHBandasDB.signups[id]
    name = H:MatchKey(list, name)
    local prev = list[name]
    list[name] = {
        st = st, class = class, spec = tonumber(spec), role = role,
        t = (prev and prev.st == st and prev.t) or H:Now(), manual = manual,
        nm = (nm and nm ~= "" and nm) or (prev and prev.nm) or nil,
        lvl = prev and prev.lvl or nil,
    }
    return list[name]
end

-- Une entradas duplicadas de la misma persona (deja una sola, la más reciente)
local function T(r) return type(r) == "table" and (r.t or 0) or 0 end

local function DedupeTable(tbl)
    local seen = {}
    for key, rec in pairs(tbl) do
        local k = H:Norm(key)
        local other = seen[k]
        if not other then
            seen[k] = key
        else
            -- se queda la clave con mi nombre del servidor o, si no, la más reciente
            local keep, drop
            if key == H.me then keep, drop = key, other
            elseif other == H.me then keep, drop = other, key
            elseif T(rec) > T(tbl[other]) then keep, drop = key, other
            else keep, drop = other, key end
            local kept, dropped = tbl[keep], tbl[drop]
            if T(dropped) > T(kept) then kept, dropped = dropped, kept end
            if type(kept) == "table" and type(dropped) == "table" and not kept.nm then kept.nm = dropped.nm end
            tbl[keep] = kept
            tbl[drop] = nil
            seen[k] = keep
        end
    end
end

function H:Dedupe()
    DedupeTable(HHBandasDB.roster)
    for _, t in pairs(HHBandasDB.signups) do DedupeTable(t) end
    for _, t in pairs(HHBandasDB.assign) do DedupeTable(t) end
end

-- El servidor nos devuelve nuestro propio mensaje: así sabemos cómo escribe nuestro nombre
function H:SetMe(wire)
    if not wire or wire == H.me then return end
    H.me = wire
    HHBandasChar.me = wire
    H:Dedupe()
    H:Fire("ROSTER")
end

function H:DeleteEvent(id)
    HHBandasDB.events[id] = nil
    HHBandasDB.signups[id] = nil
    HHBandasDB.assign[id] = nil
end

-- ---------------------------------------------------------------------
--  Recepción de mensajes
-- ---------------------------------------------------------------------
H.handlers = {}
local hd = H.handlers

hd.PROF = function(sender, class, spec, role, off, offrole, level, nm)
    H:StoreProfile(sender, class, spec, H.CODE_ROLE[role] or "DPS", off, H.CODE_ROLE[offrole or ""], level, nm)
    H:Fire("ROSTER")
end

hd.REQPROF = function(sender)
    if not H:IsOfficer(sender) then return end
    C_Timer.After(math.random() * 8, function() H:SendProfile() end)
end

-- EVT ^ id ^ versión ^ nombre ^ tamaño ^ fecha ^ tanques ^ healers ^ estado ^ nota
hd.EVT = function(sender, id, v, name, size, when, tanks, heals, status, note, minlvl)
    if not H:IsOfficer(sender) or not id then return end
    v = tonumber(v) or 1
    local ev = HHBandasDB.events[id]
    if ev and (ev.v or 0) >= v then return end
    local isNew = not ev
    HHBandasDB.events[id] = {
        id = id, v = v, name = name, size = tonumber(size) or 40, when = tonumber(when) or 0,
        tanks = tonumber(tanks) or 0, heals = tonumber(heals) or 0,
        status = status or "A", note = note or "", leader = sender,
        minlvl = tonumber(minlvl) or 0,
    }
    if isNew and sender ~= H.me and status ~= "X" then
        H:Print(("Nueva banda: |cffffd100%s|r (%d) el %s por %s. Escribe |cff00ccff/hhb|r para inscribirte.")
            :format(name or "?", tonumber(size) or 40, H:FormatDate(tonumber(when)), H:Short(sender)))
    end
    H:Fire("EVENTS")
end

hd.EVTDEL = function(sender, id)
    if not H:IsOfficer(sender) or not id then return end
    H:DeleteEvent(id)
    H:Fire("EVENTS")
end

-- Respuestas a "Actualizar" (con pausa mínima para no responder en ráfaga)
local lastReply = { EVT = 0, SIGN = 0, ASG = 0 }
local function CanReply(kind)
    if GetTime() - lastReply[kind] < 20 then return false end
    lastReply[kind] = GetTime()
    return true
end

-- Un oficial conectado reenvía la lista de bandas
hd.REQEVT = function(sender)
    if H.RespondEvents and H:IsOfficer(H.me) and CanReply("EVT") then
        C_Timer.After(1 + math.random() * 4, function() H.RespondEvents() end)
    end
end

-- El creador de cada banda (u otro oficial si el creador está desconectado) reenvía las asignaciones
hd.REQASG = function(sender)
    if not H:IsOfficer(H.me) or not CanReply("ASG") then return end
    C_Timer.After(2 + math.random() * 4, function()
        for id, ev in pairs(HHBandasDB.events) do
            local mine = ev.leader and H:Norm(ev.leader) == H:Norm(H.me)
            local ownerAway = not ev.leader or H:IsOnline(ev.leader) ~= true
            if mine or ownerAway then
                for name, a in pairs(HHBandasDB.assign[id] or {}) do
                    H:Send("ASG", id, name, a.st, a.g or 0)
                end
            end
        end
    end)
end

-- Botón "Actualizar": pide bandas, inscripciones y asignaciones a todos los conectados
local lastSync = 0
function H:Sync()
    if not IsInGuild() then H:Print("No estás en una hermandad.") return end
    if GetTime() - lastSync < 15 then
        H:Print("Espera unos segundos antes de volver a actualizar.")
        return
    end
    lastSync = GetTime()
    if C_GuildInfo and C_GuildInfo.GuildRoster then C_GuildInfo.GuildRoster() end
    H:SendProfile()
    H:Send("REQEVT")
    H:Send("REQSIGN")
    H:Send("REQASG")
    if H:IsOfficer(H.me) then H:Send("REQPROF") end   -- oficiales: también los perfiles
    H:Print("Actualizando datos de la hermandad (unos segundos)...")
end

hd.SIGN = function(sender, id, st, class, spec, role, nm, lvl)
    if not id or not H.STATUS_NAME[st or ""] then return end
    lvl = tonumber(lvl)
    if st == "N" then
        H:RemoveSign(id, sender)             -- "No voy": se saca del listado
        H:Fire("SIGN")
        return
    end
    -- se ignoran los "Voy" de quien no cumple el nivel mínimo
    if st ~= "N" and not H:MeetsLevel(HHBandasDB.events[id], lvl or H:LevelOf(sender)) then return end
    local rec = H:StoreSign(id, sender, st, class, spec, H.CODE_ROLE[role] or "DPS", nil, nm)
    if rec and lvl then rec.lvl = lvl end
    H:Fire("SIGN")
end

-- Un oficial pide que todos reenvíen sus inscripciones
-- Cualquiera puede pedirlo (botón Actualizar); cada uno reenvía solo su propia respuesta
hd.REQSIGN = function(sender)
    if not CanReply("SIGN") then return end
    C_Timer.After(math.random() * 8, function()
        for id in pairs(HHBandasDB.events) do
            local list = HHBandasDB.signups[id]
            local s = list and list[H:MatchKey(list, H.me)]
            if s and not s.manual then
                H:Send("SIGN", id, s.st, s.class, s.spec, H.ROLE_CODE[s.role], H:Clean(UnitName("player")), UnitLevel("player"))
            end
        end
    end)
end

hd.PING = function(sender, token)
    if token and token == H.token then H:SetMe(sender) end
end

-- Inscripción manual hecha por un oficial (para quien no tiene el addon)
hd.MSIGN = function(sender, id, name, st, class, spec, role)
    if not H:IsOfficer(sender) or not id or not name then return end
    H:StoreSign(id, name, st, class, spec, H.CODE_ROLE[role] or "DPS", true)
    H:Fire("SIGN")
end

-- ASG ^ id ^ nombre ^ C/B/- ^ grupo
hd.ASG = function(sender, id, name, st, g)
    if not H:IsOfficer(sender) or not id or not name then return end
    HHBandasDB.assign[id] = HHBandasDB.assign[id] or {}
    name = H:MatchKey(HHBandasDB.assign[id], name)
    local prev = HHBandasDB.assign[id][name]
    if st == "-" then
        HHBandasDB.assign[id][name] = nil
    else
        HHBandasDB.assign[id][name] = { st = st, g = tonumber(g) }
    end
    if H:Norm(name) == H:Norm(H.me) and sender ~= H.me then
        local ev = HHBandasDB.events[id]
        local changed = not prev or prev.st ~= st or prev.g ~= tonumber(g)
        if changed and ev then
            if st == "C" then
                H:Print(("Estás |cff33ff33CONFIRMADO|r para %s (%s), grupo %s."):format(ev.name, H:FormatDate(ev.when), g or "?"))
            elseif st == "B" then
                H:Print(("Quedaste en |cffffd100BANCA|r para %s (%s)."):format(ev.name, H:FormatDate(ev.when)))
            end
        end
    end
    H:Fire("ASSIGN")
end

local function OnAddonMessage(prefix, msg, channel, sender)
    if issecretvalue and (issecretvalue(msg) or issecretvalue(prefix)) then return end
    if prefix ~= H.PREFIX or channel ~= "GUILD" then return end
    sender = H:FullName(sender)
    local parts = { strsplit(H.SEP, msg) }
    local fn = hd[parts[1]]
    if fn then
        local ok, err = pcall(fn, sender, unpack(parts, 2))
        if not ok and HHBandasDB.opts.debug then H:Print("Error:", err) end
    end
end

-- ---------------------------------------------------------------------
--  Inicio
-- ---------------------------------------------------------------------
local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("GUILD_ROSTER_UPDATE")
f:RegisterEvent("PLAYER_GUILD_UPDATE")
f:RegisterEvent("CHAT_MSG_ADDON")

f:SetScript("OnEvent", function(_, event, ...)
    if event == "ADDON_LOADED" and ... == "HH_Bandas" then
        HHBandasDB = HHBandasDB or {}
        HHBandasDB.events  = HHBandasDB.events or {}
        HHBandasDB.signups = HHBandasDB.signups or {}
        HHBandasDB.assign  = HHBandasDB.assign or {}
        HHBandasDB.roster  = HHBandasDB.roster or {}
        HHBandasDB.opts    = HHBandasDB.opts or {}
        -- Migración: la versión anterior guardaba 1; ahora el valor por defecto es 2 (Oficial)
        if not HHBandasDB.opts.rankManual then
            HHBandasDB.opts.officerRank = H.DEFAULT_OFFICER_RANK
        end
        HHBandasChar = HHBandasChar or {}
        C_ChatInfo.RegisterAddonMessagePrefix(H.PREFIX)

        -- Quita los "No voy" guardados por versiones anteriores
        for _, list in pairs(HHBandasDB.signups) do
            for name, s in pairs(list) do
                if s.st == "N" then list[name] = nil end
            end
        end

        -- Limpia bandas que ya pasaron hace más de 12 horas
        local limit = H:Now() - 12 * 3600
        for id, ev in pairs(HHBandasDB.events) do
            if ev.when and ev.when > 0 and ev.when < limit then H:DeleteEvent(id) end
        end
    elseif event == "PLAYER_LOGIN" then
        -- nombre tal como lo escribe el servidor (aprendido en una sesión anterior)
        H.me = HHBandasChar.me or H:FullName(UnitName("player"))
        H:Dedupe()
        if C_GuildInfo and C_GuildInfo.GuildRoster then C_GuildInfo.GuildRoster() end
        C_Timer.After(8, function()
            if not IsInGuild() then return end
            H:RefreshGuild()
            H.token = tostring(math.random(100000, 999999))
            H:Send("PING", H.token)
            H:SendProfile()
            H:Send("REQEVT")
        end)
    elseif event == "GUILD_ROSTER_UPDATE" or event == "PLAYER_GUILD_UPDATE" then
        H:RefreshGuild()
        -- si te ascienden o te bajan de rango, se muestra u oculta el panel del líder
        if H.UpdateLeaderAccess then H:UpdateLeaderAccess() end
        H:Fire("GUILD")   -- refresca listas (conectado / desconectado)
    elseif event == "CHAT_MSG_ADDON" then
        OnAddonMessage(...)
    end
end)
