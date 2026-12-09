local _, ns = ...
---@class ExalityFrames
local EXFrames = ns.EXFrames

---@class ExalityFramesColorPicker
local colorPicker = EXFrames:GetFrame('color-picker')

colorPicker.pool = {}

colorPicker.Init = function(self)
    self.pool = CreateFramePool('Button', UIParent)
end

local MAX_RECENT_COLORS = 10
local RECENT_STORE_KEY = 'exalityFramesRecentColors'
local sessionRecentColors = {}
local colorClipboard = nil

local function RecentColors()
    local store = EXFrames.persistentStore
    if type(store) == 'function' then
        store = store()
    end
    if type(store) ~= 'table' then
        return sessionRecentColors
    end
    local list = store[RECENT_STORE_KEY]
    if type(list) ~= 'table' then
        list = {}
        store[RECENT_STORE_KEY] = list
    end
    return list
end

local function Clamp01(value)
    if value < 0 then
        return 0
    end
    if value > 1 then
        return 1
    end
    return value
end

local function NormalizeHueFromRGB(h)
    if not h then
        return 0
    end
    if h > 1 then
        return Clamp01(h / 360)
    end
    return Clamp01(h)
end

local function HueToColorUtilRange(h)
    return Clamp01(h) * 360
end

local function CopyColor(color)
    return {
        r = Clamp01(color.r or color[1] or 1),
        g = Clamp01(color.g or color[2] or 1),
        b = Clamp01(color.b or color[3] or 1),
        a = Clamp01(color.a or color[4] or 1),
    }
end

local function ColorEquals(a, b)
    if (not a) or (not b) then
        return false
    end
    return math.abs((a.r or 0) - (b.r or 0)) < 0.001 and
        math.abs((a.g or 0) - (b.g or 0)) < 0.001 and
        math.abs((a.b or 0) - (b.b or 0)) < 0.001 and
        math.abs((a.a or 0) - (b.a or 0)) < 0.001
end

local function ColorToHex(color, includeAlpha)
    local r = math.floor(Clamp01(color.r or 1) * 255 + 0.5)
    local g = math.floor(Clamp01(color.g or 1) * 255 + 0.5)
    local b = math.floor(Clamp01(color.b or 1) * 255 + 0.5)
    local a = math.floor(Clamp01(color.a or 1) * 255 + 0.5)
    if includeAlpha then
        return string.format("#%02X%02X%02X%02X", r, g, b, a)
    end
    return string.format("#%02X%02X%02X", r, g, b)
end

local function ParseHex(input)
    if type(input) ~= "string" then
        return nil
    end

    local hex = input:gsub("#", ""):gsub("[^%x]", ""):upper()
    if #hex == 6 then
        local r = tonumber(hex:sub(1, 2), 16) / 255
        local g = tonumber(hex:sub(3, 4), 16) / 255
        local b = tonumber(hex:sub(5, 6), 16) / 255
        return { r = r, g = g, b = b }
    end
    if #hex == 8 then
        local r = tonumber(hex:sub(1, 2), 16) / 255
        local g = tonumber(hex:sub(3, 4), 16) / 255
        local b = tonumber(hex:sub(5, 6), 16) / 255
        local a = tonumber(hex:sub(7, 8), 16) / 255
        return { r = r, g = g, b = b, a = a }, true
    end
    return nil
end

local function AddRecentColor(color)
    local recentColors = RecentColors()
    local nextColor = CopyColor(color)
    for i = #recentColors, 1, -1 do
        if ColorEquals(recentColors[i], nextColor) then
            table.remove(recentColors, i)
        end
    end
    table.insert(recentColors, 1, nextColor)
    while #recentColors > MAX_RECENT_COLORS do
        table.remove(recentColors)
    end
end

local function ApplyGradient(tex, orientation, startColor, endColor)
    if tex.SetGradient then
        tex:SetGradient(orientation, startColor, endColor)
    else
        tex:SetColorTexture(startColor:GetRGBA())
    end
end

local function CreatePickerButton(parent, text, width, height, colors)
    local btn = EXFrames:GetFrame('simple-button'):Create(parent)
    btn:SetOptionData({
        label = text,
        color = colors and colors.color,
        borderColor = colors and colors.borderColor,
        hoverBg = colors and colors.hoverBg,
        hoverBorderColor = colors and colors.hoverBorderColor,
    })
    btn:SetSize(width, height)
    return btn
end

