--[[
    UltimateLeader - herramientas de líder de banda para WoW 5.4.8 (Mists of Pandaria)
    Autor: warrinton  ·  Discord: @warrinton

    Créditos (ver CREDITS.txt):
      - Compatible con las barras de pull y descanso de Deadly Boss Mods (DBM) y BigWigs:
        solo envía sus mensajes de addon; no incluye código de esos addons ni depende de ellos.
      - Estilo de interfaz compartido con RuEn Translator y UltimatePointer (mismo autor).
      - World of Warcraft es una marca de Blizzard Entertainment. Addon no oficial.

    Core.lua: base de datos, utilidades de grupo, cuenta atrás de pull,
    marcas de banda, acciones de líder, eventos y comandos.
]]
local ADDON_NAME, ns = ...
local L = ns.L

ns.VERSION = "1.0.3.3"
ns.MEDIA = "Interface\\AddOns\\" .. ADDON_NAME .. "\\media\\"
ns.commands = {}

------------------------------------------------------------------------
-- Valores por defecto
------------------------------------------------------------------------
ns.defaults = {
    lang = "auto",                   -- auto (idioma del juego) | es | en
    groups = { text = "", trans = "", pname = "", case = "sentence", useRuEn = true, sel = { false, false, false, false, false, false, false, false } },
    count = {
        seconds   = 25,
        step      = 5,
        everyFrom = 15,
        startMsg  = "START COMBAT IN:",
        tickMsg   = "pull in: ",
        nowMsg    = "NOW",
        cancelMsg = "PULL CANCELLED",
        channel   = "auto",          -- auto | rw | raid | local
        dbmPull   = true,            -- enviar también la barra de pull de DBM / BigWigs
    },
    brk = {
        seconds   = 300,             -- descanso personalizado (segundos)
        warn      = true,            -- además de la barra de DBM, alerta de banda
        msg       = "BREAK:",
        cancelMsg = "BREAK CANCELLED",
    },
    bar = {
        shown      = true,
        locked     = false,
        showLock   = true,
        onlyGroup  = false,
        tips       = true,
        point = "CENTER", relPoint = "CENTER", x = 0, y = -160,
        orient     = "H",            -- H | V
        lines      = 1,
        size       = 24,
        spacing    = 4,
        padding    = 6,
        scale      = 1,
        alpha      = 0.9,
        border     = true,
        btnStyle   = "text",         -- text | icon | both
        btnWidth   = 64,
        font       = "",             -- nombre de la fuente ("" = la del juego)
        fontPath   = "",
        fontSize   = 11,
        showMarks  = true,
        showColors = true,
        showActions= true,
        showLeader = true,
        leaderHide = false,
    },
    minimap = { hide = false, lock = false, angle = 205 },
}

local function CopyDefaults(src, dst)
    if type(dst) ~= "table" then dst = {} end
    for k, v in pairs(src) do
        if type(v) == "table" then
            dst[k] = CopyDefaults(v, dst[k])
        elseif dst[k] == nil or type(dst[k]) ~= type(v) then
            dst[k] = v
        end
    end
    return dst
end
ns.CopyDefaults = CopyDefaults

-- Mensajes preconfigurados (pestaña Grupos). Se copian a la base de datos la primera vez;
-- después el usuario puede añadir o borrar. "es" = texto, "en" = traducción.
-- Mensajes guardados: la lista empieza vacía; el usuario añade los suyos.
-- Los que ya tuviera guardados se conservan.
ns.PRESETS = {}
local function DefaultPresets()
    local t = {}
    for i, m in ipairs(ns.PRESETS) do t[i] = { name = m.name, es = m.es, en = m.en } end
    return t
end
ns.DefaultPresets = DefaultPresets

-- Nombre por defecto: las primeras palabras del texto (sin cortar letras con tilde)
local function ShortName(text)
    text = text or ""
    local out, n = "", 0
    for ch in text:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
        n = n + 1
        if n > 18 then return out .. "..." end
        out = out .. ch
    end
    return out
end
ns.ShortName = ShortName

------------------------------------------------------------------------
-- Utilidades
------------------------------------------------------------------------
function ns:Print(msg, ...)
    if select("#", ...) > 0 then msg = msg:format(...) end
    DEFAULT_CHAT_FRAME:AddMessage("|cff66ccff[UltimateLeader]|r " .. tostring(msg))
end

