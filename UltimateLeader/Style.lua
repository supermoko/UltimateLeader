-- UltimateLeader: estilo compartido (mismos colores y marcos que RuEn Translator / UltimatePointer)
local ADDON_NAME, ns = ...

local UI = {}
ns.UI = UI

UI.FLAT = {
    bgFile = "Interface\\Buttons\\WHITE8X8",
    edgeFile = "Interface\\Buttons\\WHITE8X8",
    edgeSize = 1,
    insets = { left = 1, right = 1, top = 1, bottom = 1 },
}
UI.C = {
    bg       = { 0.07, 0.08, 0.10, 0.97 },
    panel    = { 0.11, 0.13, 0.16, 1 },
    row      = { 0.12, 0.13, 0.17, 1 },
    rowHover = { 0.16, 0.18, 0.23, 1 },
    line     = { 0.27, 0.30, 0.36, 1 },
    on       = { 0.14, 0.42, 0.26, 1 },
    off      = { 0.16, 0.17, 0.21, 1 },
    accent   = { 0.40, 0.80, 1.00, 1 },
    hint     = { 0.60, 0.62, 0.68, 1 },
    warn     = { 1.00, 0.55, 0.20, 1 },
}

-- Colores de banda (marcadores de suelo) de 5.4.8: 1 azul, 2 verde, 3 morado, 4 rojo, 5 amarillo
UI.WORLD = {
    { 0.25, 0.55, 1.00 },
    { 0.25, 0.85, 0.25 },
    { 0.75, 0.35, 1.00 },
    { 0.95, 0.20, 0.20 },
    { 1.00, 0.90, 0.20 },
}

function UI.Paint(f, bg, border)
    if not f.__flat then f:SetBackdrop(UI.FLAT); f.__flat = true end
    f:SetBackdropColor(bg[1], bg[2], bg[3], bg[4] or 1)
    f:SetBackdropBorderColor(border[1], border[2], border[3], border[4] or 1)
end

function UI.Text(parent, str, x, y, font, r, g, b, width)
    local fs = parent:CreateFontString(nil, "OVERLAY", font or "GameFontNormal")
    fs:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    fs:SetJustifyH("LEFT")
    if width then fs:SetWidth(width) end
    fs:SetText(str or "")
    if r then fs:SetTextColor(r, g, b) end
    return fs
end

function UI.Tip(frame, title, body)
    GameTooltip:SetOwner(frame, "ANCHOR_RIGHT")
    GameTooltip:SetText(title or "", 1, 1, 1)
    if body then GameTooltip:AddLine(body, 0.8, 0.8, 0.8, true) end
    GameTooltip:Show()
end

function UI.ClassColor(class)
    local c = class and (CUSTOM_CLASS_COLORS or RAID_CLASS_COLORS)[class]
    if c then return c.r, c.g, c.b end
    return 1, 1, 1
end

------------------------------------------------------------------------
-- Fuentes: las del juego y las registradas por otros addons con LibSharedMedia
------------------------------------------------------------------------
local GAME_FONTS = {
    { "Friz Quadrata", "Fonts\\FRIZQT__.TTF" },
    { "Arial Narrow",  "Fonts\\ARIALN.TTF" },
    { "Skurri",        "Fonts\\skurri.ttf" },
    { "Morpheus",      "Fonts\\MORPHEUS.ttf" },
}

local function LSM()
    return LibStub and LibStub("LibSharedMedia-3.0", true)
end

-- Devuelve { {name, path}, ... } sin duplicados, ordenada por nombre
function UI.FontList()
    local list, seen = {}, {}
    local function add(name, path)
        if name and path and path ~= "" and not seen[name] then
            seen[name] = true
            list[#list + 1] = { name, path }
        end
    end
    for _, f in ipairs(GAME_FONTS) do add(f[1], f[2]) end
    local lsm = LSM()
    if lsm and lsm.List then
        for _, name in ipairs(lsm:List("font") or {}) do add(name, lsm:Fetch("font", name, true)) end
    end
    table.sort(list, function(a, b) return a[1]:lower() < b[1]:lower() end)
    return list
end

-- Ruta y tamaño de la fuente elegida (o la del juego si no hay ninguna)
function UI.Font()
    local d = ns.db.bar
    local size = d.fontSize or 11
    if d.font and d.font ~= "" then
        local lsm = LSM()
        local path = lsm and lsm.Fetch and lsm:Fetch("font", d.font, true) or nil
        path = path or (d.fontPath ~= "" and d.fontPath) or nil
        if path then return path, size end
    end
    local path = GameFontHighlightSmall and GameFontHighlightSmall:GetFont()
    return path or "Fonts\\FRIZQT__.TTF", size
end
