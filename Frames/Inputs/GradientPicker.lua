local _, ns = ...
---@class ExalityFrames
local EXFrames = ns.EXFrames

-- Value: { from = color|nil, to = color }. A nil `from` means the bar's own color.
-- The end is drawn as `to` over the start color with `to.a` opacity.
---@class ExalityFramesGradientPicker
local gradientPicker = EXFrames:GetFrame('gradient-picker')

gradientPicker.pool = {}

gradientPicker.Init = function(self)
    self.pool = CreateFramePool('Button', UIParent)
end

local PAD = 10
local POPUP_WIDTH = 320
local BAR_HEIGHT = 28
local PRESET_COLUMNS = 3
local PRESET_HEIGHT = 20
local PRESET_GAP = 6
local DEFAULT_BAR_COLOR = { r = 0.25, g = 0.55, b = 1, a = 1 }

local function CopyColor(color)
    if not color then
        return nil
    end
    return { r = color.r or color[1] or 1, g = color.g or color[2] or 1, b = color.b or color[3] or 1, a = color.a or color[4] or 1 }
end

local function CopyValue(value)
    value = value or {}
    return { from = CopyColor(value.from), to = CopyColor(value.to) or { r = 0, g = 0, b = 0, a = 0.5 } }
end

local function SameColor(a, b)
    return math.abs(a.r - b.r) < 0.001 and math.abs(a.g - b.g) < 0.001 and math.abs(a.b - b.b) < 0.001
        and math.abs((a.a or 1) - (b.a or 1)) < 0.001
end

-- Keeps the order of the whole tree while moving it to a new level
local function RaiseFrameTree(frame, delta)
    frame:SetFrameLevel(frame:GetFrameLevel() + delta)
    for _, child in ipairs({ frame:GetChildren() }) do
        RaiseFrameTree(child, delta)
    end
end

local function Mix(a, b, t)
    return { r = a.r + (b.r - a.r) * t, g = a.g + (b.g - a.g) * t, b = a.b + (b.b - a.b) * t, a = 1 }
end

local function PaintGradient(base, overlay, value, barColor)
    local start = value.from or barColor
    local to = value.to
    base:SetVertexColor(start.r, start.g, start.b, start.a or 1)
    overlay:SetGradient('HORIZONTAL', CreateColor(to.r, to.g, to.b, 0), CreateColor(to.r, to.g, to.b, to.a or 1))
end

local function CreateGradientSwatch(parent, texture)
    local base = parent:CreateTexture(nil, 'ARTWORK', nil, 1)
    base:SetAllPoints()
    base:SetTexture(texture)
    local overlay = parent:CreateTexture(nil, 'ARTWORK', nil, 2)
    overlay:SetAllPoints()
    overlay:SetTexture(texture)
    return base, overlay
end

local function CreateSectionLabel(parent, text)
    local label = parent:CreateFontString(nil, 'OVERLAY')
    label:SetFont(EXFrames.assets.font.default(), 11, 'OUTLINE')
    label:SetTextColor(unpack(EXFrames.Theme.textMuted))
    label:SetText(text)
    return label
end

local function CreateButton(parent, text, width)
    local btn = EXFrames:GetFrame('simple-button'):Create(parent)
    btn:SetOptionData({ label = text })
    btn:SetSize(width, 20)
    return btn
end

