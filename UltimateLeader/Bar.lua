--[[
    UltimateLeader: ventana flotante
      - Marcas de banda (8 + quitar marca del objetivo)
      - Colores de banda / marcadores de suelo (5 + quitar todos) con botones seguros
      - Ready (clic derecho: pestaña Alertas), Pull (si está en marcha, pulsarlo de nuevo lo cancela; clic derecho: pestaña Cuenta atrás)
        (quitar marcas / colores: el último icono de cada fila)
      - Botones de líder: botín maestro, pasar botín maestro, dar / quitar asistente
      - Grupos (abre la configuración en la pestaña Grupos)
      - Candado (botón del mismo tamaño, a la derecha) para bloquear o mover la ventana
    Los botones seguros (colores) no se pueden recolocar ni mostrar u ocultar en combate:
    esos cambios se aplazan hasta PLAYER_REGEN_ENABLED.
]]
local ADDON_NAME, ns = ...
local L = ns.L
local UI = ns.UI
local C, Paint = UI.C, UI.Paint
local MEDIA = ns.MEDIA
local RAID_ICONS = "Interface\\TargetingFrame\\UI-RaidTargetingIcons"

local bar, lockBtn, passMenu
local sections = {}            -- { key=, items = {...} }
local pullItems = {}           -- botones que muestran los segundos restantes

------------------------------------------------------------------------
-- Piezas
------------------------------------------------------------------------
local function Hover(btn)
    btn:HookScript("OnEnter", function(self)
        if self.__flat then self:SetBackdropBorderColor(C.accent[1], C.accent[2], C.accent[3], 1) end
        if ns.db.bar.tips and self.tipTitle then
            local body = self.tipBody
            if type(body) == "function" then body = body() end
            UI.Tip(self, self.tipTitle, body)
        end
    end)
    btn:HookScript("OnLeave", function(self)
        if self.__flat then
            local b = self.activeBorder or C.line
            self:SetBackdropBorderColor(b[1], b[2], b[3], 1)
        end
        GameTooltip:Hide()
    end)
end

-- Botón base. secure = usa SecureActionButtonTemplate (colores de banda).
local function NewItem(kind, secure, name)
    local b
    if secure then
        b = CreateFrame("Button", name, bar, "SecureActionButtonTemplate")
    else
        b = CreateFrame("Button", name, bar)
    end
    b.kind = kind
    b.secure = secure
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    Paint(b, C.row, C.line)

    local icon = b:CreateTexture(nil, "ARTWORK")
    b.icon = icon
    local label = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    label:SetJustifyH("CENTER")
    b.label = label
    local count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    count:SetPoint("CENTER", b, "CENTER", 0, 0)
    count:Hide()
    b.count = count
    Hover(b)
    return b
end

local function MarkItem(i)
    local b = NewItem("mark")
    b.tipTitle = i == 0 and L["TIP_MARK0"] or L["MARK_" .. i]
    b.tipBody = i ~= 0 and L["TIP_MARK"] or nil
    if i == 0 then
        b.icon:SetTexture("Interface\\Buttons\\UI-GroupLoot-Pass-Up")
        b.icon:SetTexCoord(0, 1, 0, 1)
    else
        b.icon:SetTexture(RAID_ICONS)
        local col, row = (i - 1) % 4, math.floor((i - 1) / 4)
        b.icon:SetTexCoord(col / 4, (col + 1) / 4, row / 4, (row + 1) / 4)
    end
    b:SetScript("OnClick", function(_, button)
        if i == 0 then
            -- último icono: clic quita todas las marcas; clic derecho, solo la del objetivo
            if button == "RightButton" then ns:MarkTarget(0) else ns:ClearAllMarks() end
        elseif button == "RightButton" then
            ns:MarkTarget(0)
        else
            ns:MarkTarget(i)
        end
    end)
    return b
end