function ns:SafeCall(where, fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then ns:Print("|cffff5555error (%s):|r %s", where, tostring(err)) end
    return ok
end

function ns.Clamp(v, lo, hi)
    v = tonumber(v) or lo
    if v < lo then return lo elseif v > hi then return hi end
    return v
end

function ns.YesNo(v) return v and L["YES"] or L["NO"] end

function ns.ParseBool(s)
    s = s and s:lower()
    if s == "on" or s == "1" or s == "si" or s == "sí" or s == "yes" or s == "true" then return true end
    if s == "off" or s == "0" or s == "no" or s == "false" then return false end
    return nil
end

local function InHomeGroup()
    if LE_PARTY_CATEGORY_HOME then return IsInGroup(LE_PARTY_CATEGORY_HOME) end
    return IsInGroup()
end
local function InInstanceGroup()
    return LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) or false
end

function ns.InGroup() return IsInGroup() or IsInRaid() end
function ns.IsLeader() return UnitIsGroupLeader("player") and true or false end
function ns.IsAssist() return UnitIsGroupAssistant("player") and true or false end
function ns.IsLeadOrAssist() return ns.IsLeader() or ns.IsAssist() end

-- Puede poner marcas: solo, en grupo, o en banda siendo líder/asistente
function ns.CanMark()
    if not IsInRaid() then return true end
    return ns.IsLeadOrAssist()
end

