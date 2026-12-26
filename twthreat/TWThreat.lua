-- TWThreat for the OctoWoW Forever client (70334): Turtle WoW's own threat meter, rewritten for the modern
-- client API with native-look frames. Same server protocol as TWThreat 1.3 by Xerron/Er (MarcelineVQ fork):
--   request:  addon message "TWT_UDTSv4" (or "TWT_UDTSv4_TM" in tank mode), text "limit=N", to PARTY/RAID,
--             while you target an elite / boss in combat; the server answers only to you.
--   reply:    addon prefix "TWT", "TWTv4=name:tank:threat:perc:melee;...[#TMTv1=creature:guid:name:perc;...]".
--             Replies over 255 bytes arrive as pieces ("\1" + part ... "\2" + last part), joined here.
--   peers:    "TWT" TWT_WHO / TWT_ME:<version> / TWTVersion:<version> (compatible with 1.12 TWThreat users).
local ADDON = ...
local VERSION = "1.3.0-forever3"
local PREFIX, UDTS = "TWT", "TWT_UDTSv4"
local AGGRO = "-Pull Aggro at-"

local defaults = {
    visible = true, locked = false, bars = 8, barHeight = 18, scale = 1, width = 260,
    showInCombat = true, hideOOC = false, oocAlpha = 1, combatAlpha = 1,
    colTPS = true, colThreat = true, colPerc = true, labelRow = true,
    aggroSound = true, fullScreenGlow = true, aggroThreshold = 85, glowThreshold = 80,
    targetPercent = true, targetGlow = true, tankMode = false, updateSpeed = 0.5,
}

local T = {threats = {}, history = {}, tank = {}, pieces = nil, lastWarn = 0, inCombat = false, targetName = ""}
TWThreatForever = T
local cfg

local function Print(msg) DEFAULT_CHAT_FRAME:AddMessage("|cffabd473TW|r|cff11cc11 Threatmeter|r: " .. msg) end
local function Channel() return IsInRaid() and "RAID" or (IsInGroup() and "PARTY" or nil) end
local function Send(prefix, text)
    local ch = Channel()
    if ch then C_ChatInfo.SendAddonMessage(prefix, text, ch) end
end
-- The client hides some values in combat: they can be displayed but not compared.
local function Secret(v) return issecretvalue and issecretvalue(v) end

local function ClassColor(name)
    local unit = name == UnitName("player") and "player" or nil
    if not unit then
        for i = 1, GetNumGroupMembers() do
            local u = IsInRaid() and ("raid" .. i) or (i < GetNumGroupMembers() and ("party" .. i) or "player")
            local n = UnitName(u)
            if not Secret(n) and n == name then unit = u; break end
        end
    end
    local _, class = unit and UnitClass(unit)
    local c = class and RAID_CLASS_COLORS[class]
    return c and c.r or 0.6, c and c.g or 0.6, c and c.b or 0.6
end
local function Short(n)
    if n >= 1000000 then return string.format("%.1fm", n / 1000000) end
    if n >= 10000 then return string.format("%.1fk", n / 1000) end
    return tostring(math.floor(n + 0.5))
end

