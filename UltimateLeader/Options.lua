--[[
    UltimateLeader: ventana de configuración, botón del minimapa y acceso desde
    Menú > Interfaz > AddOns.
      - Pestañas: General / Cuenta atrás / Grupos / Ventana / Minimapa / Ayuda
      - Cuadros explicativos en cada pestaña; todo se aplica al instante
        (la ventana flotante sirve de vista previa).
    Solo API de 5.4.8, sin librerías externas.
]]
local ADDON_NAME, ns = ...
local L = ns.L
local UI = ns.UI
local C, Paint, Text = UI.C, UI.Paint, UI.Text

local W, H = 600, 758
local CW = W - 40                     -- ancho útil de cada pestaña
local win, launcher, minimapBtn
local widgets, tabs, pages = {}, {}, {}
local sliderN = 0
local refreshing = false

local function Register(w) widgets[#widgets + 1] = w; return w end

local function Changed()
    ns:ApplyBar()
    ns:RefreshOptions()
end

local function Tooltip(frame, title, body)
    if not (title or body) then return end
    frame:HookScript("OnEnter", function(self) UI.Tip(self, title, body) end)
    frame:HookScript("OnLeave", function() GameTooltip:Hide() end)
end

------------------------------------------------------------------------
-- Controles
------------------------------------------------------------------------
local function Header(parent, text, y)
    local fs = Text(parent, text, 0, y, "GameFontNormal", C.accent[1], C.accent[2], C.accent[3], CW)
    local line = parent:CreateTexture(nil, "ARTWORK")
    line:SetTexture(C.line[1], C.line[2], C.line[3], 1)
    line:SetHeight(1)
    line:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, y - 17)
    line:SetPoint("TOPRIGHT", parent, "TOPLEFT", CW, y - 17)
    return fs
end

-- Cuadro explicativo: barra de color a la izquierda; su alto se ajusta al texto.
local function InfoBox(parent, x, y, w, text, title)
    local box = CreateFrame("Frame", nil, parent)
    box:SetWidth(w); box:SetHeight(40)
    box:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    Paint(box, C.panel, C.line)
    local bar = box:CreateTexture(nil, "ARTWORK")
    bar:SetWidth(3)
    bar:SetPoint("TOPLEFT", box, "TOPLEFT", 1, -1)
    bar:SetPoint("BOTTOMLEFT", box, "BOTTOMLEFT", 1, 1)
    bar:SetTexture(C.accent[1], C.accent[2], C.accent[3], 1)
    local top = -8
    if title then
        local t = Text(box, title, 12, -8, "GameFontNormal", C.accent[1], C.accent[2], C.accent[3])
        top = -26
    end
    local fs = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fs:SetPoint("TOPLEFT", box, "TOPLEFT", 12, top)
    fs:SetWidth(w - 22)
    fs:SetJustifyH("LEFT"); fs:SetJustifyV("TOP")
    if fs.SetSpacing then fs:SetSpacing(2) end
    fs:SetText(text)
    fs:SetTextColor(0.82, 0.84, 0.88)
    box.text = fs
    box.fit = function()
        box:SetHeight(math.floor(fs:GetStringHeight() + 0.5) - top + 9)
        return box:GetHeight()
    end
    box.fit()
    return box
end

-- Interruptor: punto verde + fondo verde cuando está activo.
local function Toggle(parent, label, x, y, w, get, set, tip)
    local b = CreateFrame("Button", nil, parent)
    b:SetWidth(w); b:SetHeight(22)
    b:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    Paint(b, C.off, C.line)
    local dot = b:CreateTexture(nil, "ARTWORK")
    dot:SetWidth(8); dot:SetHeight(8)
    dot:SetPoint("LEFT", b, "LEFT", 8, 0)
    local fs = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fs:SetPoint("LEFT", dot, "RIGHT", 8, 0)
    fs:SetPoint("RIGHT", b, "RIGHT", -6, 0)
    fs:SetJustifyH("LEFT")
    fs:SetText(label)
    b:SetScript("OnClick", function() set(not get()); Changed() end)
    b:SetScript("OnEnter", function(self) self:SetBackdropBorderColor(C.accent[1], C.accent[2], C.accent[3], 1) end)
    b:SetScript("OnLeave", function(self) self:SetBackdropBorderColor(C.line[1], C.line[2], C.line[3], 1) end)
    Tooltip(b, label, tip)
    b.refresh = function()
        local on = get()
        Paint(b, on and C.on or C.off, C.line)
        if on then dot:SetTexture(0.3, 1, 0.5, 1) else dot:SetTexture(0.4, 0.42, 0.46, 1) end
    end
    return Register(b)
end

local function NewButton(parent, label, x, y, w, h, onClick, tip)
    local b = CreateFrame("Button", nil, parent)
    b:SetWidth(w); b:SetHeight(h or 22)
    b:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    Paint(b, C.row, C.line)
    local fs = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fs:SetPoint("CENTER")
    fs:SetText(label)
    b.fs = fs
    b:SetScript("OnClick", onClick)
    b:SetScript("OnEnter", function(self) self:SetBackdropColor(unpack(C.rowHover)); self:SetBackdropBorderColor(unpack(C.accent)) end)
    b:SetScript("OnLeave", function(self) self:SetBackdropColor(unpack(C.row)); self:SetBackdropBorderColor(unpack(C.line)) end)
    Tooltip(b, label, tip)
    return b
end