local function ConfigureFrame(f)
    f:SetHeight(20)
    f.value = CopyValue()

    local swatch = CreateFrame('Frame', nil, f)
    swatch:SetSize(60, 20)
    swatch:SetPoint('LEFT')
    EXFrames:ApplyInputBorder(swatch, 1)
    f.swatchBase, f.swatchOverlay = CreateGradientSwatch(swatch, EXFrames.assets.textures.solidWhite)

    local label = f:CreateFontString(nil, 'OVERLAY')
    label:SetFont(EXFrames.assets.font.default(), 11, 'OUTLINE')
    label:SetPoint('LEFT', swatch, 'RIGHT', 5, 0)
    f.label = label

    local overlay = CreateFrame('Button', nil, UIParent)
    overlay:SetAllPoints(UIParent)
    overlay:SetFrameStrata('TOOLTIP')
    overlay:EnableMouse(true)
    overlay:Hide()
    f.overlay = overlay

    local popup = CreateFrame('Frame', nil, overlay)
    popup:SetWidth(POPUP_WIDTH)
    popup:SetClampedToScreen(true)
    popup:SetFrameStrata('TOOLTIP')
    popup:SetFrameLevel(overlay:GetFrameLevel() + 20)
    popup:EnableMouse(true)
    popup:SetScript('OnMouseDown', function() end)
    EXFrames:ApplyInputBorder(popup, 1)
    f.popup = popup

    local popupBg = popup:CreateTexture(nil, 'BACKGROUND')
    popupBg:SetAllPoints()
    popupBg:SetTexture(EXFrames.assets.textures.solidWhite)
    popupBg:SetVertexColor(unpack(EXFrames.Theme.backgroundDeep))

    local bar = CreateFrame('Button', nil, popup)
    bar:SetPoint('TOPLEFT', PAD, -PAD)
    bar:SetPoint('TOPRIGHT', -PAD, -PAD)
    bar:SetHeight(BAR_HEIGHT)
    EXFrames:ApplyInputBorder(bar, 1)
    f.bar = bar
    f.barBase, f.barOverlay = CreateGradientSwatch(bar, EXFrames.assets.textures.solidWhite)

    local function CreateHandle(isEnd)
        local handle = EXFrames:GetFrame('color-picker'):Create()
        handle:SetParent(popup)
        handle:SetFrameWidth(20)
        RaiseFrameTree(handle.overlay, popup:GetFrameLevel() + 30 - handle.overlay:GetFrameLevel())
        local open = handle.OpenPicker
        handle.OpenPicker = function(self)
            open(self)
            if isEnd then
                self.picker:ClearAllPoints()
                self.picker:SetPoint('TOPRIGHT', self.colorBoxContainer, 'BOTTOMLEFT', -4, -4)
            end
        end
        return handle
    end

    local startHandle = CreateHandle(false)
    startHandle:SetPoint('TOPLEFT', bar, 'BOTTOMLEFT', 0, -6)
    f.startHandle = startHandle

    local endHandle = CreateHandle(true)
    endHandle:SetPoint('TOPRIGHT', bar, 'BOTTOMRIGHT', 0, -6)
    f.endHandle = endHandle

    local barColorBtn = CreateButton(popup, 'Use Bar Color', 96)
    barColorBtn:SetPoint('TOP', bar, 'BOTTOM', 0, -6)
    barColorBtn:SetOnClick(function()
        f.value.from = nil
        f:Commit()
    end)
    f.barColorBtn = barColorBtn

    bar:SetScript('OnClick', function(self)
        local x = GetCursorPosition() / self:GetEffectiveScale()
        local handle = x < self:GetLeft() + self:GetWidth() / 2 and startHandle or endHandle
        handle:TogglePicker()
    end)

    local shadeLabel = CreateSectionLabel(popup, 'Shade')
    shadeLabel:SetPoint('TOPLEFT', startHandle, 'BOTTOMLEFT', 0, -12)

    local shadeWidth = (POPUP_WIDTH - PAD * 2 - PRESET_GAP * 2) / 3
    local darkenBtn = CreateButton(popup, 'Darken', shadeWidth)
    darkenBtn:SetPoint('TOPLEFT', shadeLabel, 'BOTTOMLEFT', 0, -4)
    darkenBtn:SetOnClick(function()
        local from = f.value.from
        f.value.to = from and Mix(from, { r = 0, g = 0, b = 0 }, 0.6) or { r = 0, g = 0, b = 0, a = 0.6 }
        f:Commit()
    end)

    local lightenBtn = CreateButton(popup, 'Lighten', shadeWidth)
    lightenBtn:SetPoint('LEFT', darkenBtn, 'RIGHT', PRESET_GAP, 0)
    lightenBtn:SetOnClick(function()
        local from = f.value.from
        f.value.to = from and Mix(from, { r = 1, g = 1, b = 1 }, 0.5) or { r = 1, g = 1, b = 1, a = 0.5 }
        f:Commit()
    end)

    local swapBtn = CreateButton(popup, 'Swap', shadeWidth)
    swapBtn:SetPoint('LEFT', lightenBtn, 'RIGHT', PRESET_GAP, 0)
    swapBtn:SetOnClick(function()
        local value = f.value
        if value.from then
            value.from, value.to = value.to, value.from
            f:Commit()
        end
    end)
    f.swapBtn = swapBtn

    local presetLabel = CreateSectionLabel(popup, 'Presets')
    presetLabel:SetPoint('TOPLEFT', darkenBtn, 'BOTTOMLEFT', 0, -12)
    f.presetLabel = presetLabel
    f.presetButtons = {}

    f.GetBarColor = function(self)
        local option = self.optionData
        local color = option and option.barColor
        if type(color) == 'function' then
            color = color()
        end
        return CopyColor(color) or DEFAULT_BAR_COLOR
    end

    f.GetPresetButton = function(self, index)
        local btn = self.presetButtons[index]
        if btn then
            return btn
        end
        btn = CreateFrame('Button', nil, popup)
        btn:SetHeight(PRESET_HEIGHT)
        EXFrames:ApplyInputBorder(btn, 1)
        btn.base, btn.overlay = CreateGradientSwatch(btn, EXFrames.assets.textures.solidWhite)
        local text = btn:CreateFontString(nil, 'OVERLAY')
        text:SetFont(EXFrames.assets.font.default(), 10, 'OUTLINE')
        text:SetPoint('CENTER')
        btn.text = text
        btn:SetScript('OnClick', function(b)
            self.value.from = CopyColor(b.preset.from)
            self.value.to = CopyColor(b.preset.to)
            self:Commit()
        end)
        self.presetButtons[index] = btn
        return btn
    end

    f.LayoutPresets = function(self)
        local presets = self.optionData and self.optionData.presets
        if type(presets) == 'function' then
            presets = presets()
        end
        presets = presets or {}
        local width = (POPUP_WIDTH - PAD * 2 - PRESET_GAP * (PRESET_COLUMNS - 1)) / PRESET_COLUMNS
        for index, preset in ipairs(presets) do
            local btn = self:GetPresetButton(index)
            local column = (index - 1) % PRESET_COLUMNS
            local row = math.floor((index - 1) / PRESET_COLUMNS)
            btn.preset = preset
            btn:SetWidth(width)
            btn:ClearAllPoints()
            btn:SetPoint('TOPLEFT', presetLabel, 'BOTTOMLEFT', column * (width + PRESET_GAP),
                -4 - row * (PRESET_HEIGHT + PRESET_GAP))
            btn.text:SetText(preset.label)
            PaintGradient(btn.base, btn.overlay, { from = CopyColor(preset.from), to = CopyColor(preset.to) })
            btn:Show()
        end
        for index = #presets + 1, #self.presetButtons do
            self.presetButtons[index]:Hide()
        end
        presetLabel:SetShown(#presets > 0)
        local rows = math.ceil(#presets / PRESET_COLUMNS)
        local height = PAD + BAR_HEIGHT + 6 + 20 + 12 + 14 + 4 + 20 + PAD
        if rows > 0 then
            height = height + 12 + 14 + 4 + rows * PRESET_HEIGHT + (rows - 1) * PRESET_GAP
        end
        popup:SetHeight(height)
    end

    f.SetHandleColor = function(self, handle, color)
        handle.onChange = nil
        handle:SetOptionData({
            label = '',
            currentValue = function() return color end,
            onChange = function(value)
                if handle == self.startHandle then
                    local seed = self.barColorSeed
                    self.value.from = not (seed and SameColor(value, seed)) and CopyColor(value) or nil
                else
                    self.value.to = CopyColor(value)
                end
                self:Commit(true)
            end,
        })
    end

    f.RefreshHandleState = function(self)
        local allowBarColor = self.optionData and self.optionData.allowBarColor
        local from = self.value.from
        self.barColorBtn:SetShown(allowBarColor and from ~= nil)
        self.swapBtn:SetShown(from ~= nil)
    end

    f.RefreshHandles = function(self)
        local from = self.value.from
        self.barColorSeed = not from and self:GetBarColor() or nil
        self:SetHandleColor(self.startHandle, from or self.barColorSeed)
        self:SetHandleColor(self.endHandle, self.value.to)
        self:RefreshHandleState()
    end

    f.RefreshVisuals = function(self)
        local barColor = self:GetBarColor()
        PaintGradient(self.swatchBase, self.swatchOverlay, self.value, barColor)
        PaintGradient(self.barBase, self.barOverlay, self.value, barColor)
    end

    -- fromHandle: change came from a handle's own picker, so the handles are already up to date
    f.Commit = function(self, fromHandle)
        if fromHandle then
            self:RefreshHandleState()
        else
            self:RefreshHandles()
        end
        self:RefreshVisuals()
        if self.onChange then
            self.onChange(CopyValue(self.value))
        end
    end

    f.SetLabel = function(self, text)
        self.label:SetText(text)
    end

    f.SetFrameWidth = function(self, width)
        self:SetWidth(width)
    end

    f.ClosePopup = function(self)
        self.startHandle:ClosePicker()
        self.endHandle:ClosePicker()
        self.popup:Hide()
        self.overlay:Hide()
    end

    f.OpenPopup = function(self)
        local texture = self.optionData and self.optionData.texture
        if type(texture) == 'function' then
            texture = texture()
        end
        texture = texture or EXFrames.assets.textures.solidWhite
        self.barBase:SetTexture(texture)
        self.barOverlay:SetTexture(texture)
        popup:ClearAllPoints()
        popup:SetPoint('TOPLEFT', swatch, 'BOTTOMLEFT', 0, -4)
        self:LayoutPresets()
        self:RefreshHandles()
        self:RefreshVisuals()
        self.overlay:Show()
        popup:Show()
    end

    f.SetOptionData = function(self, option)
        self.optionData = option
        self.onChange = nil
        self:SetLabel(option.label)
        self.value = CopyValue(option.currentValue and option.currentValue())
        if not option.allowBarColor and not self.value.from then
            self.value.from = self:GetBarColor()
        end
        self:RefreshVisuals()
        if popup:IsShown() then
            self:RefreshHandles()
        end
        self.onChange = option.onChange
    end

    f:SetScript('OnClick', function(self)
        if popup:IsShown() then
            self:ClosePopup()
        else
            self:OpenPopup()
        end
    end)

    overlay:SetScript('OnMouseDown', function()
        if popup:IsMouseOver() or f:IsMouseOver() then
            return
        end
        f:ClosePopup()
    end)

    f.configured = true
end

---@param self ExalityFramesGradientPicker
---@return Frame
gradientPicker.Create = function(self)
    local f = self.pool:Acquire()
    if not f.configured then
        ConfigureFrame(f)
    end

    f.Destroy = function(self)
        self:ClosePopup()
        self.onChange = nil
        self.optionData = nil
        gradientPicker.pool:Release(self)
    end

    f:Show()
    return f
end

EXFrames.FrameBase.StandardizeCreate(gradientPicker)