local PAD = 8
local SV_SIZE = 200
local BAR_WIDTH = 24
local BAR_GAP = 6
local COLUMN_GAP = 8
local CURRENT_SIZE = 40
local PREV_SIZE = 28
local RECENT_SIZE = 12
local RECENT_GAP = 3
local RECENT_COLUMNS = 5
local SWATCH_GAP = 6
local COLUMN_WIDTH = CURRENT_SIZE + SWATCH_GAP + PREV_SIZE + SWATCH_GAP +
    RECENT_COLUMNS * RECENT_SIZE + (RECENT_COLUMNS - 1) * RECENT_GAP
local ROW_HEIGHT = 16
local ROW_GAP = 3
local LABEL_WIDTH = 12
local BUTTON_HEIGHT = 20
local ICON_SIZE = 18
local CHECKER_TILE = 8

local function CreateChannelInput(parent, labelText)
    local container = CreateFrame("Frame", nil, parent)
    container:SetSize(COLUMN_WIDTH, ROW_HEIGHT)

    local label = container:CreateFontString(nil, "OVERLAY")
    label:SetFont(EXFrames.assets.font.default(), 10, "OUTLINE")
    label:SetPoint("LEFT")
    label:SetWidth(LABEL_WIDTH)
    label:SetJustifyH("LEFT")
    label:SetTextColor(unpack(EXFrames.Theme.textMuted))
    label:SetText(labelText)

    local box = CreateFrame("Frame", nil, container)
    box:SetPoint("TOPLEFT", LABEL_WIDTH, 0)
    box:SetPoint("BOTTOMRIGHT")

    local bg = box:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetTexture(EXFrames.assets.textures.generic.bg3)
    bg:SetTextureSliceMargins(3, 3, 3, 3)
    bg:SetTextureSliceMode(Enum.UITextureSliceMode.Stretched)
    bg:SetVertexColor(unpack(EXFrames.Theme.backgroundLight))

    local input = CreateFrame("EditBox", nil, box)
    input:SetAutoFocus(false)
    input:SetAllPoints()
    input:SetFont(EXFrames.assets.font.default(), 10, "OUTLINE")
    input:SetTextInsets(5, 5, 0, 0)

    container.label = label
    container.input = input
    return container
end

local function AddCheckerBackground(parent, width, height)
    -- Inset so it can't bleed through the color's anti-aliased edge
    local checker = parent:CreateTexture(nil, "BACKGROUND")
    checker:SetPoint("TOPLEFT", 1, -1)
    checker:SetPoint("BOTTOMRIGHT", -1, 1)
    checker:SetTexture(EXFrames.assets.textures.input.colorPicker.alphaChecker, "REPEAT", "REPEAT")
    checker:SetHorizTile(true)
    checker:SetVertTile(true)
    checker:SetTexCoord(0, (width - 2) / CHECKER_TILE, 0, (height - 2) / CHECKER_TILE)
    return checker
end

local function CreateSwatch(parent, frameType, size, small)
    local swatch = CreateFrame(frameType, nil, parent)
    swatch:SetSize(size, size)
    local checker = AddCheckerBackground(swatch, size, size)
    local tex = swatch:CreateTexture(nil, "ARTWORK")
    tex:SetAllPoints()
    tex:SetTexture(EXFrames.assets.textures.solidWhite)
    if small then
        EXFrames:AddSmallRoundedMask(swatch, checker, tex)
    else
        EXFrames:AddRoundedMask(swatch, checker, tex)
    end
    swatch.tex = tex
    return swatch
end

local function CreateIconButton(parent, texture)
    local btn = CreateFrame("Button", nil, parent)
    btn:SetSize(ICON_SIZE, ICON_SIZE)
    local icon = btn:CreateTexture(nil, "OVERLAY")
    icon:SetAllPoints()
    icon:SetTexture(texture)
    return btn
end