local function Slider(parent, label, x, y, w, minV, maxV, step, get, set, fmt)
    sliderN = sliderN + 1
    local name = "UltimateLeaderSlider" .. sliderN
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetWidth(w); holder:SetHeight(40)
    holder:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    Text(holder, label, 0, 0, "GameFontHighlightSmall", 0.9, 0.9, 0.9)
    local val = holder:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    val:SetPoint("TOPRIGHT", holder, "TOPRIGHT", 0, 0)
    val:SetTextColor(C.accent[1], C.accent[2], C.accent[3])

    local s = CreateFrame("Slider", name, holder, "OptionsSliderTemplate")
    s:SetWidth(w); s:SetHeight(16)
    s:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, -16)
    s:SetMinMaxValues(minV, maxV)
    s:SetValueStep(step)
    if s.SetObeyStepOnDrag then s:SetObeyStepOnDrag(true) end
    local low, high, txt = _G[name .. "Low"], _G[name .. "High"], _G[name .. "Text"]
    if low then low:SetText("") end
    if high then high:SetText("") end
    if txt then txt:SetText("") end
    local function Fmt(v) return fmt and fmt(v) or tostring(v) end
    local function Round(v) return math.floor(v / step + 0.5) * step end
    s:SetScript("OnValueChanged", function(self, v)
        v = Round(v)
        val:SetText(Fmt(v))
        if refreshing then return end
        if v ~= get() then set(v); Changed() end
    end)
    s:EnableMouseWheel(true)
    s:SetScript("OnMouseWheel", function(self, delta)
        local v = ns.Clamp(Round(self:GetValue() + delta * step), minV, maxV)
        self:SetValue(v)
    end)
    holder.refresh = function()
        local v = get()
        s:SetValue(v)
        val:SetText(Fmt(Round(v)))
    end
    holder.slider = s
    return Register(holder)
end

-- Selector cíclico: [<] valor [>]
local function Cycle(parent, label, x, y, w, options, get, set)
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetWidth(w); holder:SetHeight(40)
    holder:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    Text(holder, label, 0, 0, "GameFontHighlightSmall", 0.9, 0.9, 0.9)
    local box = CreateFrame("Frame", nil, holder)
    box:SetWidth(w); box:SetHeight(22)
    box:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, -15)
    Paint(box, C.row, C.line)
    local fs = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fs:SetPoint("CENTER")
    local function Index()
        local cur = get()
        for i, o in ipairs(options) do if o[1] == cur then return i end end
        return 1
    end
    local function Step(d)
        local i = Index() + d
        if i < 1 then i = #options elseif i > #options then i = 1 end
        set(options[i][1]); Changed()
    end
    local function Arrow(txt, point, d)
        local a = CreateFrame("Button", nil, box)
        a:SetWidth(22); a:SetHeight(20)
        a:SetPoint(point, box, point, point == "LEFT" and 1 or -1, 0)
        local t = a:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        t:SetPoint("CENTER"); t:SetText(txt)
        a:SetScript("OnClick", function() Step(d) end)
        a:SetScript("OnEnter", function() t:SetTextColor(C.accent[1], C.accent[2], C.accent[3]) end)
        a:SetScript("OnLeave", function() t:SetTextColor(1, 0.82, 0) end)
    end
    Arrow("<", "LEFT", -1)
    Arrow(">", "RIGHT", 1)
    box:EnableMouse(true)
    box:SetScript("OnMouseDown", function(_, btn) Step(btn == "RightButton" and -1 or 1) end)
    holder.refresh = function() fs:SetText(options[Index()][2]) end
    return Register(holder)
end

-- Campo de texto de una línea; se guarda con Intro o al salir del cuadro
local function Edit(parent, label, x, y, w, get, set, maxLetters)
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetWidth(w); holder:SetHeight(40)
    holder:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    Text(holder, label, 0, 0, "GameFontHighlightSmall", 0.9, 0.9, 0.9)
    local bg = CreateFrame("Frame", nil, holder)
    bg:SetWidth(w); bg:SetHeight(22)
    bg:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, -15)
    Paint(bg, { 0, 0, 0, 0.6 }, C.line)
    bg:EnableMouse(true)
    local e = CreateFrame("EditBox", nil, bg)
    e:SetPoint("TOPLEFT", bg, "TOPLEFT", 6, -2)
    e:SetPoint("BOTTOMRIGHT", bg, "BOTTOMRIGHT", -6, 2)
    e:SetFontObject(GameFontHighlightSmall)
    e:SetAutoFocus(false)
    e:SetMaxLetters(maxLetters or 200)
    -- shown = último valor que se puso en el cuadro desde la base de datos.
    -- Si algo cambia el valor desde fuera (cargar un mensaje, Borrar...), el cuadro se
    -- actualiza aunque tenga el foco, y al salir de él ya no se vuelve a guardar el texto viejo.
    local shown
    local function Save(self)
        local t = self:GetText() or ""
        if t ~= shown and t ~= get() then set(t); shown = get(); Changed() end
    end
    bg:SetScript("OnMouseDown", function() e:SetFocus() end)
    e:SetScript("OnEnterPressed", function(self) Save(self); self:ClearFocus() end)
    e:SetScript("OnEscapePressed", function(self) self:SetText(get() or ""); self:ClearFocus() end)
    e:SetScript("OnEditFocusGained", function() bg:SetBackdropBorderColor(C.accent[1], C.accent[2], C.accent[3], 1) end)
    e:SetScript("OnEditFocusLost", function(self)
        bg:SetBackdropBorderColor(C.line[1], C.line[2], C.line[3], 1)
        Save(self)
    end)
    holder.refresh = function()
        local v = get() or ""
        local focused = e.HasFocus and e:HasFocus()
        if not focused or v ~= shown then
            e:SetText(v)
            shown = v
        end
    end
    holder.edit = e
    return Register(holder)
end