-------------------------------------------------------------------------------- packets
local function TPS(name, threat)
    local h = T.history[name]
    local now = GetTime()
    if not h then h = {}; T.history[name] = h end
    h[#h + 1] = {now, threat}
    while #h > 1 and now - h[1][1] > 10 do table.remove(h, 1) end
    if #h < 2 then return 0 end
    local dt = h[#h][1] - h[1][1]
    return dt > 0 and math.max(0, (h[#h][2] - h[1][2]) / dt) or 0
end

local function HandleThreat(data)
    local rows = data:match("TWTv4=(.*)")
    if not rows then return end
    wipe(T.threats)
    local tankThreat, me, myMelee = 0, UnitName("player"), true
    for row in rows:gmatch("[^;]+") do
        local name, tank, threat, perc, melee = row:match("^([^:]+):([01]):(%-?%d+):([%d%.]+):([01])")
        if name then
            threat = tonumber(threat)
            T.threats[name] = {threat = threat, tank = tank == "1", perc = tonumber(perc), melee = melee == "1", tps = TPS(name, threat)}
            if tank == "1" then tankThreat = threat end
            if name == me then myMelee = melee == "1" end
        end
    end
    if not T.threats[me] then T.threats[me] = {threat = 0, tank = false, perc = 0, melee = myMelee, tps = 0} end
    local pull = math.max(1, tankThreat * (myMelee and 1.1 or 1.3))
    T.threats[AGGRO] = {threat = pull, perc = myMelee and 110 or 130, aggro = true, tps = 0}
    T.Update()
end

local function HandleTank(data)
    wipe(T.tank)
    local rows = data:match("TMTv1=(.*)")
    if not rows then return end
    for row in rows:gmatch("[^;]+") do
        local creature, guid, name, perc = row:match("^([^:]*):([^:]*):([^:]*):([%d%.]+)")
        if creature then T.tank[#T.tank + 1] = {creature = creature, guid = guid, name = name, perc = tonumber(perc)} end
    end
end

local function OnPacket(text)
    -- Gateway pieces: \1 = more follows, \2 = last piece.
    local mark = text:byte(1)
    if mark == 1 then T.pieces = (T.pieces or "") .. text:sub(2); return end
    if mark == 2 then text = (T.pieces or "") .. text:sub(2); T.pieces = nil end
    local threat, tank = text:match("^(.-)#(TMTv1=.*)$")
    if threat then HandleTank(tank); text = threat end
    if text:find("TWTv4=", 1, true) then HandleThreat(text) end
end

-------------------------------------------------------------------------------- UI
local main, rows, labels, tankFrame, glow, targetText = nil, {}, nil, nil, nil, nil

local function Save()
    local p, _, rp, x, y = main:GetPoint()
    cfg.point = {p, rp, x, y}; cfg.width = main:GetWidth()
end

local function Row(i)
    if rows[i] then return rows[i] end
    local r = CreateFrame("StatusBar", nil, main)
    r:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    r:SetMinMaxValues(0, 100); r:SetValue(0); r:Hide()
    r.bg = r:CreateTexture(nil, "BACKGROUND"); r.bg:SetAllPoints(); r.bg:SetColorTexture(0, 0, 0, 0.35)
    r.name = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); r.name:SetPoint("LEFT", 4, 0); r.name:SetJustifyH("LEFT")
    r.perc = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); r.perc:SetPoint("RIGHT", -4, 0); r.perc:SetWidth(44); r.perc:SetJustifyH("RIGHT")
    r.threat = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); r.threat:SetPoint("RIGHT", r.perc, "LEFT", -2, 0); r.threat:SetWidth(52); r.threat:SetJustifyH("RIGHT")
    r.tps = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); r.tps:SetPoint("RIGHT", r.threat, "LEFT", -2, 0); r.tps:SetWidth(44); r.tps:SetJustifyH("RIGHT")
    r.tankIcon = r:CreateTexture(nil, "OVERLAY"); r.tankIcon:SetSize(14, 14); r.tankIcon:SetPoint("RIGHT", r, "LEFT", -2, 0)
    r.tankIcon:SetAtlas("roleicon-tiny-tank")
    rows[i] = r
    return r
end

local function Layout()
    local h = cfg.barHeight
    local top = cfg.labelRow and 40 or 26
    for i = 1, cfg.bars do
        local r = Row(i)
        r:ClearAllPoints(); r:SetPoint("TOPLEFT", 18, -top - (i - 1) * (h + 1)); r:SetPoint("RIGHT", -6, 0); r:SetHeight(h)
        r.tps:SetShown(cfg.colTPS); r.threat:SetShown(cfg.colThreat); r.perc:SetShown(cfg.colPerc)
    end
    for i = cfg.bars + 1, #rows do rows[i]:Hide() end
    labels:SetShown(cfg.labelRow)
    main:SetHeight(top + cfg.bars * (h + 1) + 8)
    main:SetScale(cfg.scale)
    main:SetAlpha(T.inCombat and cfg.combatAlpha or cfg.oocAlpha)
end

function T.Update()
    if not main then return end
    local list = {}
    for name, d in pairs(T.threats) do list[#list + 1] = {name = name, d = d} end
    table.sort(list, function(a, b) return a.d.threat > b.d.threat end)
    local me = UnitName("player")
    local top = list[1] and list[1].d.threat or 1
    local mine = T.threats[me]
    for i = 1, cfg.bars do
        local r, e = Row(i), list[i]
        -- Keep your own row visible when you are below the shown rows.
        if i == cfg.bars and mine and e and e.name ~= me then
            local shown = false
            for j = 1, cfg.bars - 1 do if list[j] and list[j].name == me then shown = true end end
            if not shown then e = {name = me, d = mine} end
        end
        if e then
            local d = e.d
            local pct = top > 0 and d.threat / top * 100 or 0
            r:SetValue(math.min(100, d.aggro and 100 or pct))
            if d.aggro then r:SetStatusBarColor(0.9, 0.1, 0.1, 0.8)
            else local cr, cg, cb = ClassColor(e.name); r:SetStatusBarColor(cr, cg, cb, e.name == me and 1 or 0.85) end
            r.name:SetText((e.name == me and "|cffffffff> |r" or "") .. e.name)
            r.tps:SetText(d.aggro and "" or Short(d.tps or 0))
            r.threat:SetText(Short(d.threat))
            r.perc:SetText(d.aggro and "" or string.format("%d%%", d.perc or 0))
            r.tankIcon:SetShown(d.tank and true or false)
            r:Show()
        else r:Hide() end
    end
    -- warnings (not in tank mode)
    local perc = mine and mine.perc or 0
    if not cfg.tankMode and mine and not mine.tank then
        if cfg.aggroSound and perc >= cfg.aggroThreshold and GetTime() - T.lastWarn > 4 then
            T.lastWarn = GetTime(); PlaySound(SOUNDKIT.RAID_WARNING, "Master")
        end
        glow:SetShown(cfg.fullScreenGlow and perc >= cfg.glowThreshold)
        glow:SetAlpha(math.min(1, (perc - cfg.glowThreshold) / math.max(1, 100 - cfg.glowThreshold) * 0.8 + 0.2))
    else glow:Hide() end
    if targetText then
        if cfg.targetPercent and mine and UnitExists("target") then
            targetText:SetText(string.format("%d%%", perc)); targetText:GetParent():Show()
            local g = perc < 50 and 1 or math.max(0, 1 - (perc - 50) / 50)
            local rr = perc < 50 and perc / 50 or 1
            targetText:SetTextColor(rr, g, 0)
        else targetText:GetParent():Hide() end
    end
    -- tank mode window
    if tankFrame then
        tankFrame:SetShown(cfg.tankMode and #T.tank > 0)
        for i, line in ipairs(tankFrame.lines) do
            local t = T.tank[i]
            if t then line:SetText(string.format("%s  |cffffd100%s|r %d%%", t.creature, t.name, t.perc or 0)); line:Show() else line:Hide() end
        end
    end
end

local function Clear()
    wipe(T.threats); wipe(T.history); wipe(T.tank); T.pieces = nil
    if main then T.Update() end
    if glow then glow:Hide() end
end

local function Title(text)
    if not main then return end
    if not Secret(text) and (text == nil or text == "") then text = "TW Threatmeter" end
    main.title:SetText(text)
end

local function BuildTargetIndicator()
    if not TargetFrame or targetText then return end
    local f = CreateFrame("Frame", nil, TargetFrame)
    f:SetSize(52, 20); f:SetPoint("BOTTOM", TargetFrame, "TOP", -50, -22)
    f.bg = f:CreateTexture(nil, "BACKGROUND"); f.bg:SetAllPoints(); f.bg:SetColorTexture(0, 0, 0, 0.55)
    targetText = f:CreateFontString(nil, "OVERLAY", "GameFontNormal"); targetText:SetPoint("CENTER")
    f:Hide()
end

local function Build()
    main = CreateFrame("Frame", "TWThreatFrame", UIParent, "BackdropTemplate")
    main:SetBackdrop({bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 14, insets = {left = 3, right = 3, top = 3, bottom = 3}})
    main:SetBackdropColor(0, 0, 0, 0.75); main:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)
    main:SetSize(cfg.width, 200)
    if cfg.point then main:SetPoint(cfg.point[1], UIParent, cfg.point[2], cfg.point[3], cfg.point[4]) else main:SetPoint("RIGHT", -240, -60) end
    main:SetClampedToScreen(true); main:SetMovable(true); main:SetResizable(true); main:EnableMouse(true)
    if main.SetResizeBounds then main:SetResizeBounds(180, 60, 600, 800) end
    main:RegisterForDrag("LeftButton")
    main:SetScript("OnDragStart", function(self) if not cfg.locked then self:StartMoving() end end)
    main:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); Save() end)
    main.title = main:CreateFontString(nil, "OVERLAY", "GameFontNormal"); main.title:SetPoint("TOPLEFT", 10, -8); main.title:SetPoint("RIGHT", -60, 0)
    main.title:SetJustifyH("LEFT"); Title("")
    local close = CreateFrame("Button", nil, main, "UIPanelCloseButtonNoScripts")
    close:SetSize(22, 22); close:SetPoint("TOPRIGHT", -2, -2)
    close:SetScript("OnClick", function() cfg.visible = false; main:Hide() end)
    local cog = CreateFrame("Button", nil, main)
    cog:SetSize(16, 16); cog:SetPoint("RIGHT", close, "LEFT", -2, 0)
    cog:SetNormalTexture("Interface\\Buttons\\UI-OptionsButton"); cog:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
    cog:SetScript("OnClick", function() T.ToggleSettings() end)
    local lock = CreateFrame("Button", nil, main)
    lock:SetSize(16, 16); lock:SetPoint("RIGHT", cog, "LEFT", -3, 0)
    local function LockIcon() lock:SetNormalTexture(cfg.locked and "Interface\\PetBattles\\PetBattle-LockIcon" or "Interface\\Buttons\\LockButton-Unlocked-Up") end
    LockIcon()
    lock:SetScript("OnClick", function() cfg.locked = not cfg.locked; LockIcon() end)
    labels = CreateFrame("Frame", nil, main); labels:SetPoint("TOPLEFT", 18, -24); labels:SetPoint("RIGHT", -6, 0); labels:SetHeight(14)
    local ln = labels:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall"); ln:SetPoint("LEFT", 4, 0); ln:SetText("Name")
    local lp = labels:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall"); lp:SetPoint("RIGHT", -4, 0); lp:SetText("% Max")
    local lt = labels:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall"); lt:SetPoint("RIGHT", -50, 0); lt:SetText("Threat")
    local ls = labels:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall"); ls:SetPoint("RIGHT", -104, 0); ls:SetText("TPS")
    local grip = CreateFrame("Button", nil, main)
    grip:SetSize(14, 14); grip:SetPoint("BOTTOMRIGHT", -2, 2)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up"); grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:SetScript("OnMouseDown", function() if not cfg.locked then main:StartSizing("RIGHT") end end)
    grip:SetScript("OnMouseUp", function() main:StopMovingOrSizing(); Save(); Layout() end)

    glow = CreateFrame("Frame", nil, UIParent); glow:SetAllPoints(); glow:SetFrameStrata("BACKGROUND")
    local tex = glow:CreateTexture(nil, "BACKGROUND"); tex:SetAllPoints(); tex:SetTexture("Interface\\FullScreenTextures\\LowHealth")
    tex:SetBlendMode("ADD"); glow:Hide()

    tankFrame = CreateFrame("Frame", "TWThreatTankFrame", main, "BackdropTemplate")
    tankFrame:SetBackdrop(main:GetBackdrop()); tankFrame:SetBackdropColor(0, 0, 0, 0.75)
    tankFrame:SetSize(cfg.width, 92); tankFrame:SetPoint("BOTTOMLEFT", main, "TOPLEFT", 0, 2)
    local tt = tankFrame:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall"); tt:SetPoint("TOPLEFT", 8, -6); tt:SetText("Tank Mode: you are tanking / next on threat")
    tankFrame.lines = {}
    for i = 1, 5 do
        local l = tankFrame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall"); l:SetPoint("TOPLEFT", 10, -8 - i * 14); l:SetJustifyH("LEFT")
        tankFrame.lines[i] = l
    end
    tankFrame:Hide()
    BuildTargetIndicator()
    Layout()
    main:SetShown(cfg.visible and not cfg.hideOOC)
    main:SetAlpha(T.inCombat and cfg.combatAlpha or cfg.oocAlpha)
    T.Update()
end

-------------------------------------------------------------------------------- settings
local settings
function T.ToggleSettings()
    if not settings then
        settings = CreateFrame("Frame", "TWThreatSettings", UIParent, "ButtonFrameTemplate")
        settings:SetSize(360, 560); settings:SetPoint("CENTER"); settings:SetFrameStrata("HIGH")
        settings:SetMovable(true); settings:EnableMouse(true); settings:RegisterForDrag("LeftButton")
        settings:SetScript("OnDragStart", settings.StartMoving); settings:SetScript("OnDragStop", settings.StopMovingOrSizing)
        if ButtonFrameTemplate_HidePortrait then ButtonFrameTemplate_HidePortrait(settings) end
        if ButtonFrameTemplate_HideButtonBar then ButtonFrameTemplate_HideButtonBar(settings) end
        if settings.Inset then settings.Inset:Hide() end
        settings:SetTitle("TW Threatmeter " .. VERSION)
        tinsert(UISpecialFrames, "TWThreatSettings")
        local y = -32
        local function check(label, key)
            local c = CreateFrame("CheckButton", nil, settings, "UICheckButtonTemplate")
            c:SetSize(24, 24); c:SetPoint("TOPLEFT", 14, y); y = y - 24
            c.text:SetText(label); c.text:SetFontObject("GameFontHighlightSmall")
            c:SetChecked(cfg[key])
            c:SetScript("OnClick", function(self) cfg[key] = self:GetChecked(); Layout(); T.Update() end)
        end
        local function slider(label, key, lo, hi, step, fmt)
            y = y - 14
            local s = CreateFrame("Slider", nil, settings, "OptionsSliderTemplate")
            s:SetPoint("TOPLEFT", 22, y); s:SetWidth(300); s:SetMinMaxValues(lo, hi); s:SetValueStep(step); s:SetObeyStepOnDrag(true)
            s:SetValue(cfg[key])
            s.Text:SetText(string.format(fmt, label, cfg[key])); s.Low:SetText(lo); s.High:SetText(hi)
            s:SetScript("OnValueChanged", function(self, v) cfg[key] = v; self.Text:SetText(string.format(fmt, label, v)); Layout(); T.Update() end)
            y = y - 30
        end
        check("Show window when combat starts", "showInCombat")
        check("Hide window out of combat", "hideOOC")
        check("Label row (Name / TPS / Threat / % Max)", "labelRow")
        check("TPS column", "colTPS"); check("Threat column", "colThreat"); check("% Max column", "colPerc")
        check("Aggro warning sound", "aggroSound"); check("Full screen glow", "fullScreenGlow")
        check("Threat % on the target frame", "targetPercent")
        check("Tank mode (targets you tank + next on threat)", "tankMode")
        slider("Bars", "bars", 3, 20, 1, "%s: %d")
        slider("Bar height", "barHeight", 12, 30, 1, "%s: %d")
        slider("Scale", "scale", 0.5, 2, 0.05, "%s: %.2f")
        slider("Aggro warning at", "aggroThreshold", 50, 100, 1, "%s: %d%%")
        slider("Combat opacity", "combatAlpha", 0.5, 1, 0.05, "%s: %.2f")
        slider("Out of combat opacity", "oocAlpha", 0.5, 1, 0.05, "%s: %.2f")
    end
    settings:SetShown(not settings:IsShown())
end

-------------------------------------------------------------------------------- query loop
local function Interesting()
    if not Channel() or not UnitExists("target") or UnitIsDead("target") or UnitIsPlayer("target") then return false end
    local c = UnitClassification("target")
    if not Secret(c) and c ~= "elite" and c ~= "worldboss" and c ~= "rareelite" then return false end
    local fighting = UnitAffectingCombat("target")
    return Secret(fighting) or fighting
end

local elapsed = 0
local ticker = CreateFrame("Frame")
ticker:SetScript("OnUpdate", function(_, dt)
    elapsed = elapsed + dt
    if elapsed < (cfg and cfg.updateSpeed or 0.5) then return end
    elapsed = 0
    if not cfg or not Interesting() then return end
    Send(UDTS .. (cfg.tankMode and "_TM" or ""), "limit=" .. math.max(1, cfg.bars - 1))
end)

local function TargetChanged()
    Clear()
    if Interesting() then Title(UnitName("target")) else Title("") end
end

-------------------------------------------------------------------------------- events
local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("CHAT_MSG_ADDON")
ev:RegisterEvent("PLAYER_TARGET_CHANGED")
ev:RegisterEvent("PLAYER_REGEN_DISABLED")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:RegisterEvent("GROUP_ROSTER_UPDATE")
ev:SetScript("OnEvent", function(_, event, a1, a2, a3, a4)
    if event == "ADDON_LOADED" and a1 == ADDON then
        TWThreatDB = TWThreatDB or {}
        cfg = TWThreatDB
        for k, v in pairs(defaults) do if cfg[k] == nil then cfg[k] = v end end
        -- forever1 saved a hidden 0.6 out-of-combat opacity with no option; the original default is 1.
        if not cfg.alphaFixed then cfg.alphaFixed = true; if cfg.oocAlpha == 0.6 then cfg.oocAlpha = 1 end end
        C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
        Build()
    elseif not cfg then return
    elseif event == "CHAT_MSG_ADDON" and (Secret(a1) or Secret(a2)) then return
    elseif event == "CHAT_MSG_ADDON" and a1 == PREFIX then
        if a2:find("TWTv4=", 1, true) or a2:byte(1) == 1 or a2:byte(1) == 2 then OnPacket(a2)
        elseif a2 == "TWT_WHO" then Send(PREFIX, "TWT_ME:" .. VERSION)
        elseif a2:sub(1, 7) == "TWT_ME:" and T.who then T.who[#T.who + 1] = (a4 or "?") .. " " .. a2:sub(8)
        end
    elseif event == "PLAYER_TARGET_CHANGED" then TargetChanged()
    elseif event == "PLAYER_REGEN_DISABLED" then
        T.inCombat = true
        main:SetAlpha(cfg.combatAlpha)
        if cfg.showInCombat and cfg.visible and Channel() then main:Show() end
        TargetChanged()
    elseif event == "PLAYER_REGEN_ENABLED" then
        T.inCombat = false
        main:SetAlpha(cfg.oocAlpha)
        if cfg.hideOOC then main:Hide() end
        C_Timer.After(2, function() if not T.inCombat then Clear() end end)
    end
end)

SLASH_TWTHREAT1, SLASH_TWTHREAT2 = "/twt", "/twtshow"
SlashCmdList.TWTHREAT = function(msg)
    msg = (msg or ""):lower():match("^%s*(.-)%s*$")
    if msg == "" or msg == "show" then cfg.visible = true; main:Show()
    elseif msg == "hide" then cfg.visible = false; main:Hide()
    elseif msg == "toggle" then cfg.visible = not main:IsShown(); main:SetShown(cfg.visible)
    elseif msg == "tankmode" then cfg.tankMode = not cfg.tankMode; Print("tank mode " .. (cfg.tankMode and "on" or "off")); T.Update()
    elseif msg == "settings" or msg == "config" then T.ToggleSettings()
    elseif msg == "who" then
        T.who = {}; Send(PREFIX, "TWT_WHO")
        C_Timer.After(3, function() Print("versions: " .. (#T.who > 0 and table.concat(T.who, ", ") or "none")); T.who = nil end)
    elseif msg == "test" then
        OnPacket("TWTv4=" .. UnitName("player") .. ":0:900:75.0:1;Tankadin:1:1200:100.0:1;Healbot:0:400:30.0:0")
    else Print("/twt show | hide | toggle | tankmode | settings | who | test") end
end