-- Lista de unidades del grupo (incluido el jugador)
function ns.GroupUnits()
    local list = {}
    if IsInRaid() then
        for i = 1, GetNumGroupMembers() do list[#list + 1] = "raid" .. i end
    else
        list[1] = "player"
        for i = 1, GetNumSubgroupMembers() do list[#list + 1] = "party" .. i end
    end
    return list
end

------------------------------------------------------------------------
-- Cola de envíos espaciados
-- Muchos servidores 5.4.8 desconectan al jugador si recibe muchas órdenes en el mismo
-- instante (flood). Todo lo que se manda en serie (asistentes, quitar marcas, avisos de
-- grupos) pasa por esta cola: una orden cada cierto tiempo.
------------------------------------------------------------------------
local queue, qWait = {}, 0
local qFrame = CreateFrame("Frame")
qFrame:Hide()
qFrame:SetScript("OnUpdate", function(self, elapsed)
    qWait = qWait - elapsed
    if qWait > 0 then return end
    local item = table.remove(queue, 1)
    if not item then self:Hide(); return end
    ns:SafeCall("Cola", item.fn)
    qWait = item.delay or 0.4
end)

-- Añade una orden a la cola; delay = espera antes de la siguiente
function ns:Queue(fn, delay)
    queue[#queue + 1] = { fn = fn, delay = delay }
    qFrame:Show()
end
function ns:QueueBusy() return #queue > 0 end

------------------------------------------------------------------------
-- Canal de los avisos
------------------------------------------------------------------------
local function PickChannel()
    local ch = ns.db.count.channel
    if ch == "local" then return nil end
    if InInstanceGroup() and not InHomeGroup() then return "INSTANCE_CHAT" end
    if IsInRaid() then
        if ch ~= "raid" and ns.IsLeadOrAssist() then return "RAID_WARNING" end
        return "RAID"
    end
    if IsInGroup() then
        if ch == "rw" and ns.IsLeader() then return "RAID_WARNING" end
        return "PARTY"
    end
    return nil
end

function ns:Announce(msg)
    local channel = PickChannel()
    if channel then
        SendChatMessage(msg, channel)
    else
        -- Fuera de grupo (o modo prueba): alerta solo en tu pantalla
        if RaidNotice_AddMessage and RaidWarningFrame then
            RaidNotice_AddMessage(RaidWarningFrame, msg, ChatTypeInfo and ChatTypeInfo["RAID_WARNING"] or { r = 1, g = 0.3, b = 0.1 })
        end
        if PlaySound then PlaySound("RaidWarning") end
        ns:Print(msg)
    end
end

-- Pull y descanso: SIEMPRE alerta de banda (para quien no use DBM), sea cual sea el canal
-- elegido. Solo "Solo yo (prueba)" la deja en tu pantalla. Si no tienes permiso para la
-- alerta de banda (en banda hace falta líder o asistente; en grupo, líder), va al chat.
local rwNoticeShown = false
local function PickWarnChannel()
    if ns.db.count.channel == "local" then return nil end
    if InInstanceGroup() and not InHomeGroup() then
        if ns.IsLeadOrAssist() then return "RAID_WARNING" end
        return "INSTANCE_CHAT"
    end
    if IsInRaid() then
        if ns.IsLeadOrAssist() then return "RAID_WARNING" end
        return "RAID"
    end
    if IsInGroup() then
        if ns.IsLeader() then return "RAID_WARNING" end
        return "PARTY"
    end
    return nil
end

function ns:AnnounceWarn(msg)
    local channel = PickWarnChannel()
    if channel == nil then return ns:Announce(msg) end   -- fuera de grupo / prueba: en tu pantalla
    if channel ~= "RAID_WARNING" and not rwNoticeShown then
        rwNoticeShown = true
        ns:Print(L["RW_FALLBACK"])
    end
    SendChatMessage(msg, channel)
end

local function Join(prefix, n)
    prefix = prefix or ""
    if prefix == "" then return tostring(n) end
    if prefix:sub(-1) == " " then return prefix .. n end
    return prefix .. " " .. n
end
ns.Join = Join

------------------------------------------------------------------------
-- Barras de DBM (y BigWigs, que entiende los mismos mensajes)
-- DBM 5.4.x usa el prefijo de addon "D4":  "PT\t<s>" = pull (0 = cancelar).
-- El descanso, en el DBM 5.4.8, NO usa "BT" (esa orden no existe en esa versión): es un
-- temporizador normal "U\t<s>\t<texto>" con el texto "¡Descanso!" (igual que /dbm break).
-- Solo las aceptan si las manda el líder o un asistente (en grupo de 5, cualquiera).
------------------------------------------------------------------------
local function AddonChannel()
    if InInstanceGroup() and not InHomeGroup() then return "INSTANCE_CHAT" end
    if IsInRaid() then return "RAID" end
    if IsInGroup() then return "PARTY" end
    return nil
end

function ns:SendDBM(kind, seconds)
    local ch = AddonChannel()
    if not ch then return false end
    SendAddonMessage("D4", kind .. "\t" .. math.floor(seconds or 0), ch)
    return true
end

-- 300 -> "5 min", 90 -> "1:30"
function ns.FormatTime(sec)
    sec = math.floor(sec or 0)
    if sec >= 60 and sec % 60 == 0 then return math.floor(sec / 60) .. " min" end
    if sec >= 60 then return string.format("%d:%02d", math.floor(sec / 60), sec % 60) end
    return sec .. " s"
end

function ns:SendDBMRaw(msg)
    local ch = AddonChannel()
    if not ch then return false end
    SendAddonMessage("D4", msg, ch)
    return true
end

-- Texto de la barra: el de tu DBM si lo tienes ("¡Descanso!"); si no, según el idioma del juego
local function BreakBarText()
    local t = _G.DBM_CORE_TIMER_BREAK
    if type(t) ~= "string" or t == "" then
        local loc = GetLocale()
        t = (loc == "esES" or loc == "esMX") and "¡Descanso!" or "Break time!"
    end
    return t:sub(1, 16)   -- DBM corta el texto a 16 caracteres
end

-- DBM no se muestra a sí mismo los temporizadores que envía: tu propia barra se crea aquí
local function LocalBreakBar(seconds, text)
    local bars = _G.DBM and _G.DBM.Bars
    if not bars then return end
    if seconds > 0 then
        pcall(bars.CreateBar, bars, seconds, text, "Interface\\Icons\\Spell_Holy_BorrowedTime")
    else
        pcall(bars.CancelBar, bars, text)
    end
end

local brk = { active = false, endT = 0, text = nil }
function ns:StartBreak(seconds)
    local b = ns.db.brk
    seconds = math.floor(ns.Clamp(seconds or b.seconds, 2, 3600))   -- DBM no acepta menos de 2 s
    if IsInRaid() and not ns.IsLeadOrAssist() then ns:Print(L["NEED_LEAD_ASSIST"]) end
    local text = BreakBarText()
    local sent = ns:SendDBMRaw("U\t" .. seconds .. "\t" .. text)
    LocalBreakBar(seconds, text)
    if b.warn then ns:AnnounceWarn(Join(b.msg, ns.FormatTime(seconds))) end
    brk.active, brk.endT, brk.text = true, GetTime() + seconds, text
    ns:Print(sent and L["BREAK_SENT"] or L["BREAK_LOCAL"], ns.FormatTime(seconds))
end

function ns:CancelBreak()
    if not brk.active or GetTime() > brk.endT then
        brk.active = false
        return ns:Print(L["BREAK_NONE"])
    end
    brk.active = false
    -- Esta versión de DBM no tiene orden para quitar la barra a los demás: se reenvía la misma
    -- barra con 2 s, así se acaba enseguida. La tuya se quita al momento.
    local text = brk.text or BreakBarText()
    ns:SendDBMRaw("U\t2\t" .. text)
    LocalBreakBar(0, text)
    if ns.db.brk.warn and (ns.db.brk.cancelMsg or "") ~= "" then ns:AnnounceWarn(ns.db.brk.cancelMsg) end
end

------------------------------------------------------------------------
-- Cuenta atrás de pull
------------------------------------------------------------------------
local pull = { active = false, endT = 0, nextS = 0, total = 0 }
ns.pull = pull
local ticker = CreateFrame("Frame")
ticker:Hide()

-- Texto que se envía cuando quedan s segundos (nil si en ese segundo no se avisa)
function ns.TickText(s)
    local c = ns.db.count
    if s <= 0 then return c.nowMsg end
    local step = math.max(1, math.floor(c.step))
    if s <= c.everyFrom or s % step == 0 then return Join(c.tickMsg, s) end
    return nil
end

local function Fire(s)
    local text = ns.TickText(s)
    if text then ns:AnnounceWarn(text) end
end

ticker:SetScript("OnUpdate", function(self)
    local rem = pull.endT - GetTime()
    while pull.active and pull.nextS >= 0 and rem <= pull.nextS do
        Fire(pull.nextS)
        pull.nextS = pull.nextS - 1
    end
    if pull.nextS < 0 then
        pull.active = false
        self:Hide()
    end
    ns:OnPullChanged()
end)

function ns:StartPull(seconds)
    local c = ns.db.count
    seconds = math.floor(ns.Clamp(seconds or c.seconds, 0, 300))
    if pull.active then ns:Print(L["PULL_RUNNING"]) end
    pull.total = seconds
    if seconds <= 0 then
        pull.active = false
        ticker:Hide()
        ns:AnnounceWarn(c.nowMsg)
        ns:OnPullChanged()
        return
    end
    -- Primero la alerta de banda (todos la ven) y después, si está activada, la barra de DBM
    ns:AnnounceWarn(Join(c.startMsg, seconds))
    if c.dbmPull then ns:SendDBM("PT", seconds) end
    pull.active = true
    pull.endT = GetTime() + seconds
    pull.nextS = seconds - 1
    ticker:Show()
    ns:OnPullChanged()
end

function ns:CancelPull(silent)
    if not pull.active then
        if not silent then ns:Print(L["PULL_NONE"]) end
        return
    end
    pull.active = false
    ticker:Hide()
    if ns.db.count.dbmPull then ns:SendDBM("PT", 0) end
    if not silent and (ns.db.count.cancelMsg or "") ~= "" then ns:AnnounceWarn(ns.db.count.cancelMsg) end
    ns:OnPullChanged()
end

function ns:PullRemaining()
    if not pull.active then return nil end
    return math.max(0, math.ceil(pull.endT - GetTime()))
end

-- La ventana flotante redefine esto para mostrar los segundos en el botón
function ns:OnPullChanged() end

------------------------------------------------------------------------
-- Marcas de banda
------------------------------------------------------------------------
function ns:MarkTarget(index)
    if not ns.CanMark() then return ns:Print(L["NEED_LEAD_ASSIST"]) end
    if not UnitExists("target") then return ns:Print(L["NO_TARGET"]) end
    if index ~= 0 and GetRaidTargetIndex("target") == index then
        SetRaidTarget("target", 0)          -- misma marca: se quita (como el menú del juego)
    else
        SetRaidTarget("target", index)      -- si la marca estaba en otro, el juego la mueve
    end
end

-- Quita todas las marcas: pone cada marca sobre ti (se retira de donde estuviera) y luego te la quita.
function ns:ClearAllMarks()
    if not ns.CanMark() then return ns:Print(L["NEED_LEAD_ASSIST"]) end
    for i = 1, 8 do
        ns:Queue(function() SetRaidTarget("player", i) end, 0.25)
    end
    ns:Queue(function()
        SetRaidTarget("player", 0)
        ns:Print(L["MARKS_CLEARED"])
    end, 0.25)
end

-- Abre la ventana de banda del juego (pestaña Banda de la ventana social, como la tecla O)
function ns:ToggleRaidWindow()
    if ToggleRaidFrame then
        ToggleRaidFrame()
    elseif ToggleFriendsFrame then
        ToggleFriendsFrame(FRIEND_TAB_RAID or 4)
    end
end

function ns:ReadyCheck()
    if ns.InGroup() and not ns.IsLeadOrAssist() then return ns:Print(L["NEED_LEAD_ASSIST"]) end
    DoReadyCheck()
end

-- Pull: si ya está en marcha, lo cancela; si no, lo empieza.
function ns:TogglePull()
    if pull.active then ns:CancelPull() else ns:StartPull() end
end

------------------------------------------------------------------------
-- Aviso de grupos: una alerta con el texto y otra por cada grupo encendido
------------------------------------------------------------------------
-- Nombres de un subgrupo (fuera de banda, el grupo 1 es tu grupo)
function ns:GroupNames(g)
    local list = {}
    if IsInRaid() then
        for i = 1, GetNumGroupMembers() do
            local name, _, sub = GetRaidRosterInfo(i)
            if name and sub == g then list[#list + 1] = name end
        end
    elseif g == 1 then
        for _, u in ipairs(ns.GroupUnits()) do
            local name = UnitName(u)
            if name then list[#list + 1] = name end
        end
    end
    return list
end

-- Parte un texto largo en mensajes de hasta 250 caracteres, cortando por comas
local function Split(prefix, names)
    local out, cur = {}, prefix
    for i, n in ipairs(names) do
        local piece = (cur == prefix and "" or ", ") .. n
        if #cur + #piece > 250 then
            out[#out + 1] = cur
            cur = prefix .. n
        else
            cur = cur .. piece
        end
    end
    out[#out + 1] = cur
    return out
end

local function Trim(t) return ((t or ""):gsub("^%s+", ""):gsub("%s+$", "")) end

-- Tres envíos separados (pestaña Alertas): texto, traducción (ns:SendTranslation) y grupos.
local function Say(m) ns:Queue(function() ns:Announce(m) end, 0.6) end   -- espaciadas: sin flood

function ns:SendText()
    local text = ns.ApplyCase(Trim(ns.db.groups.text))
    if text == "" then return ns:Print(L["TEXT_NONE"]) end
    Say(text)
end

-- Una alerta por grupo encendido, con el mismo nombre que su botón: "Gp1: Ana, Pepito, ..."
function ns:SendGroupLists()
    local g = ns.db.groups
    local any = false
    for i = 1, 8 do
        if g.sel[i] then
            any = true
            local names = ns:GroupNames(i)
            if #names == 0 then
                ns:Print(L["GROUPS_EMPTY"], i)
            else
                for _, m in ipairs(Split(ns.ApplyCase(L["GROUP_LINE"]:format(i, "")), names)) do Say(m) end
            end
        end
    end
    if not any then ns:Print(L["GROUPS_NOSEL"]) end
end

-- Listas de habilidades de banda por clase, en orden alfabético:
--   "Stormlash: Ana, Pepito, ..."     (Tótem de látigo de tormenta: todos los chamanes)
--   "Skull Banner: Juan, Luis, ..."   (Estandarte de calavera: todos los guerreros)
-- Solo cuenta jugadores conectados. Si no cabe en una alerta, se parte en varias.
local CLASS_LISTS = {
    stormlash = { class = "SHAMAN",  prefix = "Stormlash: ",    none = "STORMLASH_NONE" },
    banner    = { class = "WARRIOR", prefix = "Skull Banner: ", none = "BANNER_NONE" },
}

function ns:ClassNames(class)
    local list = {}
    if IsInRaid() then
        for i = 1, GetNumGroupMembers() do
            local name, _, _, _, _, file, _, online = GetRaidRosterInfo(i)
            if name and file == class and online then list[#list + 1] = name end
        end
    else
        for _, u in ipairs(ns.GroupUnits()) do
            local _, file = UnitClass(u)
            if file == class and UnitIsConnected(u) then
                local name = UnitName(u)
                if name then list[#list + 1] = name end
            end
        end
    end
    table.sort(list, function(a, b)
        local la, lb = ns.Lower(a), ns.Lower(b)
        if la == lb then return a < b end
        return la < lb
    end)
    return list
end

function ns:SendClassList(key)
    local def = CLASS_LISTS[key]
    if not def then return end
    local names = ns:ClassNames(def.class)
    if #names == 0 then return ns:Print(L[def.none]) end
    for _, m in ipairs(Split(def.prefix, names)) do Say(m) end
end

-- Texto y grupos a la vez (comando /ul alertas)
function ns:SendGroups()
    local g = ns.db.groups
    local any = false
    for i = 1, 8 do if g.sel[i] then any = true end end
    if Trim(g.text) == "" and not any then return ns:Print(L["GROUPS_NONE"]) end
    if Trim(g.text) ~= "" then ns:SendText() end
    if any then ns:SendGroupLists() end
end

------------------------------------------------------------------------
-- Mayúsculas / minúsculas en UTF-8 (latín con acentos y cirílico)
-- string.upper/lower de WoW solo cambian letras ASCII.
------------------------------------------------------------------------
local UP, LOW = {}, {}
local function pair(lo, up) LOW[up] = lo; UP[lo] = up end
for b = 0xA0, 0xBE do               -- à..þ  <->  À..Þ
    if b ~= 0xB7 then pair(string.char(0xC3, b), string.char(0xC3, b - 0x20)) end
end
for b = 0xB0, 0xBF do pair(string.char(0xD0, b), string.char(0xD0, b - 0x20)) end   -- а..п
for b = 0x80, 0x8F do pair(string.char(0xD1, b), string.char(0xD0, b + 0x20)) end   -- р..я
pair(string.char(0xD1, 0x91), string.char(0xD0, 0x81))                                  -- ё
local UTF8 = "[%z\1-\127\194-\244][\128-\191]*"

local function CharCase(ch)
    if ch:match("^%l$") or UP[ch] then return "l" end
    if ch:match("^%u$") or LOW[ch] then return "u" end
    return nil
end
function ns.Upper(str) return (str:gsub(UTF8, function(ch) return UP[ch] or ch:upper() end)) end

-- Formato de las alertas (opción "Mayúsculas" de la pestaña Alertas):
--   upper    = TODO EN MAYÚSCULAS
--   lower    = todo en minúsculas
--   sentence = Solo la primera mayúscula (y la de cada frase tras . ! ?)   <- por defecto
--   title    = Cada Palabra Con La Primera Mayúscula
local function UpChar(ch) return UP[ch] or ch:upper() end
local function IsLetter(ch) return ch:match("^%a$") or UP[ch] or LOW[ch] end
function ns.ApplyCase(str, mode)
    str = str or ""
    mode = mode or (ns.db and ns.db.groups.case) or "sentence"
    if mode == "upper" then return ns.Upper(str) end
    local low = ns.Lower(str)
    if mode == "lower" then return low end
    local out, capNext, prevLetter = {}, true, false
    for ch in low:gmatch(UTF8) do
        local letter = IsLetter(ch)
        if letter then
            if (mode == "title" and not prevLetter) or (mode == "sentence" and capNext) then
                ch = UpChar(ch)
            end
            capNext = false
        elseif mode == "sentence" and ch:match("^[%.!%?]$") then
            capNext = true
        elseif ch:match("^%d$") then
            capNext = false
        end
        prevLetter = letter and true or (ch:match("^[%d']$") and prevLetter) or false
        out[#out + 1] = ch
    end
    return table.concat(out)
end
function ns.Lower(str) return (str:gsub(UTF8, function(ch) return LOW[ch] or ch:lower() end)) end

-- Aplica a la traducción el formato del original:
--   todo en mayúsculas -> todo en mayúsculas; todo en minúsculas -> todo en minúsculas;
--   mezcla -> la primera letra igual que la del original.
function ns.MatchCase(src, out)
    local up, low, first = 0, 0, nil
    for ch in src:gmatch(UTF8) do
        local c = CharCase(ch)
        if c then
            first = first or c
            if c == "u" then up = up + 1 else low = low + 1 end
        end
    end
    if up > 0 and low == 0 then return ns.Upper(out) end
    if low > 0 and up == 0 then return ns.Lower(out) end
    if first then
        local done = false
        return (out:gsub(UTF8, function(ch)
            if done or not CharCase(ch) then return ch end
            done = true
            if first == "u" then return UP[ch] or ch:upper() end
            return LOW[ch] or ch:lower()
        end))
    end
    return out
end

-- Mensajes guardados
function ns:LoadPreset(i)
    local m = ns.db.presets[i]
    if not m then return end
    ns.db.groups.text = m.es or ""
    ns.db.groups.trans = m.en or ""
    ns.db.groups.pname = m.name or ""
end


function ns:RenamePreset(i, name)
    local m = ns.db.presets[i]
    if not m then return ns:Print(L["PRESET_NOSEL"]) end
    name = Trim(name)
    if name == "" then return ns:Print(L["PRESET_NONAME"]) end
    m.name = name
    ns:Print(L["PRESET_RENAMED"], name)
end

function ns:SavePreset()
    local g = ns.db.groups
    local es = ns.ApplyCase(Trim(g.text))
    local en = ns.ApplyCase(Trim(g.trans))
    if es == "" and en == "" then ns:Print(L["PRESET_EMPTY"]); return end
    for i, m in ipairs(ns.db.presets) do
        if m.es == es and m.en == en then ns:Print(L["PRESET_EXISTS"]); return i end
    end
    local name = Trim(g.pname)
    if name == "" then name = ShortName(es ~= "" and es or en) end
    table.insert(ns.db.presets, { name = name, es = es, en = en })
    ns:Print(L["PRESET_SAVED"])
    return #ns.db.presets
end

function ns:DeletePreset(i)
    if ns.db.presets[i] then
        table.remove(ns.db.presets, i)
        ns:Print(L["PRESET_DELETED"])
    end
end

-- Envía solo el texto traducido (botón propio, nunca automático)
function ns:SendTranslation()
    local trans = ns.ApplyCase((((ns.db.groups.trans or ""):gsub("^%s+", ""):gsub("%s+$", ""))))
    if trans == "" then return ns:Print(L["TR_NONE"]) end
    ns:Queue(function() ns:Announce(trans) end, 0.6)
end

-- Traducción del texto de alertas: la hace este addon (Translate.lua), sin otros addons
-- y sin conexión (WoW no lo permite). Solo se calcula al pulsar Inglés o Ruso.
function ns:TranslateGroups(lang)
    local text = Trim(ns.db.groups.text)
    if text == "" then return ns:Print(L["TR_EMPTY"]) end
    local ok, out = pcall(ns.Translate, text, lang)
    if not ok or type(out) ~= "string" or out == "" then return ns:Print(L["TR_FAIL"]) end
    ns.db.groups.trans = ns.ApplyCase(out)
    ns:Print(L["TR_DONE"])
    if ns.RefreshOptions then ns:RefreshOptions() end
end

------------------------------------------------------------------------
-- Acciones de líder
------------------------------------------------------------------------
-- Botón M. Desp.: clic derecho pone necesidad antes que codicia; clic izquierdo
-- alterna: si ya hay maestro despojador lo quita (necesidad antes que codicia), si no, te lo asigna.
function ns:SetNeedBeforeGreed()
    if not ns.InGroup() then return ns:Print(L["NEED_GROUP"]) end
    if not ns.IsLeader() then return ns:Print(L["NEED_LEAD"]) end
    SetLootMethod("needbeforegreed")
    ns:Print(L["LOOT_NBG"])
end

function ns:ToggleMasterLoot(button)
    if not ns.InGroup() then return ns:Print(L["NEED_GROUP"]) end
    if not ns.IsLeader() then return ns:Print(L["NEED_LEAD"]) end
    if button == "RightButton" or GetLootMethod() == "master" then
        ns:SetNeedBeforeGreed()
    else
        ns:SetMasterLoot()
    end
end

function ns:SetMasterLoot(name)
    if not ns.InGroup() then return ns:Print(L["NEED_GROUP"]) end
    if not ns.IsLeader() then return ns:Print(L["NEED_LEAD"]) end
    name = name or UnitName("player")
    SetLootMethod("master", name)
    ns:Print(L["ML_SET"], name)
end

-- Otros miembros del grupo para el menú de pasar el botín: { {name=, class=}, ... }
function ns:OtherMembers()
    local me = UnitName("player")
    local list = {}
    for _, u in ipairs(ns.GroupUnits()) do
        local name = UnitName(u)
        if name and name ~= me and name ~= UNKNOWNOBJECT then
            local _, class = UnitClass(u)
            list[#list + 1] = { name = GetUnitName and GetUnitName(u, true) or name, class = class }
        end
    end
    table.sort(list, function(a, b) return a.name < b.name end)
    return list
end

-- Dar o quitar asistente a todos, de uno en uno (0,5 s entre cada jugador).
-- Antes se mandaba todo a la vez y el servidor lo tomaba como flood y desconectaba.
-- Tampoco se usa SetEveryoneIsAssistant: no todos los servidores 5.4.8 la tienen.
local assistBusy = false
function ns:SetAssistAll(give)
    if not IsInRaid() then return ns:Print(L["NEED_RAID"]) end
    if not ns.IsLeader() then return ns:Print(L["NEED_LEAD"]) end
    if assistBusy then return ns:Print(L["ASSIST_BUSY"]) end
    local me = UnitName("player")
    local names = {}
    for i = 1, GetNumGroupMembers() do
        local name, rank = GetRaidRosterInfo(i)
        if name and name ~= me and ((give and rank == 0) or (not give and rank == 1)) then
            names[#names + 1] = name
        end
    end
    if #names == 0 then
        return ns:Print(give and L["ASSIST_GIVEN"] or L["ASSIST_REMOVED"], 0)
    end
    assistBusy = true
    ns:Print(L["ASSIST_WORKING"], #names)
    local done = 0
    for _, target in ipairs(names) do
        ns:Queue(function()
            -- vuelve a mirar la banda: alguien pudo salir o cambiar de rango
            if not (IsInRaid() and ns.IsLeader()) then return end
            for i = 1, GetNumGroupMembers() do
                local name, rank = GetRaidRosterInfo(i)
                if name == target then
                    if give and rank == 0 then
                        PromoteToAssistant("raid" .. i); done = done + 1
                    elseif not give and rank == 1 then
                        DemoteAssistant("raid" .. i); done = done + 1
                    end
                    return
                end
            end
        end, 0.5)
    end
    ns:Queue(function()
        assistBusy = false
        ns:Print(give and L["ASSIST_GIVEN"] or L["ASSIST_REMOVED"], done)
    end, 0)
end

------------------------------------------------------------------------
-- Eventos
------------------------------------------------------------------------
local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:RegisterEvent("GROUP_ROSTER_UPDATE")
ev:RegisterEvent("PARTY_LEADER_CHANGED")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:RegisterEvent("UI_SCALE_CHANGED")

ev:SetScript("OnEvent", function(self, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 ~= ADDON_NAME then return end
        UltimateLeaderDB = CopyDefaults(ns.defaults, UltimateLeaderDB)
        if type(UltimateLeaderDB.presets) ~= "table" then UltimateLeaderDB.presets = DefaultPresets() end
        for _, m in ipairs(UltimateLeaderDB.presets) do          -- mensajes guardados sin nombre (v1.0.1.0)
            if not m.name or m.name == "" then m.name = ShortName(m.es ~= "" and m.es or m.en) end
        end
        ns.db = UltimateLeaderDB
        self:UnregisterEvent("ADDON_LOADED")
    elseif event == "PLAYER_LOGIN" then
        ns:SafeCall("Ventana", ns.BuildBar, ns)
        ns:SafeCall("Opciones", ns.BuildOptions, ns)
        ns:Print(L["LOADED"], ns.VERSION)
    elseif event == "PLAYER_REGEN_ENABLED" then
        if ns.pendingLayout then ns:SafeCall("Ventana", ns.ApplyBar, ns) end
    else
        if ns.bar then ns:SafeCall("Ventana", ns.ApplyBar, ns) end
    end
end)

------------------------------------------------------------------------
-- Comandos
------------------------------------------------------------------------
local commands = ns.commands

function commands.help()
    for line in (L["HELP_TEXT"] .. "\n"):gmatch("(.-)\n") do
        if line ~= "" then DEFAULT_CHAT_FRAME:AddMessage(line) end
    end
end

function commands.pull(args)
    local n = tonumber(args:match("^(%d+)"))
    ns:StartPull(n)
end
function commands.cancel() ns:CancelPull() end
-- /ul break 300  |  /ul break 5m  |  /ul break off
commands["break"] = function(args)
    local a = (args or ""):lower()
    if a == "off" or a == "cancel" or a == "0" then return ns:CancelBreak() end
    local n, unit = a:match("^(%d+)%s*(%a*)")
    n = tonumber(n)
    if n and (unit == "m" or unit == "min") then n = n * 60 end
    ns:StartBreak(n)
end
commands.descanso = commands["break"]
function commands.groups() ns:SendGroups() end
commands.alerts = commands.groups
commands.alertas = commands.groups
function commands.texto() ns:SendText() end
commands.text = commands.texto
function commands.grupos() ns:SendGroupLists() end
commands.lists = commands.grupos
function commands.stormlash() ns:SendClassList("stormlash") end
commands.latigo = commands.stormlash
function commands.banner() ns:SendClassList("banner") end
commands.estandarte = commands.banner
function commands.raid() ns:ToggleRaidWindow() end
commands.banda = commands.raid
commands.stop = commands.cancel

function commands.ml(args)
    local name = args:match("^(%S+)")
    ns:SetMasterLoot(name)
end

function commands.assist(args)
    local state = ns.ParseBool(args:match("^(%S+)"))
    if state == nil then state = true end
    ns:SetAssistAll(state)
end

function commands.clear() ns:ClearAllMarks() end
function commands.ready() ns:ReadyCheck() end

function commands.reset()
    local saved = ns.db.presets            -- los mensajes guardados no se borran al restablecer
    wipe(UltimateLeaderDB)
    UltimateLeaderDB = CopyDefaults(ns.defaults, UltimateLeaderDB)
    UltimateLeaderDB.presets = type(saved) == "table" and saved or {}
    ns.db = UltimateLeaderDB
    ns:ApplyBar()
    if ns.RefreshOptions then ns:RefreshOptions() end
    ns:Print(L["RESET_DONE"])
end

SLASH_ULTIMATELEADER1 = "/ul"
SLASH_ULTIMATELEADER2 = "/uleader"
SlashCmdList["ULTIMATELEADER"] = function(msg)
    msg = msg or ""
    local cmd, args = msg:match("^%s*(%S*)%s*(.-)%s*$")
    cmd = (cmd or ""):lower()
    if cmd == "" then cmd = "ui" end
    local fn = commands[cmd]
    if fn then
        ns:SafeCall("/ul " .. cmd, fn, args or "")
    else
        ns:Print(L["UNKNOWN_CMD"])
    end
end