-- Desplegable de fuentes: lista propia con rueda del ratón; cada fuente se ve con su letra.
local fontPopup
local function FontDropdown(parent, label, x, y, w)
    local d = function() return ns.db.bar end
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetWidth(w); holder:SetHeight(40)
    holder:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    Text(holder, label, 0, 0, "GameFontHighlightSmall", 0.9, 0.9, 0.9)
    local box = CreateFrame("Button", nil, holder)
    box:SetWidth(w); box:SetHeight(22)
    box:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, -15)
    Paint(box, C.row, C.line)
    local fs = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fs:SetPoint("LEFT", box, "LEFT", 8, 0)
    fs:SetPoint("RIGHT", box, "RIGHT", -20, 0)
    fs:SetJustifyH("LEFT")
    local arrow = box:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    arrow:SetPoint("RIGHT", box, "RIGHT", -6, 0)
    arrow:SetText("v")
    box:SetScript("OnEnter", function(self) self:SetBackdropBorderColor(unpack(C.accent)) end)
    box:SetScript("OnLeave", function(self) self:SetBackdropBorderColor(unpack(C.line)) end)

    local ROWS, ROW_H = 14, 20
    local function Open()
        if not fontPopup then
            fontPopup = CreateFrame("Frame", "UltimateLeaderFontPopup", win)
            fontPopup:SetFrameStrata("FULLSCREEN_DIALOG")
            fontPopup:EnableMouse(true)
            fontPopup:EnableMouseWheel(true)
            Paint(fontPopup, C.bg, C.accent)
            fontPopup.rows = {}
            for i = 1, ROWS do
                local r = CreateFrame("Button", nil, fontPopup)
                r:SetHeight(ROW_H)
                r:SetPoint("TOPLEFT", fontPopup, "TOPLEFT", 3, -3 - (i - 1) * ROW_H)
                r:SetPoint("TOPRIGHT", fontPopup, "TOPRIGHT", -3, -3 - (i - 1) * ROW_H)
                Paint(r, C.bg, C.bg)
                r.fs = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
                r.fs:SetPoint("LEFT", r, "LEFT", 6, 0)
                r:SetScript("OnEnter", function(self) self:SetBackdropColor(unpack(C.rowHover)) end)
                r:SetScript("OnLeave", function(self) self:SetBackdropColor(unpack(C.bg)) end)
                r:SetScript("OnClick", function(self)
                    d().font, d().fontPath = self.fname, self.fpath
                    fontPopup:Hide()
                    Changed()
                end)
                fontPopup.rows[i] = r
            end
            fontPopup:SetScript("OnMouseWheel", function(self, delta)
                self.offset = ns.Clamp(self.offset - delta * 3, 0, math.max(0, #self.list - ROWS))
                self.fill()
            end)
            tinsert(UISpecialFrames, "UltimateLeaderFontPopup")
        end
        local list = { { L["FONT_DEFAULT"], "" } }
        for _, f in ipairs(UI.FontList()) do list[#list + 1] = f end
        fontPopup.list = list
        fontPopup.offset = 0
        for i, f in ipairs(list) do
            if f[1] == d().font then fontPopup.offset = ns.Clamp(i - 4, 0, math.max(0, #list - ROWS)) end
        end
        fontPopup.fill = function()
            local defPath = GameFontHighlightSmall:GetFont()
            for i, r in ipairs(fontPopup.rows) do
                local f = list[i + fontPopup.offset]
                if f then
                    r.fname = (f[2] == "") and "" or f[1]
                    r.fpath = f[2]
                    r.fs:SetFont(f[2] ~= "" and f[2] or defPath, 12, "")
                    r.fs:SetText(f[1])
                    local on = r.fname == (d().font or "")
                    r.fs:SetTextColor(on and C.accent[1] or 1, on and C.accent[2] or 1, on and C.accent[3] or 1)
                    r:Show()
                else
                    r:Hide()
                end
            end
        end
        fontPopup:SetWidth(w)
        fontPopup:SetHeight(6 + math.min(ROWS, #list) * ROW_H)
        fontPopup:ClearAllPoints()
        fontPopup:SetPoint("TOPLEFT", box, "BOTTOMLEFT", 0, -2)
        fontPopup.fill()
        fontPopup:Show()
    end
    box:SetScript("OnClick", function()
        if fontPopup and fontPopup:IsShown() then fontPopup:Hide() else Open() end
    end)
    holder.refresh = function()
        local name = d().font
        if not name or name == "" then name = L["FONT_DEFAULT"] end
        fs:SetFont(UI.Font())
        fs:SetText(name)
    end
    return Register(holder)
end

-- Campo numérico: se escribe el valor (Intro o salir del cuadro para guardar); se limita a [minV, maxV]
local function NumEdit(parent, label, x, y, w, minV, maxV, get, set, suffix)
    local h = Edit(parent, label .. (suffix and (" (" .. suffix .. ")") or ""), x, y, w,
        function() return tostring(get()) end,
        function(v)
            local n = tonumber(v)
            if not n then n = get() end
            set(math.floor(ns.Clamp(n, minV, maxV)))
        end, 4)
    if h.edit.SetNumeric then h.edit:SetNumeric(true) end
    h.edit:SetJustifyH("CENTER")
    return h
end

------------------------------------------------------------------------
-- Pestañas
------------------------------------------------------------------------
local function BuildGeneral(p)
    local db = function() return ns.db.bar end
    local y = 0
    Header(p, L["H_WINDOW"], y); y = y - 26
    local half = (CW - 10) / 2
    Toggle(p, L["OPT_SHOWBAR"], 0, y, half, function() return db().shown end, function(v) db().shown = v end)
    Toggle(p, L["OPT_LOCK"], half + 10, y, half, function() return db().locked end, function(v) db().locked = v end); y = y - 28
    Toggle(p, L["OPT_SHOWLOCK"], 0, y, half, function() return db().showLock end, function(v) db().showLock = v end)
    Toggle(p, L["OPT_ONLYGROUP"], half + 10, y, half, function() return db().onlyGroup end, function(v) db().onlyGroup = v end); y = y - 28
    Toggle(p, L["OPT_TIPS"], 0, y, half, function() return db().tips end, function(v) db().tips = v end); y = y - 40

    Header(p, L["H_SECTIONS"], y); y = y - 26
    Toggle(p, L["OPT_S_MARKS"], 0, y, half, function() return db().showMarks end, function(v) db().showMarks = v end)
    Toggle(p, L["OPT_S_COLORS"], half + 10, y, half, function() return db().showColors end, function(v) db().showColors = v end); y = y - 28
    Toggle(p, L["OPT_S_ACTIONS"], 0, y, half, function() return db().showActions end, function(v) db().showActions = v end)
    Toggle(p, L["OPT_S_LEADER"], half + 10, y, half, function() return db().showLeader end, function(v) db().showLeader = v end); y = y - 28
    Toggle(p, L["OPT_LEADHIDE"], 0, y, CW, function() return db().leaderHide end, function(v) db().leaderHide = v end); y = y - 36

    Cycle(p, L["OPT_LANG"], 0, y, half, { { "auto", L["LANG_auto"] }, { "es", L["LANG_es"] }, { "en", L["LANG_en"] } },
        function() return ns.db.lang end, function(v) ns.db.lang = v; ns:Print(L["LANG_RELOAD"]) end)
    NewButton(p, L["UI_RELOAD"], half + 10, y - 15, 160, 22, function() ReloadUI() end, L["LANG_RELOAD"]); y = y - 50

    InfoBox(p, 0, y, CW, L["INFO_GENERAL"])
end

local previewFS
local function PreviewText()
    local c = ns.db.count
    local n = math.floor(c.seconds)
    if n <= 0 then return c.nowMsg end
    local parts = { ns.Join(c.startMsg, n) }
    local ticks = {}
    for s = n - 1, 1, -1 do
        local t = ns.TickText(s)
        if t then ticks[#ticks + 1] = t end
    end
    if #ticks > 9 then
        for i = 1, 5 do parts[#parts + 1] = ticks[i] end
        parts[#parts + 1] = "..."
        for i = #ticks - 2, #ticks do parts[#parts + 1] = ticks[i] end
    else
        for _, t in ipairs(ticks) do parts[#parts + 1] = t end
    end
    parts[#parts + 1] = c.nowMsg
    return table.concat(parts, "  |cff666666>|r  ")
end

local function BuildCount(p)
    local db = function() return ns.db.count end
    local half = (CW - 20) / 2
    local y = 0
    Header(p, L["H_COUNT"], y); y = y - 28
    -- Duración: campo numérico (0 a 300 s)
    NumEdit(p, L["OPT_SECONDS"], 0, y, 160, 0, 300, function() return db().seconds end, function(v) db().seconds = v end, "0-300 s")
    y = y - 46
    -- "Avisar cada" y "cada segundo desde": campos numéricos
    local q = (half - 10) / 2
    NumEdit(p, L["OPT_STEP"], 0, y, q, 1, 60, function() return db().step end, function(v) db().step = v end, "s")
    NumEdit(p, L["OPT_EVERY"], q + 10, y, q, 0, 300, function() return db().everyFrom end, function(v) db().everyFrom = v end, "s")
    Toggle(p, L["OPT_DBMPULL"], half + 20, y - 15, half, function() return db().dbmPull end, function(v) db().dbmPull = v end,
        L["TIP_DBMPULL"]); y = y - 46

    Edit(p, L["OPT_STARTMSG"], 0, y, half, function() return db().startMsg end, function(v) db().startMsg = v end)
    Edit(p, L["OPT_TICKMSG"], half + 20, y, half, function() return db().tickMsg end, function(v) db().tickMsg = v end); y = y - 44
    Edit(p, L["OPT_NOWMSG"], 0, y, half, function() return db().nowMsg end, function(v) db().nowMsg = v end)
    Edit(p, L["OPT_CANCELMSG"], half + 20, y, half, function() return db().cancelMsg end, function(v) db().cancelMsg = v end); y = y - 46

    Cycle(p, L["OPT_CHANNEL"], 0, y, half, {
        { "auto", L["CH_auto"] }, { "rw", L["CH_rw"] }, { "raid", L["CH_raid"] }, { "local", L["CH_local"] },
    }, function() return db().channel end, function(v) db().channel = v end)
    local bw = (half - 20) / 3
    NewButton(p, L["UI_TEST"], half + 20, y - 15, bw, 22, function() ns:StartPull() end)
    NewButton(p, L["UI_STOP"], half + 20 + bw + 10, y - 15, bw, 22, function() ns:CancelPull() end)
    NewButton(p, L["UI_DEFAULTS"], half + 20 + 2 * (bw + 10), y - 15, bw, 22, function()
        local d, c = ns.defaults.count, ns.db.count
        c.startMsg, c.tickMsg, c.nowMsg, c.cancelMsg = d.startMsg, d.tickMsg, d.nowMsg, d.cancelMsg
        c.step, c.everyFrom = d.step, d.everyFrom
        Changed()
    end); y = y - 48

    -- ===== Descanso: barra de DBM (break) =====
    local bdb = function() return ns.db.brk end
    Header(p, L["H_BREAK"], y); y = y - 26
    local qb = { 3, 5, 10, 20, 30 }
    local qw = (CW - 4 * 6) / #qb
    for i, m in ipairs(qb) do
        NewButton(p, m .. " min", (i - 1) * (qw + 6), y, qw, 22, function() ns:StartBreak(m * 60) end,
            L["TIP_BREAKQ"]:format(m))
    end
    y = y - 30
    local third = (CW - 20) / 3
    NumEdit(p, L["OPT_BREAKSEC"], 0, y, 110, 1, 3600, function() return bdb().seconds end, function(v) bdb().seconds = v end, "s")
    NewButton(p, L["UI_BREAK"], 120, y - 15, 130, 22, function()
        for _, w in ipairs(widgets) do if w.edit and w.edit.HasFocus and w.edit:HasFocus() then w.edit:ClearFocus() end end
        ns:StartBreak()
    end)
    NewButton(p, L["UI_BREAKSTOP"], 258, y - 15, 130, 22, function() ns:CancelBreak() end)
    Toggle(p, L["OPT_BREAKWARN"], 396, y - 15, CW - 396, function() return bdb().warn end, function(v) bdb().warn = v end,
        L["TIP_BREAKWARN"]); y = y - 44
    Edit(p, L["OPT_BREAKMSG"], 0, y, half, function() return bdb().msg end, function(v) bdb().msg = v end)
    Edit(p, L["OPT_BREAKCANCEL"], half + 20, y, half, function() return bdb().cancelMsg end, function(v) bdb().cancelMsg = v end)
    y = y - 46

    local box = InfoBox(p, 0, y, CW, " ", L["PREVIEW"])
    previewFS = box.text
    previewFS:SetTextColor(1, 0.55, 0.25)
    local holder = Register(CreateFrame("Frame", nil, p))
    holder.refresh = function() previewFS:SetText(PreviewText()); box.fit() end
    holder.refresh()
    local info
    holder.refresh = function()
        previewFS:SetText(PreviewText())
        box.fit()
        if info then
            info:ClearAllPoints()
            info:SetPoint("TOPLEFT", box, "BOTTOMLEFT", 0, -10)
        end
    end
    info = InfoBox(p, 0, y - box:GetHeight() - 10, CW, L["INFO_COUNT"])
end

local function BuildGroups(p)
    local g = function() return ns.db.groups end
    local y = 0
    Header(p, L["H_GROUPS"], y); y = y - 26
    local bw = (CW - 7 * 6) / 8           -- grupos 1 a 8 en una fila
    for i = 1, 8 do
        Toggle(p, L["GROUP_N"]:format(i), (i - 1) * (bw + 6), y, bw,
            function() return g().sel[i] end, function(v) g().sel[i] = v end)
    end
    y = y - 28
    -- Enviar grupos: una alerta por grupo encendido ("Gp1: Ana, Pepito, ...")
    -- Enviar grupos · Stormlash (chamanes) · Skull Banner (guerreros), en orden alfabético
    local sw = (CW - 2 * 10) / 3
    NewButton(p, L["UI_SEND_GR"], 0, y, sw, 24, function() ns:SendGroupLists() end, L["TIP_SEND_GR"])
    NewButton(p, L["UI_SEND_SL"], sw + 10, y, sw, 24, function() ns:SendClassList("stormlash") end, L["TIP_SEND_SL"])
    NewButton(p, L["UI_SEND_SB"], 2 * (sw + 10), y, sw, 24, function() ns:SendClassList("banner") end, L["TIP_SEND_SB"])
    y = y - 34
    local src = Edit(p, L["OPT_GROUPTEXT"], 0, y, CW, function() return g().text end, function(v) g().text = ns.ApplyCase(v) end, 250); y = y - 44

    -- Guarda lo que haya en los cuadros aunque sigan con el foco
    local function Commit()
        for _, w in ipairs(widgets) do
            if w.edit and w.edit.HasFocus and w.edit:HasFocus() then w.edit:ClearFocus() end
        end
    end
    -- Fila: [Inglés] [Ruso] [Borrar traducción]  ·  selector de mayúsculas (etiqueta encima)
    local tw, cw2 = 90, 110
    NewButton(p, L["UI_TR_EN"], 0, y - 15, tw, 22, function() Commit(); ns:TranslateGroups("en") end)
    NewButton(p, L["UI_TR_RU"], tw + 8, y - 15, tw, 22, function() Commit(); ns:TranslateGroups("ru") end)
    NewButton(p, L["UI_TR_CLEAR"], 2 * (tw + 8), y - 15, cw2, 22, function() Commit(); g().trans = ""; Changed() end)
    NewButton(p, L["UI_CLEAR_BOTH"], 2 * (tw + 8) + cw2 + 8, y - 15, cw2, 22, function()
        Commit()
        g().text, g().trans = "", ""
        Changed()
    end, L["TIP_CLEAR_BOTH"])
    local cx = 2 * (tw + 8) + 2 * (cw2 + 8)
    Cycle(p, L["OPT_CASE"], cx, y, CW - cx, {
        { "sentence", L["CASE_sentence"] }, { "title", L["CASE_title"] },
        { "upper", L["CASE_upper"] }, { "lower", L["CASE_lower"] },
    }, function() return g().case end, function(v)
        g().case = v
        g().text = ns.ApplyCase(g().text, v)
        g().trans = ns.ApplyCase(g().trans, v)
    end)
    y = y - 43
    -- Estado de la traducción en su propia línea. No hay conexiones ni trabajo en segundo plano.
    local status = Register(CreateFrame("Frame", nil, p))
    status:SetWidth(CW); status:SetHeight(16)
    status:SetPoint("TOPLEFT", p, "TOPLEFT", 0, y)
    local sfs = status:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    sfs:SetPoint("LEFT", status, "LEFT", 2, 0)
    sfs:SetJustifyH("LEFT")
    status:SetWidth(270)
    status.refresh = function()
        local st
        if ns.RuEnAvailable() then st = L["RUEN_FOUND"]
        elseif ns.RuEnLoaded() then st = L["RUEN_OLD"]
        else st = L["RUEN_NONE"] end
        sfs:SetText(st)
    end
    Toggle(p, L["OPT_USERUEN"], 280, y + 3, CW - 280, function() return g().useRuEn end, function(v) g().useRuEn = v end,
        L["TIP_USERUEN"])
    y = y - 22

    local dst = Edit(p, L["OPT_TRANSTEXT"], 0, y, CW, function() return g().trans end, function(v) g().trans = ns.ApplyCase(v) end, 250)
    dst.edit:SetTextColor(1, 0.82, 0.3)
    y = y - 46
    -- Dos envíos separados: el texto (y los grupos encendidos) y, aparte, la traducción
    NewButton(p, L["UI_SEND"], 0, y, 200, 24, function() Commit(); ns:SendText() end, L["TIP_SEND"])
    NewButton(p, L["UI_SEND_TR"], 208, y, 200, 24, function() Commit(); ns:SendTranslation() end, L["TIP_SEND_TR"])
    y = y - 36

    -- Mensajes guardados: lista con selección, rueda para desplazar
    Header(p, L["H_PRESETS"], y)
    y = y - 22
    local ROWS, ROW_H = 5, 20
    local list = CreateFrame("Frame", nil, p)
    list:SetWidth(CW); list:SetHeight(ROWS * ROW_H + 4)
    list:SetPoint("TOPLEFT", p, "TOPLEFT", 0, y)
    Paint(list, { 0, 0, 0, 0.5 }, C.line)
    list:EnableMouseWheel(true)
    local sel, offset, rows = nil, 0, {}
    local function Fill()
        local presets = ns.db.presets
        offset = ns.Clamp(offset, 0, math.max(0, #presets - ROWS))
        for i, r in ipairs(rows) do
            local idx = i + offset
            local m = presets[idx]
            if m then
                r.idx = idx
                r.name:SetText(m.name or "")
                r.es:SetText(m.es ~= "" and m.es or "-")
                r.en:SetText(m.en ~= "" and m.en or "-")
                local on = idx == sel
                Paint(r, on and C.on or C.row, on and C.accent or C.row)
                r:Show()
            else
                r:Hide()
            end
        end
    end
    for i = 1, ROWS do
        local r = CreateFrame("Button", nil, list)
        r:SetHeight(ROW_H - 2)
        r:SetPoint("TOPLEFT", list, "TOPLEFT", 2, -2 - (i - 1) * ROW_H)
        r:SetPoint("TOPRIGHT", list, "TOPRIGHT", -2, -2 - (i - 1) * ROW_H)
        Paint(r, C.row, C.row)
        local NAME_W = 130
        local half = (CW - NAME_W - 30) / 2
        r.name = r:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        r.name:SetPoint("LEFT", r, "LEFT", 6, 0)
        r.name:SetWidth(NAME_W); r.name:SetHeight(ROW_H - 4)
        r.name:SetJustifyH("LEFT")
        r.name:SetTextColor(C.accent[1], C.accent[2], C.accent[3])
        r.es = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        r.es:SetPoint("LEFT", r.name, "RIGHT", 8, 0)
        r.es:SetWidth(half); r.es:SetHeight(ROW_H - 4)
        r.es:SetJustifyH("LEFT")
        r.en = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        r.en:SetPoint("LEFT", r.es, "RIGHT", 8, 0)
        r.en:SetWidth(half); r.en:SetHeight(ROW_H - 4)
        r.en:SetJustifyH("LEFT")
        r.en:SetTextColor(1, 0.82, 0.3)
        r:SetScript("OnClick", function(self)
            Commit()
            sel = self.idx
            ns:LoadPreset(self.idx)
            Changed()
        end)
        r:SetScript("OnEnter", function(self)
            local m = ns.db.presets[self.idx]
            if m then UI.Tip(self, m.name or "", (m.es or "") .. "\n\n|cffffd14d" .. (m.en or "") .. "|r") end
        end)
        r:SetScript("OnLeave", function() GameTooltip:Hide() end)
        rows[i] = r
    end
    list:SetScript("OnMouseWheel", function(_, delta) offset = offset - delta; Fill() end)
    local holder = Register(CreateFrame("Frame", nil, p))
    holder.refresh = Fill
    y = y - ROWS * ROW_H - 10


    local NW = 200
    Edit(p, L["OPT_PNAME"], 0, y, NW, function() return g().pname end, function(v) g().pname = v end, 40)
    local bx = NW + 10
    local bw3 = (CW - bx - 16) / 3
    NewButton(p, L["UI_PRESET_ADD"], bx, y - 15, bw3, 22, function()
        Commit()
        local i = ns:SavePreset()
        if i then sel = i; offset = math.max(0, i - ROWS) end
        Changed()
    end)
    NewButton(p, L["UI_PRESET_REN"], bx + bw3 + 8, y - 15, bw3, 22, function()
        Commit()
        if not sel then return ns:Print(L["PRESET_NOSEL"]) end
        ns:RenamePreset(sel, g().pname)
        Changed()
    end)
    NewButton(p, L["UI_PRESET_DEL"], bx + 2 * (bw3 + 8), y - 15, bw3, 22, function()
        if not sel then return ns:Print(L["PRESET_NOSEL"]) end
        ns:DeletePreset(sel); sel = nil
        Changed()
    end)
    y = y - 44
    Text(p, L["PRESET_HINT"], 0, y, "GameFontDisableSmall", nil, nil, nil, CW); y = y - 20
    InfoBox(p, 0, y, CW, L["INFO_GROUPS"])
end

local function BuildWindow(p)
    local db = function() return ns.db.bar end
    local half = (CW - 20) / 2
    local y = 0
    Header(p, L["H_LAYOUT"], y); y = y - 26
    Cycle(p, L["OPT_ORIENT"], 0, y, half, { { "H", L["OR_H"] }, { "V", L["OR_V"] } },
        function() return db().orient end, function(v) db().orient = v end)
    Cycle(p, L["OPT_BTNSTYLE"], half + 20, y, half, { { "text", L["BS_text"] }, { "icon", L["BS_icon"] }, { "both", L["BS_both"] } },
        function() return db().btnStyle end, function(v) db().btnStyle = v end); y = y - 46
    Slider(p, L["OPT_LINES"], 0, y, half, 1, 4, 1, function() return db().lines end, function(v) db().lines = v end)
    Slider(p, L["OPT_SIZE"], half + 20, y, half, 14, 48, 1, function() return db().size end, function(v) db().size = v end,
        function(v) return v .. " px" end); y = y - 46
    Slider(p, L["OPT_SPACING"], 0, y, half, 0, 16, 1, function() return db().spacing end, function(v) db().spacing = v end,
        function(v) return v .. " px" end)
    Slider(p, L["OPT_PADDING"], half + 20, y, half, 0, 16, 1, function() return db().padding end, function(v) db().padding = v end,
        function(v) return v .. " px" end); y = y - 46
    Slider(p, L["OPT_BTNWIDTH"], 0, y, half, 18, 120, 1, function() return db().btnWidth end, function(v) db().btnWidth = v end,
        function(v) return v .. " px" end)
    Slider(p, L["OPT_SCALE"], half + 20, y, half, 0.5, 2, 0.05, function() return db().scale end, function(v) db().scale = v end,
        function(v) return math.floor(v * 100 + 0.5) .. "%" end); y = y - 46
    Slider(p, L["OPT_ALPHA"], 0, y, half, 0, 1, 0.05, function() return db().alpha end, function(v) db().alpha = v end,
        function(v) return math.floor(v * 100 + 0.5) .. "%" end)
    Toggle(p, L["OPT_BORDER"], half + 20, y - 12, (half - 10) / 2, function() return db().border end, function(v) db().border = v end)
    NewButton(p, L["UI_CENTER"], half + 20 + (half - 10) / 2 + 10, y - 12, (half - 10) / 2, 22, function() ns:CenterBar() end); y = y - 46
    FontDropdown(p, L["OPT_FONT"], 0, y, half)
    Slider(p, L["OPT_FONTSIZE"], half + 20, y, half, 8, 20, 1, function() return db().fontSize end, function(v) db().fontSize = v end,
        function(v) return v .. " pt" end); y = y - 50
    InfoBox(p, 0, y, CW, L["INFO_LAYOUT"])
end

local function BuildMinimap(p)
    local mm = function() return ns.db.minimap end
    local half = (CW - 10) / 2
    local y = 0
    Header(p, L["H_MINIMAP"], y); y = y - 26
    Toggle(p, L["OPT_MM_SHOW"], 0, y, half, function() return not mm().hide end, function(v) mm().hide = not v end)
    Toggle(p, L["OPT_MM_LOCK"], half + 10, y, half, function() return mm().lock end, function(v) mm().lock = v end); y = y - 30
    NewButton(p, L["UI_MM_RESET"], 0, y, 160, 22, function() ns.commands.minimap("reset") end); y = y - 36
    InfoBox(p, 0, y, CW, L["INFO_MINIMAP"])
end

local function BuildHelp(p)
    local a = InfoBox(p, 0, 0, CW, L["HELP_HOWTO"], L["H_HOWTO"])
    InfoBox(p, 0, -a:GetHeight() - 10, CW, L["HELP_TEXT"], L["H_HELP"])
end

------------------------------------------------------------------------
-- Ventana
------------------------------------------------------------------------
local function SelectTab(i)
    for k, t in ipairs(tabs) do
        local on = k == i
        Paint(t, on and C.panel or C.row, on and C.accent or C.line)
        t.fs:SetTextColor(on and 1 or 0.75, on and 1 or 0.77, on and 1 or 0.82)
        if on then pages[k]:Show() else pages[k]:Hide() end
    end
    win.tab = i
end

local function BuildWindowFrame()
    win = CreateFrame("Frame", "UltimateLeaderOptions", UIParent)
    win:SetWidth(W); win:SetHeight(H)
    win:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    win:SetFrameStrata("HIGH")
    win:SetToplevel(true)
    win:SetClampedToScreen(true)
    win:EnableMouse(true)
    win:SetMovable(true)
    win:RegisterForDrag("LeftButton")
    win:SetScript("OnDragStart", function(self) self:StartMoving() end)
    win:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    Paint(win, C.bg, C.line)
    win:Hide()
    tinsert(UISpecialFrames, "UltimateLeaderOptions")

    local icon = win:CreateTexture(nil, "ARTWORK")
    icon:SetWidth(26); icon:SetHeight(26)
    icon:SetPoint("TOPLEFT", win, "TOPLEFT", 14, -10)
    icon:SetTexture(ns.MEDIA .. "Icon")
    local title = Text(win, L["UI_TITLE"], 46, -12, "GameFontNormalLarge", C.accent[1], C.accent[2], C.accent[3])
    Text(win, "v" .. ns.VERSION, 46, -29, "GameFontDisableSmall")

    local close = CreateFrame("Button", nil, win, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", win, "TOPRIGHT", -2, -2)

    -- Pestañas
    local names = { L["TAB_GENERAL"], L["TAB_COUNT"], L["TAB_GROUPS"], L["TAB_WINDOW"], L["TAB_MINIMAP"], L["TAB_HELP"] }
    local builders = { BuildGeneral, BuildCount, BuildGroups, BuildWindow, BuildMinimap, BuildHelp }
    local tw = (W - 40 - 4 * (#names - 1)) / #names
    for i, n in ipairs(names) do
        local t = CreateFrame("Button", nil, win)
        t:SetWidth(tw); t:SetHeight(24)
        t:SetPoint("TOPLEFT", win, "TOPLEFT", 20 + (i - 1) * (tw + 4), -48)
        t.fs = t:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        t.fs:SetPoint("CENTER")
        t.fs:SetText(n)
        t:SetScript("OnClick", function() SelectTab(i) end)
        tabs[i] = t
        local page = CreateFrame("Frame", nil, win)
        page:SetWidth(CW); page:SetHeight(H - 130)
        page:SetPoint("TOPLEFT", win, "TOPLEFT", 20, -86)
        pages[i] = page
        builders[i](page)
    end

    -- Pie
    local line = win:CreateTexture(nil, "ARTWORK")
    line:SetTexture(C.line[1], C.line[2], C.line[3], 1)
    line:SetHeight(1)
    line:SetPoint("BOTTOMLEFT", win, "BOTTOMLEFT", 12, 38)
    line:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -12, 38)
    local author = win:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    author:SetPoint("BOTTOMLEFT", win, "BOTTOMLEFT", 16, 16)
    author:SetText(L["AUTHOR"])
    local closeB = NewButton(win, L["UI_CLOSE"], 0, 0, 90, 22, function() win:Hide() end)
    closeB:ClearAllPoints()
    closeB:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -14, 10)
    local resetB = NewButton(win, L["UI_RESET"], 0, 0, 120, 22, function() ns.commands.reset() end)
    resetB:ClearAllPoints()
    resetB:SetPoint("RIGHT", closeB, "LEFT", -8, 0)

    win:SetScript("OnShow", function() ns:RefreshOptions() end)
    win:SetScript("OnHide", function() if fontPopup then fontPopup:Hide() end end)
    SelectTab(1)
end

------------------------------------------------------------------------
-- Botón del minimapa
------------------------------------------------------------------------
local function PlaceMinimap()
    local a = math.rad(ns.db.minimap.angle or 205)
    minimapBtn:ClearAllPoints()
    minimapBtn:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * 80, math.sin(a) * 80)
end

local function BuildMinimapButton()
    local b = CreateFrame("Button", "UltimateLeaderMinimapButton", Minimap)
    minimapBtn = b
    b:SetWidth(31); b:SetHeight(31)
    b:SetFrameStrata("MEDIUM")
    b:SetFrameLevel(8)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:RegisterForDrag("LeftButton")
    b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    local bg = b:CreateTexture(nil, "BACKGROUND")
    bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    bg:SetWidth(20); bg:SetHeight(20)
    bg:SetPoint("TOPLEFT", b, "TOPLEFT", 7, -5)
    local icon = b:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(ns.MEDIA .. "Icon")
    icon:SetWidth(20); icon:SetHeight(20)
    icon:SetPoint("TOPLEFT", b, "TOPLEFT", 6, -5)
    b.icon = icon
    local border = b:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetWidth(53); border:SetHeight(53)
    border:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)

    b:SetScript("OnClick", function(_, button)
        if button == "RightButton" then ns:ToggleBar() else ns:ToggleWindow() end
    end)
    b:SetScript("OnDragStart", function(self)
        if ns.db.minimap.lock then return end
        self:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local px, py = GetCursorPosition()
            local s = Minimap:GetEffectiveScale()
            px, py = px / s, py / s
            ns.db.minimap.angle = math.deg(math.atan2(py - my, px - mx))
            PlaceMinimap()
        end)
    end)
    b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine("UltimateLeader", C.accent[1], C.accent[2], C.accent[3])
        GameTooltip:AddLine(L["MM_TIP_L"], 1, 1, 1)
        GameTooltip:AddLine(L["MM_TIP_R"], 1, 1, 1)
        if not ns.db.minimap.lock then GameTooltip:AddLine(L["MM_TIP_D"], 0.7, 0.7, 0.7) end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

local function RefreshMinimapButton()
    if not minimapBtn then return end
    PlaceMinimap()
    if ns.db.minimap.hide then minimapBtn:Hide() else minimapBtn:Show() end
end

------------------------------------------------------------------------
-- Acceso desde Menú > Interfaz > AddOns
------------------------------------------------------------------------
local function BuildLauncher()
    if not InterfaceOptions_AddCategory then return end
    launcher = CreateFrame("Frame", nil, InterfaceOptionsFramePanelContainer or UIParent)
    launcher.name = "UltimateLeader"
    Text(launcher, "UltimateLeader v" .. ns.VERSION, 16, -16, "GameFontNormalLarge")
    Text(launcher, L["LAUNCHER_TEXT"], 16, -44, "GameFontHighlightSmall")
    Text(launcher, L["AUTHOR"], 16, -62, "GameFontDisableSmall")
    Text(launcher, L["CREDITS"], 16, -124, "GameFontDisableSmall", nil, nil, nil, 560)   -- v1.0.3.3
    local b = NewButton(launcher, L["LAUNCHER_BTN"], 16, -86, 180, 24, function()
        if InterfaceOptionsFrame then InterfaceOptionsFrame:Hide() end
        if GameMenuFrame then GameMenuFrame:Hide() end
        ns:ShowWindow()
    end)
    InterfaceOptions_AddCategory(launcher)
end

------------------------------------------------------------------------
-- API
------------------------------------------------------------------------
function ns:RefreshOptions()
    if win and win:IsShown() then
        refreshing = true
        for _, w in ipairs(widgets) do
            if w.refresh then ns:SafeCall("Opciones", w.refresh) end
        end
        refreshing = false
    end
    RefreshMinimapButton()
end

ns.TAB_COUNT  = 2
ns.TAB_GROUPS = 3
function ns:ShowWindow(tab)
    if not win then return end
    win:Show(); win:Raise()
    if tab then SelectTab(tab) end
end

-- Abre la ventana en una pestaña; si ya está abierta en esa pestaña, la cierra
function ns:ToggleWindowTab(tab)
    if not win then return end
    if win:IsShown() and win.tab == tab then win:Hide() else ns:ShowWindow(tab) end
end

function ns:ToggleWindow()
    if not win then return end
    if win:IsShown() then win:Hide() else win:Show(); win:Raise() end
end

function ns:BuildOptions()
    if win then return end
    ns:SafeCall("Ventana de opciones", BuildWindowFrame)
    ns:SafeCall("Minimapa", BuildMinimapButton)
    ns:SafeCall("Interfaz", BuildLauncher)
    ns:RefreshOptions()
end

------------------------------------------------------------------------
-- Comandos
------------------------------------------------------------------------
local commands = ns.commands
function commands.ui() ns:ToggleWindow() end
commands.config = commands.ui
commands.options = commands.ui

function commands.minimap(args)
    local first = (args or ""):match("^(%S+)")
    if first and first:lower() == "reset" then
        ns.db.minimap.angle = ns.defaults.minimap.angle
        ns.db.minimap.hide = false
        ns:RefreshOptions()
        ns:Print(L["MINIMAP_RESET"])
        return
    end
    local state = ns.ParseBool(first)
    if state == nil then state = ns.db.minimap.hide end
    ns.db.minimap.hide = not state
    ns:RefreshOptions()
end