local function ConfigureFrame(f)
    EXFrames.utils.addObserver(f)
    f:SetHeight(20)
    f.color = { r = 1, g = 1, b = 1, a = 1 }
    f.hsv = { h = 0, s = 0, v = 1 }
    f.hasOpacity = true

    local BOX_SIZE = 20
    local cb = EXFrames.assets.textures.input.checkbox
    local pickerAssets = EXFrames.assets.textures.input.colorPicker

    local colorBoxContainer = CreateFrame('Frame', nil, f)
    colorBoxContainer:SetSize(BOX_SIZE, BOX_SIZE)
    colorBoxContainer:SetPoint('LEFT')

    local colorBoxChecker = colorBoxContainer:CreateTexture(nil, 'BACKGROUND')
    colorBoxChecker:SetAllPoints()
    colorBoxChecker:SetTexture(pickerAssets.alphaChecker, 'REPEAT', 'REPEAT')
    colorBoxChecker:SetHorizTile(true)
    colorBoxChecker:SetVertTile(true)
    colorBoxChecker:SetTexCoord(0, BOX_SIZE / CHECKER_TILE, 0, BOX_SIZE / CHECKER_TILE)
    local checkerMask = colorBoxContainer:CreateMaskTexture()
    checkerMask:SetAllPoints(colorBoxChecker)
    checkerMask:SetTexture(cb.bg, 'CLAMPTOBLACKADDITIVE', 'CLAMPTOBLACKADDITIVE')
    colorBoxChecker:AddMaskTexture(checkerMask)
    colorBoxChecker:Hide()
    f.colorBoxChecker = colorBoxChecker

    local colorBox = colorBoxContainer:CreateTexture(nil, 'ARTWORK')
    colorBox:SetAllPoints()
    colorBox:SetTexture(cb.bg)
    colorBox:SetVertexColor(1, 1, 1, 1)
    f.colorBox = colorBox

    local colorBoxBorder = colorBoxContainer:CreateTexture(nil, 'OVERLAY')
    colorBoxBorder:SetAllPoints()
    colorBoxBorder:SetTexture(cb.border)
    colorBoxBorder:SetVertexColor(unpack(EXFrames.Theme.border))
    f.colorBoxBorder = colorBoxBorder
    f.colorBoxContainer = colorBoxContainer

    local label = f:CreateFontString(nil, 'OVERLAY')
    label:SetFont(EXFrames.assets.font.default(), 11, 'OUTLINE')
    label:SetPoint('LEFT', colorBoxContainer, 'RIGHT', 5, 0)
    label:SetWidth(0)
    f.label = label

    local overlay = CreateFrame("Button", nil, UIParent)
    overlay:SetAllPoints(UIParent)
    overlay:SetFrameStrata("TOOLTIP")
    overlay:EnableMouse(true)
    overlay:Hide()
    f.overlay = overlay

    local picker = CreateFrame("Frame", nil, overlay)
    picker:SetSize(
        PAD + SV_SIZE + 2 * (BAR_GAP + BAR_WIDTH) + COLUMN_GAP + COLUMN_WIDTH + PAD,
        PAD + SV_SIZE + PAD
    )
    picker:SetPoint("TOPLEFT", colorBoxContainer, "BOTTOMRIGHT", 4, -4)
    picker:SetFrameStrata("TOOLTIP")
    picker:SetFrameLevel(overlay:GetFrameLevel() + 20)
    picker:Hide()
    f.picker = picker
    EXFrames:ApplyPopupChrome(picker)
    picker.PopupBg:SetAlpha(0.9)

    local svFrame = CreateFrame("Frame", nil, picker)
    svFrame:SetSize(SV_SIZE, SV_SIZE)
    svFrame:SetPoint("TOPLEFT", PAD, -PAD)
    svFrame:EnableMouse(true)
    f.svFrame = svFrame
    EXFrames:ApplyInputBorder(svFrame, 1)

    local svHue = svFrame:CreateTexture(nil, "BACKGROUND")
    svHue:SetAllPoints()
    svHue:SetTexture(EXFrames.assets.textures.solidWhite)
    f.svHue = svHue

    local svWhite = svFrame:CreateTexture(nil, "ARTWORK")
    svWhite:SetAllPoints()
    svWhite:SetTexture(EXFrames.assets.textures.solidWhite)
    ApplyGradient(
        svWhite,
        "HORIZONTAL",
        CreateColor(1, 1, 1, 1),
        CreateColor(1, 1, 1, 0)
    )

    local svBlack = svFrame:CreateTexture(nil, "ARTWORK")
    svBlack:SetAllPoints()
    svBlack:SetTexture(EXFrames.assets.textures.solidWhite)
    ApplyGradient(
        svBlack,
        "VERTICAL",
        CreateColor(0, 0, 0, 1),
        CreateColor(0, 0, 0, 0)
    )

    local svCursor = CreateFrame("Frame", nil, svFrame)
    svCursor:SetSize(14, 14)
    svCursor:SetFrameLevel(svFrame:GetFrameLevel() + 5)
    local svCursorTex = svCursor:CreateTexture(nil, "OVERLAY")
    svCursorTex:SetAllPoints()
    svCursorTex:SetTexture(pickerAssets.marker)
    f.svCursor = svCursor

    local hueFrame = CreateFrame("Frame", nil, picker)
    hueFrame:SetSize(BAR_WIDTH, SV_SIZE)
    hueFrame:SetPoint("TOPLEFT", svFrame, "TOPRIGHT", BAR_GAP, 0)
    hueFrame:EnableMouse(true)
    f.hueFrame = hueFrame
    local hueTexture = hueFrame:CreateTexture(nil, "ARTWORK")
    hueTexture:SetAllPoints()
    hueTexture:SetTexture(pickerAssets.hueVertical)
    EXFrames:AddRoundedMask(hueFrame, hueTexture)
    f.hueTexture = hueTexture

    local function AddSliderTick(parent)
        local thumb = CreateFrame("Frame", nil, parent)
        thumb:SetSize(BAR_WIDTH + 10, 12)
        thumb:SetFrameLevel(parent:GetFrameLevel() + 5)
        local tex = thumb:CreateTexture(nil, "OVERLAY")
        tex:SetAllPoints()
        tex:SetTexture(pickerAssets.lineSelector)
        return thumb
    end

    f.hueThumb = AddSliderTick(hueFrame)

    local alphaFrame = CreateFrame("Frame", nil, picker)
    alphaFrame:SetSize(BAR_WIDTH, SV_SIZE)
    alphaFrame:SetPoint("TOPLEFT", hueFrame, "TOPRIGHT", BAR_GAP, 0)
    alphaFrame:EnableMouse(true)
    f.alphaFrame = alphaFrame

    local alphaChecker = AddCheckerBackground(alphaFrame, BAR_WIDTH, SV_SIZE)
    local alphaGradient = alphaFrame:CreateTexture(nil, "ARTWORK")
    alphaGradient:SetAllPoints()
    alphaGradient:SetTexture(EXFrames.assets.textures.solidWhite)
    EXFrames:AddRoundedMask(alphaFrame, alphaChecker, alphaGradient)
    f.alphaGradient = alphaGradient

    f.alphaThumb = AddSliderTick(alphaFrame)

    local column = CreateFrame("Frame", nil, picker)
    column:SetPoint("TOPLEFT", PAD + SV_SIZE + 2 * (BAR_GAP + BAR_WIDTH) + COLUMN_GAP, -PAD)
    column:SetPoint("BOTTOMRIGHT", -PAD, PAD)

    local currentSwatch = CreateSwatch(column, "Frame", CURRENT_SIZE)
    currentSwatch:SetPoint("TOPLEFT")
    currentSwatch:EnableMouse(true)
    f.currentSwatchTex = currentSwatch.tex

    local swatchIcons = CreateFrame("Frame", nil, currentSwatch)
    swatchIcons:SetAllPoints()
    swatchIcons:SetAlpha(0)
    local iconsFade = swatchIcons:CreateAnimationGroup()
    iconsFade:SetToFinalAlpha(true)
    local iconsFadeAlpha = iconsFade:CreateAnimation("Alpha")
    iconsFadeAlpha:SetFromAlpha(0)
    iconsFadeAlpha:SetToAlpha(1)
    iconsFadeAlpha:SetDuration(0.15)

    local copyBtn = CreateIconButton(swatchIcons, pickerAssets.copy)
    copyBtn:SetPoint("BOTTOMLEFT", 2, 2)
    copyBtn:SetScript("OnClick", function()
        colorClipboard = ColorToHex(f:GetWorkingColor(), f.hasOpacity)
    end)
    f.copyBtn = copyBtn

    local pasteBtn = CreateIconButton(swatchIcons, pickerAssets.paste)
    pasteBtn:SetSize(ICON_SIZE * 28 / 30, ICON_SIZE)
    pasteBtn:SetPoint("TOPRIGHT", -2, -2)
    pasteBtn:SetScript("OnClick", function()
        local parsed = ParseHex(colorClipboard)
        if not parsed then
            return
        end
        if not f.hasOpacity then
            parsed.a = 1
        end
        f:SetPendingColor(parsed)
    end)
    f.pasteBtn = pasteBtn

    local function SetIconsShown(shown)
        if swatchIcons.shown == shown then
            return
        end
        swatchIcons.shown = shown
        iconsFade:Stop()
        if shown then
            iconsFade:Play()
        else
            swatchIcons:SetAlpha(0)
        end
    end
    local function UpdateIconsHover()
        SetIconsShown(currentSwatch:IsMouseOver())
    end
    currentSwatch:SetScript("OnEnter", UpdateIconsHover)
    currentSwatch:SetScript("OnLeave", UpdateIconsHover)
    copyBtn.tooltipText = "Copy color"
    pasteBtn.tooltipText = "Paste color"
    for _, btn in ipairs({ copyBtn, pasteBtn }) do
        btn:SetScript("OnEnter", function(self)
            UpdateIconsHover()
            self.tooltip = self.tooltip or EXFrames:GetFrame('tooltip'):Get({ text = self.tooltipText }, self)
            self.tooltip:ShowTooltip()
        end)
        btn:SetScript("OnLeave", function(self)
            UpdateIconsHover()
            if self.tooltip then
                self.tooltip:HideTooltip()
            end
        end)
    end
    currentSwatch:SetScript("OnHide", function()
        SetIconsShown(false)
        for _, btn in ipairs({ copyBtn, pasteBtn }) do
            if btn.tooltip then
                btn.tooltip:Hide()
            end
        end
    end)

    local prevSwatch = CreateSwatch(column, "Button", PREV_SIZE)
    prevSwatch:SetPoint("TOPLEFT", currentSwatch, "TOPRIGHT", SWATCH_GAP, 0)
    f.prevSwatchTex = prevSwatch.tex
    f.prevSwatch = prevSwatch

    local recentButtons = {}
    for i = 1, MAX_RECENT_COLORS do
        local swatch = CreateSwatch(column, "Button", RECENT_SIZE, true)
        local col = (i - 1) % RECENT_COLUMNS
        local row = math.floor((i - 1) / RECENT_COLUMNS)
        swatch:SetPoint("TOPLEFT", prevSwatch, "TOPRIGHT",
            SWATCH_GAP + col * (RECENT_SIZE + RECENT_GAP), -row * (RECENT_SIZE + RECENT_GAP))
        swatch:Hide()
        recentButtons[i] = swatch
    end
    f.recentButtons = recentButtons

    local hexRow = CreateChannelInput(column, "#")
    hexRow:SetPoint("TOPLEFT", currentSwatch, "BOTTOMLEFT", 0, -COLUMN_GAP)
    local hexInput = hexRow.input
    f.hexInput = hexInput

    local rInput = CreateChannelInput(column, "R")
    rInput:SetPoint("TOPLEFT", hexRow, "BOTTOMLEFT", 0, -ROW_GAP)
    local gInput = CreateChannelInput(column, "G")
    gInput:SetPoint("TOPLEFT", rInput, "BOTTOMLEFT", 0, -ROW_GAP)
    local bInput = CreateChannelInput(column, "B")
    bInput:SetPoint("TOPLEFT", gInput, "BOTTOMLEFT", 0, -ROW_GAP)
    local aInput = CreateChannelInput(column, "A")
    aInput:SetPoint("TOPLEFT", bInput, "BOTTOMLEFT", 0, -ROW_GAP)

    local channelInputs = {
        r = rInput.input,
        g = gInput.input,
        b = bInput.input,
        a = aInput.input,
    }
    f.channelInputs = channelInputs
    f.alphaRow = aInput

    local confirmBtn = CreatePickerButton(column, "Accept", COLUMN_WIDTH, BUTTON_HEIGHT, {
        color = EXFrames.Theme.successDark,
        borderColor = EXFrames.Theme.success,
        hoverBg = EXFrames.Theme.success,
        hoverBorderColor = EXFrames.Theme.success,
    })
    confirmBtn:SetPoint("BOTTOMLEFT")
    confirmBtn:SetOnClick(function()
        f:ConfirmSelection()
    end)
    f.confirmBtn = confirmBtn

    local cancelBtn = CreatePickerButton(column, "Cancel", COLUMN_WIDTH, BUTTON_HEIGHT, {
        color = EXFrames.Theme.dangerDark,
        borderColor = EXFrames.Theme.danger,
        hoverBg = EXFrames.Theme.danger,
        hoverBorderColor = EXFrames.Theme.danger,
    })
    cancelBtn:SetPoint("BOTTOMLEFT", confirmBtn, "TOPLEFT", 0, 4)
    cancelBtn:SetOnClick(function()
        f:ClosePicker()
    end)
    f.cancelBtn = cancelBtn

    f.SetLabel = function(self, text)
        self.label:SetText(text)
    end

    f.SetFrameWidth = function(self, width)
        self:SetWidth(width)
    end

    f.GetWorkingColor = function(self)
        return self.pendingColor or self.color
    end

    f.PreviewPendingColor = function(self)
        if self.onChange and self.pendingColor and self.picker:IsShown() then
            self.onChange(CopyColor(self.pendingColor))
        end
    end

    f.ClosePicker = function(self, keepChanges)
        if not self.picker:IsShown() then
            return
        end
        local shouldRestore = (not keepChanges) and self.pendingColor and self.previousColor and
            (not ColorEquals(self.pendingColor, self.previousColor))
        self.picker:Hide()
        self.overlay:Hide()
        self.isDragging = nil
        self.dragTarget = nil
        self.pendingColor = nil
        if shouldRestore and self.onChange then
            self.onChange(CopyColor(self.previousColor))
        end
    end

    f.OpenPicker = function(self)
        self.previousColor = CopyColor(self.color)
        self.pendingColor = CopyColor(self.color)
        local h, s, v = C_ColorUtil.ConvertRGBToHSV(
            self.pendingColor.r,
            self.pendingColor.g,
            self.pendingColor.b
        )
        self.hsv.h = NormalizeHueFromRGB(h)
        self.hsv.s = Clamp01(s or 0)
        self.hsv.v = Clamp01(v or 0)
        self.picker:ClearAllPoints()
        self.picker:SetPoint("TOPLEFT", self.colorBoxContainer, "BOTTOMRIGHT", 4, -4)
        self.overlay:Show()
        self.picker:Show()
        self:RefreshPickerVisuals()
    end

    f.ConfirmSelection = function(self)
        if self.pendingColor then
            local committed = CopyColor(self.pendingColor)
            self:SetValue("color", committed)
            AddRecentColor(committed)
        end
        self:ClosePicker(true)
    end

    f.TogglePicker = function(self)
        if self.picker:IsShown() then
            self:ClosePicker()
        else
            self:OpenPicker()
        end
    end

    f.UpdateHueBase = function(self)
        local r, g, b = C_ColorUtil.ConvertHSVToRGB(HueToColorUtilRange(self.hsv.h), 1, 1)
        self.svHue:SetVertexColor(r, g, b, 1)
    end

    f.UpdateAlphaGradient = function(self)
        local c = self:GetWorkingColor()
        ApplyGradient(
            self.alphaGradient,
            "VERTICAL",
            CreateColor(c.r, c.g, c.b, 0),
            CreateColor(c.r, c.g, c.b, 1)
        )
    end

    f.UpdatePickerMarkers = function(self)
        local svWidth, svHeight = self.svFrame:GetWidth(), self.svFrame:GetHeight()
        local svX = self.hsv.s * svWidth
        local svY = (1 - self.hsv.v) * svHeight
        self.svCursor:ClearAllPoints()
        self.svCursor:SetPoint("CENTER", self.svFrame, "TOPLEFT", svX, -svY)

        local hueY = self.hsv.h * self.hueFrame:GetHeight()
        self.hueThumb:ClearAllPoints()
        self.hueThumb:SetPoint("CENTER", self.hueFrame, "TOP", 0, -hueY)

        local activeColor = self:GetWorkingColor()
        local alphaY = (1 - (activeColor.a or 1)) * self.alphaFrame:GetHeight()
        self.alphaThumb:ClearAllPoints()
        self.alphaThumb:SetPoint("CENTER", self.alphaFrame, "TOP", 0, -alphaY)
    end

    f.UpdateHexText = function(self)
        if self.hexUpdating then
            return
        end
        self.hexUpdating = true
        local activeColor = self:GetWorkingColor()
        self.hexInput:SetText(ColorToHex(activeColor, self.hasOpacity):sub(2))
        self.hexUpdating = false
    end

    f.UpdateChannelInputs = function(self)
        if self.numericUpdating then
            return
        end
        self.numericUpdating = true
        local c = self:GetWorkingColor()
        self.channelInputs.r:SetText(string.format("%d", math.floor((c.r or 0) * 255 + 0.5)))
        self.channelInputs.g:SetText(string.format("%d", math.floor((c.g or 0) * 255 + 0.5)))
        self.channelInputs.b:SetText(string.format("%d", math.floor((c.b or 0) * 255 + 0.5)))
        self.channelInputs.a:SetText(string.format("%d", math.floor((c.a or 0) * 100 + 0.5)))
        self.alphaRow:SetShown(self.hasOpacity)
        self.numericUpdating = false
    end

    f.UpdateRecentSwatches = function(self)
        for i = 1, MAX_RECENT_COLORS do
            local button = self.recentButtons[i]
            local color = RecentColors()[i]
            if type(color) == 'table' and color.r then
                button.tex:SetVertexColor(color.r, color.g, color.b, color.a or 1)
                button:Show()
            else
                button:Hide()
            end
        end
    end

    f.RefreshPickerVisuals = function(self)
        if not self.picker:IsShown() then
            return
        end
        local activeColor = self:GetWorkingColor()
        self:UpdateHueBase()
        self:UpdateAlphaGradient()
        self:UpdatePickerMarkers()
        self.currentSwatchTex:SetVertexColor(activeColor.r, activeColor.g, activeColor.b, activeColor.a)
        local previous = self.previousColor or self.color
        self.prevSwatchTex:SetVertexColor(previous.r, previous.g, previous.b, previous.a)
        self.alphaFrame:SetShown(self.hasOpacity)
        self:UpdateHexText()
        self:UpdateChannelInputs()
        self:UpdateRecentSwatches()
    end

    f.SetPendingColor = function(self, color)
        self.pendingColor = CopyColor(color)
        if not self.hasOpacity then
            self.pendingColor.a = 1
        end
        local h, s, v = C_ColorUtil.ConvertRGBToHSV(
            self.pendingColor.r,
            self.pendingColor.g,
            self.pendingColor.b
        )
        local nextS = Clamp01(s or 0)
        local nextV = Clamp01(v or 0)

        -- Keep the previously selected hue when color is grayscale (S ~= 0),
        -- otherwise WoW returns hue=0 and the picker appears to snap to red.
        if nextS <= 0.0001 then
            self.hsv.h = Clamp01(self.hsv.h or 0)
        else
            self.hsv.h = NormalizeHueFromRGB(h)
        end

        self.hsv.s = nextS
        self.hsv.v = nextV
        self:RefreshPickerVisuals()
        self:PreviewPendingColor()
    end

    f.ApplyHSV = function(self, h, s, v)
        self.hsv.h = Clamp01(h)
        self.hsv.s = Clamp01(s)
        self.hsv.v = Clamp01(v)
        local r, g, b = C_ColorUtil.ConvertHSVToRGB(
            HueToColorUtilRange(self.hsv.h),
            self.hsv.s,
            self.hsv.v
        )
        local activeColor = self:GetWorkingColor()
        self:SetPendingColor({
            r = r,
            g = g,
            b = b,
            a = self.hasOpacity and Clamp01(activeColor.a or 1) or 1,
        })
    end

    f.UpdateFromCursor = function(self, targetFrame)
        local scale = targetFrame:GetEffectiveScale()
        local cursorX, cursorY = GetCursorPosition()
        cursorX = cursorX / scale
        cursorY = cursorY / scale
        local localX = cursorX - targetFrame:GetLeft()
        local localY = targetFrame:GetTop() - cursorY
        local width = targetFrame:GetWidth()
        local height = targetFrame:GetHeight()
        localX = math.max(0, math.min(width, localX))
        localY = math.max(0, math.min(height, localY))

        if targetFrame == self.svFrame then
            local sat = width > 0 and localX / width or 0
            local val = height > 0 and 1 - (localY / height) or 0
            self:ApplyHSV(self.hsv.h, sat, val)
            return
        end

        if targetFrame == self.hueFrame then
            local hue = height > 0 and localY / height or 0
            self:ApplyHSV(hue, self.hsv.s, self.hsv.v)
            return
        end

        if targetFrame == self.alphaFrame and self.hasOpacity then
            local alpha = height > 0 and 1 - (localY / height) or 1
            local activeColor = self:GetWorkingColor()
            self:SetPendingColor({
                r = activeColor.r,
                g = activeColor.g,
                b = activeColor.b,
                a = Clamp01(alpha),
            })
        end
    end

    f.SetOptionData = function(self, option)
        self.optionData = option
        self.hasOpacity = option.hasOpacity ~= false and option.disableAlpha ~= true
        self:SetLabel(option.label)
        self:SetValue("color", option.currentValue and option.currentValue() or { r = 1, g = 1, b = 1, a = 1 })
        self.onChange = option.onChange
    end

    f:SetScript('OnClick', function(self)
        self:TogglePicker()
    end)

    overlay:SetScript("OnMouseDown", function(_, button)
        if button ~= "LeftButton" and button ~= "RightButton" then
            return
        end
        if f.picker:IsMouseOver() or f:IsMouseOver() then
            return
        end
        f:ClosePicker()
    end)

    picker:SetScript("OnMouseDown", function() end)

    local function StartDrag(target)
        f.dragTarget = target
        f.isDragging = true
        f:UpdateFromCursor(target)
    end

    svFrame:SetScript("OnMouseDown", function(_, button)
        if button == "LeftButton" then
            StartDrag(svFrame)
        end
    end)
    hueFrame:SetScript("OnMouseDown", function(_, button)
        if button == "LeftButton" then
            StartDrag(hueFrame)
        end
    end)
    alphaFrame:SetScript("OnMouseDown", function(_, button)
        if button == "LeftButton" and f.hasOpacity then
            StartDrag(alphaFrame)
        end
    end)

    overlay:SetScript("OnUpdate", function()
        if not f.isDragging or not f.dragTarget then
            return
        end
        if not IsMouseButtonDown("LeftButton") then
            f.isDragging = false
            f.dragTarget = nil
            return
        end
        f:UpdateFromCursor(f.dragTarget)
    end)

    prevSwatch:SetScript("OnClick", function()
        if f.previousColor then
            f:SetPendingColor(CopyColor(f.previousColor))
        end
    end)

    for i = 1, MAX_RECENT_COLORS do
        local button = recentButtons[i]
        button:SetScript("OnClick", function()
            local color = RecentColors()[i]
            if type(color) == 'table' and color.r then
                f:SetPendingColor(CopyColor(color))
            end
        end)
    end

    hexInput:SetScript("OnEditFocusLost", function(self)
        if f.hexUpdating then
            return
        end
        local parsed = ParseHex(self:GetText())
        if parsed then
            if not f.hasOpacity then
                parsed.a = 1
            elseif parsed.a == nil then
                parsed.a = (f.pendingColor and f.pendingColor.a) or f.color.a or 1
            end
            f:SetPendingColor(parsed)
        else
            f:UpdateHexText()
        end
    end)
    hexInput:SetScript("OnEnterPressed", function(self)
        self:ClearFocus()
    end)
    hexInput:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
        f:UpdateHexText()
    end)

    local function ApplyChannelInput(channelKey)
        if f.numericUpdating then
            return
        end
        local active = CopyColor(f:GetWorkingColor())
        local value = tonumber(f.channelInputs[channelKey]:GetText())
        if not value then
            f:UpdateChannelInputs()
            return
        end

        if channelKey == "a" then
            if not f.hasOpacity then
                active.a = 1
            else
                active.a = Clamp01(value / 100)
            end
        else
            active[channelKey] = Clamp01(value / 255)
        end
        f:SetPendingColor(active)
    end

    for key, input in pairs(channelInputs) do
        input:SetScript("OnEnterPressed", function(self)
            ApplyChannelInput(key)
            self:ClearFocus()
        end)
        input:SetScript("OnEditFocusLost", function()
            ApplyChannelInput(key)
        end)
        input:SetScript("OnEscapePressed", function(self)
            self:ClearFocus()
            f:UpdateChannelInputs()
        end)
    end

    f:Observe('color', function(color, _, _, self)
        local normalized = CopyColor(color)
        if not self.hasOpacity then
            normalized.a = 1
        end
        self.color = normalized
        local h, s, v = C_ColorUtil.ConvertRGBToHSV(
            normalized.r,
            normalized.g,
            normalized.b
        )
        self.hsv.h = NormalizeHueFromRGB(h)
        self.hsv.s = Clamp01(s or 0)
        self.hsv.v = Clamp01(v or 0)

        self.colorBox:SetVertexColor(normalized.r, normalized.g, normalized.b, normalized.a)
        self.colorBoxChecker:SetShown(normalized.a < 0.995)
        self.currentSwatchTex:SetVertexColor(normalized.r, normalized.g, normalized.b, normalized.a)
        self:RefreshPickerVisuals()
        if (self.onChange) then
            self.onChange(normalized)
        end
    end)

    -- Picker lives under UIParent; close it with its window and keep the previewed color, reverting would apply a change
    f:HookScript("OnHide", function(self)
        self:ClosePicker(true)
    end)

    f.configured = true
end

---Create/Get Color Picker element
---@param self ExalityFramesColorPicker
---@return Frame
colorPicker.Create = function(self)
    local f = self.pool:Acquire()
    if (not f.configured) then
        ConfigureFrame(f)
    end

    f.Destroy = function(self)
        self:ClosePicker()
        self.onChange = nil
        self.previousColor = nil
        self.color = { r = 1, g = 1, b = 1, a = 1 }
        colorPicker.pool:Release(self)
    end

    f:Show()
    return f
end

EXFrames.FrameBase.StandardizeCreate(colorPicker)