local function ColorItem(i)
    local b = NewItem("color", true, i == 0 and "UltimateLeaderColor0" or ("UltimateLeaderColor" .. i))
    if i == 0 then
        b.icon:SetTexture(MEDIA .. "NoColor")
        local m = {}
        for k = 1, 5 do m[#m + 1] = "/clearworldmarker " .. k end
        b:SetAttribute("type1", "macro")
        b:SetAttribute("macrotext1", table.concat(m, "\n"))
        b:SetAttribute("type2", "macro")
        b:SetAttribute("macrotext2", table.concat(m, "\n"))
        b:HookScript("OnClick", function() ns:Print(L["COLORS_CLEARED"]) end)
        b.tipTitle = L["TIP_COLOR0"]
    else
        local c = UI.WORLD[i]
        b.icon:SetTexture(MEDIA .. "Dot")
        b.icon:SetVertexColor(c[1], c[2], c[3])
        -- Clic: quita este color (si ya estaba) y lo coloca de nuevo donde hagas clic.
        b:SetAttribute("type1", "macro")
        b:SetAttribute("macrotext1", "/clearworldmarker " .. i .. "\n/worldmarker " .. i)
        b:SetAttribute("type2", "macro")
        b:SetAttribute("macrotext2", "/clearworldmarker " .. i)
        b.tipTitle = L["COLOR_" .. i]
        b.tipBody = L["TIP_COLOR"]
        b.markerIndex = i
    end
    return b
end

-- Botones de acción con texto / icono / ambos
local function ActionItem(key, iconPath, labelKey, tipTitle, tipBody, onClick, secureMacro)
    local b = NewItem("action", secureMacro ~= nil, secureMacro and ("UltimateLeader" .. key) or nil)
    b.key = key
    b.isAction = true
    b.icon:SetTexture(iconPath)
    b.labelText = L[labelKey]
    b.shortText = L["S" .. labelKey]   -- texto corto para "Icono y texto" (BTN_READY -> SBTN_READY)
    b.tipTitle = tipTitle
    b.tipBody = tipBody
    if secureMacro then
        b:SetAttribute("type1", "macro")
        b:SetAttribute("macrotext1", secureMacro)
        if onClick then b:HookScript("OnClick", onClick) end
    else
        b:SetScript("OnClick", onClick)
    end
    return b
end

------------------------------------------------------------------------
-- Menú para pasar el botín maestro
------------------------------------------------------------------------
local function ShowPassMenu(anchor)
    if not ns.InGroup() then return ns:Print(L["NEED_GROUP"]) end
    if not ns.IsLeader() then return ns:Print(L["NEED_LEAD"]) end
    local list = ns:OtherMembers()
    if #list == 0 then return ns:Print(L["NO_MEMBERS"]) end

    if not passMenu then
        passMenu = CreateFrame("Frame", "UltimateLeaderPassMenu", UIParent)
        passMenu:SetFrameStrata("DIALOG")
        passMenu:SetClampedToScreen(true)
        passMenu:EnableMouse(true)
        Paint(passMenu, C.bg, C.accent)
        passMenu.title = UI.Text(passMenu, L["PASS_TITLE"], 8, -7, "GameFontNormalSmall", C.accent[1], C.accent[2], C.accent[3])
        local close = CreateFrame("Button", nil, passMenu)
        close:SetWidth(16); close:SetHeight(16)
        close:SetPoint("TOPRIGHT", passMenu, "TOPRIGHT", -3, -3)
        local x = close:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        x:SetPoint("CENTER"); x:SetText("x"); x:SetTextColor(0.9, 0.4, 0.4)
        close:SetScript("OnClick", function() passMenu:Hide() end)
        passMenu.rows = {}
        tinsert(UISpecialFrames, "UltimateLeaderPassMenu")
    end
    for _, r in ipairs(passMenu.rows) do r:Hide() end

    local ROW_W, ROW_H, PER_COL = 120, 18, 15
    for i, m in ipairs(list) do
        local r = passMenu.rows[i]
        if not r then
            r = CreateFrame("Button", nil, passMenu)
            r:SetWidth(ROW_W); r:SetHeight(ROW_H)
            Paint(r, C.row, C.row)
            r.fs = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            r.fs:SetPoint("LEFT", r, "LEFT", 6, 0)
            r:SetScript("OnEnter", function(self) self:SetBackdropColor(unpack(C.rowHover)) end)
            r:SetScript("OnLeave", function(self) self:SetBackdropColor(unpack(C.row)) end)
            r:SetScript("OnClick", function(self)
                passMenu:Hide()
                ns:SetMasterLoot(self.member)
            end)
            passMenu.rows[i] = r
        end
        local col, row = math.floor((i - 1) / PER_COL), (i - 1) % PER_COL
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", passMenu, "TOPLEFT", 6 + col * (ROW_W + 4), -24 - row * (ROW_H + 2))
        r.member = m.name
        r.fs:SetFont(UI.Font())
        r.fs:SetText(m.name)
        r.fs:SetTextColor(UI.ClassColor(m.class))
        r:Show()
    end
    local cols = math.ceil(#list / PER_COL)
    local rows = math.min(#list, PER_COL)
    passMenu:SetWidth(12 + cols * ROW_W + (cols - 1) * 4)
    passMenu:SetHeight(30 + rows * (ROW_H + 2))
    passMenu:ClearAllPoints()
    passMenu:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -4)
    passMenu:Show()
end

------------------------------------------------------------------------
-- Construcción
------------------------------------------------------------------------
-- Se guarda la esquina superior derecha en unidades de pantalla (independientes de la escala
-- de la interfaz y de la escala de la ventana): así la posición es la misma en todos los
-- personajes aunque cada uno tenga otra escala de interfaz. Al crecer o encoger, la ventana
-- mantiene ese punto fijo y se extiende hacia la izquierda y hacia abajo.
local function SavePosition()
    local d = ns.db.bar
    local r, t = bar:GetRight(), bar:GetTop()
    local es = bar:GetEffectiveScale()
    if r and t and es and es > 0 then
        d.point, d.relPoint = "TOPRIGHT", "BOTTOMLEFT"
        d.x, d.y = r * es, t * es
        d.abs = true
    end
end

-- Coloca la ventana según la posición guardada
local function ApplyPosition()
    local d = ns.db.bar
    bar:ClearAllPoints()
    if d.abs then
        local es = bar:GetEffectiveScale()
        if not es or es <= 0 then es = 1 end
        bar:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", d.x / es, d.y / es)
    else
        -- posiciones de versiones anteriores: se colocan como antes y se convierten
        bar:SetPoint(d.point or "CENTER", UIParent, d.relPoint or "CENTER", d.x or 0, d.y or 0)
        SavePosition()
        if d.abs then ApplyPosition() end
    end
    -- que el juego no guarde la posición por personaje (layout-local.txt) y la pise al entrar
    if bar.SetUserPlaced then bar:SetUserPlaced(false) end
end

function ns:BuildBar()
    if bar then return end
    bar = CreateFrame("Frame", "UltimateLeaderBar", UIParent)
    ns.bar = bar
    bar:SetScale(ns.db.bar.scale or 1)
    bar:SetFrameStrata("MEDIUM")
    bar:SetClampedToScreen(true)
    bar:SetMovable(true)
    bar:EnableMouse(true)
    bar:RegisterForDrag("LeftButton")
    bar:SetScript("OnDragStart", function(self)
        if not ns.db.bar.locked and not InCombatLockdown() then self:StartMoving() end
    end)
    bar:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        SavePosition()
        ApplyPosition()
    end)
    Paint(bar, C.bg, C.line)

    -- Candado
    lockBtn = CreateFrame("Button", nil, bar)
    Paint(lockBtn, C.row, C.line)
    lockBtn.tex = lockBtn:CreateTexture(nil, "ARTWORK")
    lockBtn:SetScript("OnClick", function() ns:SetLocked(not ns.db.bar.locked) end)
    lockBtn.tipTitle = L["TIP_LOCK"]
    Hover(lockBtn)

    -- Marcas
    local marks = {}
    for i = 1, 8 do marks[#marks + 1] = MarkItem(i) end
    marks[#marks + 1] = MarkItem(0)
    sections[1] = { key = "showMarks", items = marks }

    -- Colores
    local colors = {}
    for i = 1, 5 do colors[#colors + 1] = ColorItem(i) end
    colors[#colors + 1] = ColorItem(0)
    sections[2] = { key = "showColors", items = colors }

    -- Acciones
    local pullBtn = ActionItem("Pull", MEDIA .. "Pull", "BTN_PULL", L["BTN_PULL"],
        function() return L["TIP_PULL"]:format(ns.db.count.seconds) end,
        function(_, button)
            if button == "RightButton" then ns:ToggleWindowTab(ns.TAB_COUNT) else ns:TogglePull() end
        end)
    pullItems[1] = pullBtn
    local actions = {
        ActionItem("Ready", MEDIA .. "Ready", "BTN_READY", L["BTN_READY"], L["TIP_READY"], function(_, button)
            if button == "RightButton" then ns:ToggleWindowTab(ns.TAB_GROUPS) else ns:ReadyCheck() end
        end),
        pullBtn,
        ActionItem("Groups", MEDIA .. "Groups", "BTN_GROUPS", L["BTN_GROUPS"], L["TIP_GROUPS"], function()
            ns:ToggleWindowTab(ns.TAB_GROUPS)
        end),
        ActionItem("Raid", MEDIA .. "Icon", "BTN_RAID", L["BTN_RAID"], L["TIP_RAID"], function() ns:ToggleRaidWindow() end),
    }
    sections[3] = { key = "showActions", items = actions }

    -- Líder
    local leader = {
        ActionItem("ML", MEDIA .. "Loot", "BTN_ML", L["BTN_ML"], L["TIP_ML"], function(_, button) ns:ToggleMasterLoot(button) end),
        ActionItem("MLPass", MEDIA .. "LootPass", "BTN_MLPASS", L["BTN_MLPASS"], L["TIP_MLPASS"],
            function(self) if passMenu and passMenu:IsShown() then passMenu:Hide() else ShowPassMenu(self) end end),
        ActionItem("Assist", MEDIA .. "AssistAdd", "BTN_ASSIST", L["BTN_ASSIST"], L["TIP_ASSIST"], function() ns:SetAssistAll(true) end),
        ActionItem("Unassist", MEDIA .. "AssistDel", "BTN_UNASSIST", L["BTN_UNASSIST"], L["TIP_UNASSIST"], function() ns:SetAssistAll(false) end),
    }
    for _, b in ipairs(leader) do b.leaderOnly = true end
    sections[4] = { key = "showLeader", items = leader, leader = true }

    -- Marcadores de suelo activos: se resaltan (si la API del cliente lo permite)
    if IsRaidMarkerActive then
        local acc = 0
        bar:SetScript("OnUpdate", function(_, e)
            acc = acc + e
            if acc < 0.5 then return end
            acc = 0
            for _, b in ipairs(colors) do
                if b.markerIndex then
                    local on = IsRaidMarkerActive(b.markerIndex)
                    b.activeBorder = on and UI.WORLD[b.markerIndex] or nil
                    if not b:IsMouseOver() then
                        local c = b.activeBorder or C.line
                        b:SetBackdropBorderColor(c[1], c[2], c[3], 1)
                    end
                end
            end
        end)
    end

    ns:ApplyBar()
end

------------------------------------------------------------------------
-- Distribución
------------------------------------------------------------------------
-- Todos los botones de texto miden lo mismo (el ancho elegido en la configuración)
local function ItemSize(b, d)
    local s = d.size
    if b.isLock then local h = math.max(s, 18); return h, h end   -- candado: cuadrado como los botones
    if not b.isAction then return s, s end
    local h = math.max(s, 18)
    if d.btnStyle == "icon" then return h, h end
    -- Icono y texto: el ancho lo decide el control "Ancho de los botones" (mínimo, el icono)
    if d.btnStyle == "both" then return math.max(h, d.btnWidth), h end
    return d.btnWidth, h
end

-- Con "Icono y texto" se usa el texto corto (Rdy, Aler., MD, +A...)
local function LabelOf(b)
    if ns.db.bar.btnStyle == "both" and b.shortText and b.shortText ~= "" then return b.shortText end
    return b.labelText
end

-- Aspecto interior de cada botón según su tipo y el estilo elegido
local function Decorate(b, d, w, h)
    local icon, label = b.icon, b.label
    icon:ClearAllPoints(); label:ClearAllPoints()
    if not b.isAction then
        local inset = b.kind == "color" and math.max(2, math.floor(h * 0.18)) or 2
        icon:SetPoint("TOPLEFT", b, "TOPLEFT", inset, -inset)
        icon:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -inset, inset)
        icon:Show(); label:Hide()
        return
    end
    local style = d.btnStyle
    local isz = h - 6
    b.iconOnly = (style == "icon")
    if style == "icon" then
        icon:SetPoint("CENTER", b, "CENTER", 0, 0)
        icon:SetWidth(isz); icon:SetHeight(isz)
        icon:Show(); label:Hide()
    elseif style == "both" then
        icon:SetWidth(isz); icon:SetHeight(isz)
        -- sitio para el texto; si no caben ni 2 letras, se deja solo el icono centrado
        local room = w - isz - 3 - 2 - 3
        local _, fsize = UI.Font()
        if room < fsize * 1.1 then
            icon:SetPoint("CENTER", b, "CENTER", 0, 0)
            icon:Show(); label:Hide()
            b.iconOnly = true
        else
            icon:SetPoint("LEFT", b, "LEFT", 3, 0)
            label:SetPoint("LEFT", icon, "RIGHT", 2, 0)
            label:SetPoint("RIGHT", b, "RIGHT", -3, 0)
            icon:Show(); label:Show()
            b.iconOnly = false
        end
    else
        label:SetPoint("LEFT", b, "LEFT", 3, 0)
        label:SetPoint("RIGHT", b, "RIGHT", -3, 0)
        icon:Hide(); label:Show()
    end
    label:SetText(LabelOf(b))
end

local function ApplyFont(b)
    if not b.label then return end
    local path, size = UI.Font()
    b.label:SetFont(path, size, "")
    b.count:SetFont(path, size + 4, "OUTLINE")
    if b.isAction then
        b.label:SetText(LabelOf(b))
        b.textW = b.label:GetStringWidth()
    end
end

local function ShouldShow()
    local d = ns.db.bar
    if not d.shown then return false end
    if d.onlyGroup and not ns.InGroup() then return false end
    return true
end

local function SectionVisible(sec, d)
    if not d[sec.key] then return false end
    if sec.leader and d.leaderHide and not ns.IsLeader() then return false end
    return true
end

local function Layout()
    local d = ns.db.bar
    local sp, pad = d.spacing, d.padding
    local lines = math.max(1, math.floor(d.lines))
    local horiz = d.orient ~= "V"
    local lockS = d.showLock and d.size or 0

    bar:SetScale(d.scale)
    bar:SetBackdropColor(C.bg[1], C.bg[2], C.bg[3], d.alpha)
    local bc = d.border and C.line or { 0, 0, 0, 0 }
    bar:SetBackdropBorderColor(bc[1], bc[2], bc[3], bc[4] or 1)

    -- Candado: arriba a la derecha, en la fila de las marcas, alineado con el borde derecho
    -- (sin columna propia). En vertical ocupa la primera fila, también a la derecha.
    local lockInRow = false
    lockBtn.isLock = true
    local firstRowRight            -- borde derecho de la primera fila (horizontal)
    local ox, oy = pad, -pad
    if lockS > 0 and not horiz then oy = -(pad + lockS + sp) end
    -- Texto más largo de todos los botones de acción (acciones y líder): mismo ancho para todos.
    -- Incluye el contador del pull ("Pull 25").
    local btnTextW = 0
    for i = 3, 4 do
        for _, b in ipairs(sections[i].items) do
            ApplyFont(b)
            if b.textW and b.textW > btnTextW then btnTextW = b.textW end
        end
    end
    if pullItems[1] and pullItems[1].textW then btnTextW = math.max(btnTextW, pullItems[1].textW + 18) end
    local cx, cy = ox, oy           -- cursor de la siguiente sección
    local maxW, maxH = 0, 0
    local any = false

    for _, sec in ipairs(sections) do
        local visible = SectionVisible(sec, d)
        if visible then
            local items = sec.items
            if lockInRow and sec == sections[3] then
                items = {}
                for i, b in ipairs(sec.items) do items[i] = b end
                items[#items + 1] = lockBtn
            end
            local n = #items
            local cols, rows
            if horiz then
                cols = math.ceil(n / lines); rows = math.min(lines, n)
            else
                rows = math.ceil(n / lines); cols = math.min(lines, n)
            end
            local function Cell(idx)
                if horiz then return idx % cols, math.floor(idx / cols) end
                return math.floor(idx / rows), idx % rows
            end
            -- ancho de cada columna y alto de cada fila (sin huecos por un texto largo)
            local colW, rowH = {}, {}
            for _, b in ipairs(items) do ApplyFont(b); b.secTextW = btnTextW end
            for k, b in ipairs(items) do
                local w, h = ItemSize(b, d)
                local c, r = Cell(k - 1)
                if w > (colW[c] or 0) then colW[c] = w end
                if h > (rowH[r] or 0) then rowH[r] = h end
            end
            local colX, rowY = {}, {}
            local acc = 0
            for c = 0, cols - 1 do colX[c] = acc; acc = acc + (colW[c] or 0) + sp end
            local sw = acc - sp
            acc = 0
            for r = 0, rows - 1 do rowY[r] = acc; acc = acc + (rowH[r] or 0) + sp end
            local sh = acc - sp
            -- en horizontal la primera fila ocupa todas las columnas de la primera sección
            if horiz and not firstRowRight then firstRowRight = cx + sw end
            for k, b in ipairs(items) do
                local c, r = Cell(k - 1)
                local w, h = ItemSize(b, d)
                if b.isAction and d.btnStyle ~= "icon" then w = colW[c] end   -- misma anchura en la columna
                b:SetWidth(w); b:SetHeight(h)
                b:ClearAllPoints()
                b:SetPoint("TOPLEFT", bar, "TOPLEFT", cx + colX[c], cy - rowY[r])
                if b.isLock then
                    b.tex:ClearAllPoints()
                    b.tex:SetPoint("TOPLEFT", b, "TOPLEFT", 3, -3)
                    b.tex:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -3, 3)
                else
                    Decorate(b, d, w, h)
                end
                b:Show()
            end
            if horiz then
                if cx + sw > maxW then maxW = cx + sw end
                cy = cy - sh - sp
                maxH = -cy - sp
            else
                if -cy + sh > maxH then maxH = -cy + sh end
                cx = cx + sw + sp
                maxW = cx - sp
            end
            any = true
        else
            for _, b in ipairs(sec.items) do b:Hide() end
        end
    end

    if not any then maxW, maxH = ox + 20, -oy + 20 end
    if lockS > 0 and not lockInRow then
        lockBtn:SetWidth(lockS); lockBtn:SetHeight(lockS)
        lockBtn.tex:ClearAllPoints()
        lockBtn.tex:SetPoint("TOPLEFT", lockBtn, "TOPLEFT", 3, -3)
        lockBtn.tex:SetPoint("BOTTOMRIGHT", lockBtn, "BOTTOMRIGHT", -3, 3)
        lockBtn:ClearAllPoints()
        if horiz then
            -- arriba a la derecha; si la primera fila llega hasta el borde, justo a su lado
            local x = math.max(maxW - lockS, (firstRowRight or pad) + sp)
            lockBtn:SetPoint("TOPLEFT", bar, "TOPLEFT", x, -pad)
            if x + lockS > maxW then maxW = x + lockS end
            if maxH < pad + lockS then maxH = pad + lockS end
        else
            -- primera fila, alineado a la derecha
            if maxW < pad + lockS then maxW = pad + lockS end
            lockBtn:SetPoint("TOPLEFT", bar, "TOPLEFT", maxW - lockS, -pad)
        end
        lockBtn:Show()
    elseif lockS == 0 then
        lockBtn:Hide()
    end
    bar:SetWidth(maxW + pad)
    bar:SetHeight(maxH + pad)

    ApplyPosition()
    if ShouldShow() then bar:Show() else bar:Hide() end
end

-- Estado que sí puede cambiar en combate (candado, botones de líder, segundos del pull)
local function RefreshStates()
    local d = ns.db.bar
    lockBtn.tex:SetTexture(MEDIA .. (d.locked and "Lock" or "Unlock"))
    lockBtn:SetAlpha(d.locked and 0.5 or 1)      -- cerrado: 50% menos visible
    local lead = ns.IsLeader()
    for _, b in ipairs(sections[4].items) do
        b:SetAlpha(lead and 1 or 0.4)
    end
    ns:OnPullChanged()
end

function ns:ApplyBar()
    if not bar then return end
    if InCombatLockdown() then
        ns.pendingLayout = true
    else
        ns.pendingLayout = false
        Layout()
    end
    RefreshStates()
end

function ns:SetLocked(v)
    ns.db.bar.locked = v and true or false
    ns:Print(v and L["LOCKED"] or L["UNLOCKED"])
    if bar then RefreshStates() end
    if ns.RefreshOptions then ns:RefreshOptions() end
end

function ns:ToggleBar()
    if InCombatLockdown() then ns:Print(L["COMBAT_LATER"]) end
    ns.db.bar.shown = not ns.db.bar.shown
    ns:ApplyBar()
    if ns.RefreshOptions then ns:RefreshOptions() end
end

function ns:CenterBar()
    local d = ns.db.bar
    d.point, d.relPoint, d.x, d.y = "CENTER", "CENTER", 0, 0
    d.abs = nil
    ns:ApplyBar()
end

-- Muestra los segundos restantes en el botón Pull
function ns:OnPullChanged()
    local rem = ns:PullRemaining()
    for _, b in ipairs(pullItems) do
        local style = ns.db.bar.btnStyle
        if rem then
            if style == "icon" or b.iconOnly then
                b.count:SetText(rem); b.count:Show(); b.icon:SetAlpha(0.35)
            else
                b.label:SetText(LabelOf(b) .. " " .. rem)
                b.count:Hide(); b.icon:SetAlpha(1)
            end
            b.activeBorder = C.warn
            if not b:IsMouseOver() then b:SetBackdropBorderColor(C.warn[1], C.warn[2], C.warn[3], 1) end
        else
            -- en reposo muestra la duración configurada: "Pull 25"
            b.label:SetText(LabelOf(b) .. " " .. math.floor(ns.db.count.seconds or 25))
            b.count:Hide(); b.icon:SetAlpha(1)
            b.activeBorder = nil
            if not b:IsMouseOver() then b:SetBackdropBorderColor(C.line[1], C.line[2], C.line[3], 1) end
        end
    end
end

------------------------------------------------------------------------
-- Comandos de la ventana
------------------------------------------------------------------------
ns.commands.bar = function() ns:ToggleBar() end
ns.commands.lock = function(args)
    local state = ns.ParseBool(args:match("^(%S+)"))
    if state == nil then state = not ns.db.bar.locked end
    ns:SetLocked(state)
end
ns.commands.unlock = function() ns:SetLocked(false) end
