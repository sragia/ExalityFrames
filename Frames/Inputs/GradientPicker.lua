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

local ICON_SIZE = 18
local ICON_GAP = 14

local function CreateIconButton(parent, texture)
    local btn = CreateFrame('Button', nil, parent)
    btn:SetSize(ICON_SIZE, ICON_SIZE)
    local icon = btn:CreateTexture(nil, 'ARTWORK')
    icon:SetAllPoints()
    icon:SetTexture(texture)
    icon:SetVertexColor(unpack(EXFrames.Theme.text))
    btn.icon = icon
    btn:SetScript('OnEnter', function(self)
        if self:IsEnabled() then
            self.icon:SetVertexColor(unpack(EXFrames.Theme.accentLight))
        end
    end)
    btn:SetScript('OnLeave', function(self) self.icon:SetVertexColor(unpack(EXFrames.Theme.text)) end)
    return btn
end

local function CreateButton(parent, text, width)
    local btn = EXFrames:GetFrame('simple-button'):Create(parent)
    btn:SetOptionData({ label = text })
    btn:SetSize(width, 20)
    return btn
end

-- One popup shared by every gradient input, built the first time one is opened
local popup

local function GetBarColor(field)
    local option = field.optionData
    local color = option and option.barColor
    if type(color) == 'function' then
        color = color()
    end
    return CopyColor(color) or DEFAULT_BAR_COLOR
end

local function CreatePopup()
    local overlay = CreateFrame('Button', nil, UIParent)
    overlay:SetAllPoints(UIParent)
    overlay:SetFrameStrata('TOOLTIP')
    overlay:EnableMouse(true)
    overlay:Hide()

    local p = CreateFrame('Frame', nil, overlay)
    p.overlay = overlay
    p:SetWidth(POPUP_WIDTH)
    p:SetClampedToScreen(true)
    p:SetFrameStrata('TOOLTIP')
    p:SetFrameLevel(overlay:GetFrameLevel() + 20)
    p:EnableMouse(true)
    p:SetScript('OnMouseDown', function() end)

    EXFrames:ApplyPopupChrome(p)

    local bar = CreateFrame('Button', nil, p)
    bar:SetPoint('TOPLEFT', PAD, -PAD)
    bar:SetPoint('TOPRIGHT', -PAD, -PAD)
    bar:SetHeight(BAR_HEIGHT)
    p.barBase, p.barOverlay = CreateGradientSwatch(bar, EXFrames.assets.textures.solidWhite)
    EXFrames:AddRoundedMask(bar, p.barBase, p.barOverlay)

    local function CreateHandle(isEnd)
        local handle = EXFrames:GetFrame('color-picker'):Create()
        handle:SetParent(p)
        handle:SetFrameWidth(20)
        RaiseFrameTree(handle.overlay, p:GetFrameLevel() + 30 - handle.overlay:GetFrameLevel())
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

    p.startHandle = CreateHandle(false)
    p.startHandle:SetPoint('TOPLEFT', bar, 'BOTTOMLEFT', 0, -6)
    p.endHandle = CreateHandle(true)
    p.endHandle:SetPoint('TOPRIGHT', bar, 'BOTTOMRIGHT', 0, -6)

    bar:SetScript('OnClick', function(self)
        local x = GetCursorPosition() / self:GetEffectiveScale()
        local handle = x < self:GetLeft() + self:GetWidth() / 2 and p.startHandle or p.endHandle
        handle:TogglePicker()
    end)

    p.barColorBtn = CreateButton(p, 'Use Bar Color', 80)
    p.barColorBtn:SetPoint('LEFT', p.startHandle, 'RIGHT', 6, 0)
    p.barColorBtn:SetOnClick(function()
        p.owner.value.from = nil
        p:Commit()
    end)

    local icons = EXFrames.assets.textures.input.gradient
    p.swapBtn = CreateIconButton(p, icons.swap)
    p.swapBtn:SetPoint('TOP', bar, 'BOTTOM', 0, -7)
    p.swapBtn:SetScript('OnClick', function()
        local value = p.owner.value
        if value.from then
            value.from, value.to = value.to, value.from
            p:Commit()
        end
    end)

    local lightenBtn = CreateIconButton(p, icons.lighten)
    lightenBtn:SetPoint('RIGHT', p.swapBtn, 'LEFT', -ICON_GAP, 0)
    lightenBtn:SetScript('OnClick', function()
        local value = p.owner.value
        value.to = value.from and Mix(value.from, { r = 1, g = 1, b = 1 }, 0.5) or { r = 1, g = 1, b = 1, a = 0.5 }
        p:Commit()
    end)

    local darkenBtn = CreateIconButton(p, icons.darken)
    darkenBtn:SetPoint('LEFT', p.swapBtn, 'RIGHT', ICON_GAP, 0)
    darkenBtn:SetScript('OnClick', function()
        local value = p.owner.value
        value.to = value.from and Mix(value.from, { r = 0, g = 0, b = 0 }, 0.6) or { r = 0, g = 0, b = 0, a = 0.6 }
        p:Commit()
    end)

    p.presetLabel = CreateSectionLabel(p, 'Presets')
    p.presetLabel:SetPoint('TOPLEFT', p.startHandle, 'BOTTOMLEFT', 0, -12)
    p.presetButtons = {}

    p.GetPresetButton = function(self, index)
        local btn = self.presetButtons[index]
        if btn then
            return btn
        end
        btn = CreateFrame('Button', nil, self)
        btn:SetHeight(PRESET_HEIGHT)
        btn.base, btn.overlay = CreateGradientSwatch(btn, EXFrames.assets.textures.solidWhite)
        EXFrames:AddRoundedMask(btn, btn.base, btn.overlay)
        local text = btn:CreateFontString(nil, 'OVERLAY')
        text:SetFont(EXFrames.assets.font.default(), 10, 'OUTLINE')
        text:SetPoint('CENTER')
        btn.text = text
        btn:SetScript('OnClick', function(b)
            local value = self.owner.value
            value.from = CopyColor(b.preset.from)
            value.to = CopyColor(b.preset.to)
            self:Commit()
        end)
        self.presetButtons[index] = btn
        return btn
    end

    p.LayoutPresets = function(self)
        local presets = self.owner.optionData and self.owner.optionData.presets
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
            btn:SetPoint('TOPLEFT', self.presetLabel, 'BOTTOMLEFT', column * (width + PRESET_GAP),
                -4 - row * (PRESET_HEIGHT + PRESET_GAP))
            btn.text:SetText(preset.label)
            PaintGradient(btn.base, btn.overlay, { from = CopyColor(preset.from), to = CopyColor(preset.to) })
            btn:Show()
        end
        for index = #presets + 1, #self.presetButtons do
            self.presetButtons[index]:Hide()
        end
        self.presetLabel:SetShown(#presets > 0)
        local rows = math.ceil(#presets / PRESET_COLUMNS)
        local height = PAD + BAR_HEIGHT + 6 + 20 + PAD
        if rows > 0 then
            height = height + 12 + 14 + 4 + rows * PRESET_HEIGHT + (rows - 1) * PRESET_GAP
        end
        self:SetHeight(height)
    end

    p.SetHandleColor = function(self, handle, color)
        handle.onChange = nil
        handle:SetOptionData({
            label = '',
            currentValue = function() return color end,
            onChange = function(value)
                local owner = self.owner
                if not owner then
                    return
                end
                if handle == self.startHandle then
                    local seed = self.barColorSeed
                    owner.value.from = not (seed and SameColor(value, seed)) and CopyColor(value) or nil
                else
                    owner.value.to = CopyColor(value)
                end
                self:Commit(true)
            end,
        })
    end

    p.RefreshHandleState = function(self)
        local owner = self.owner
        local from = owner.value.from
        self.barColorBtn:SetShown(owner.optionData and owner.optionData.allowBarColor and from ~= nil)
        self.swapBtn:SetEnabled(from ~= nil)
        self.swapBtn:SetAlpha(from and 1 or 0.3)
    end

    p.RefreshHandles = function(self)
        local owner = self.owner
        local from = owner.value.from
        self.barColorSeed = not from and GetBarColor(owner) or nil
        self:SetHandleColor(self.startHandle, from or self.barColorSeed)
        self:SetHandleColor(self.endHandle, owner.value.to)
        self:RefreshHandleState()
    end

    p.RefreshBar = function(self)
        PaintGradient(self.barBase, self.barOverlay, self.owner.value, GetBarColor(self.owner))
    end

    -- fromHandle: change came from a handle's own picker, so the handles are already up to date
    p.Commit = function(self, fromHandle)
        if fromHandle then
            self:RefreshHandleState()
        else
            self:RefreshHandles()
        end
        self:RefreshBar()
        self.owner:Commit()
    end

    p.Close = function(self)
        self.startHandle:ClosePicker()
        self.endHandle:ClosePicker()
        self:Hide()
        self.overlay:Hide()
        self.owner = nil
    end

    p.Open = function(self, owner)
        if self.owner then
            self:Close()
        end
        self.owner = owner
        local texture = owner.optionData and owner.optionData.texture
        if type(texture) == 'function' then
            texture = texture()
        end
        texture = texture or EXFrames.assets.textures.solidWhite
        self.barBase:SetTexture(texture)
        self.barOverlay:SetTexture(texture)
        self:ClearAllPoints()
        self:SetPoint('TOPLEFT', owner.swatch, 'BOTTOMLEFT', 0, -4)
        self:LayoutPresets()
        self:RefreshHandles()
        self:RefreshBar()
        self.overlay:Show()
        self:Show()
    end

    overlay:SetScript('OnMouseDown', function()
        if p:IsMouseOver() or (p.owner and p.owner:IsMouseOver()) then
            return
        end
        p:Close()
    end)

    return p
end

local function ConfigureFrame(f)
    f:SetHeight(20)
    f.value = CopyValue()

    local gradientTextures = EXFrames.assets.textures.input.gradient
    local swatch = CreateFrame('Frame', nil, f)
    swatch:SetSize(30, 20)
    swatch:SetPoint('LEFT')
    f.swatch = swatch
    f.swatchBase, f.swatchOverlay = CreateGradientSwatch(swatch, gradientTextures.bg)
    -- border.png is 1px larger on each side than bg.png, scaled the same way (40px -> 30)
    local swatchBorder = swatch:CreateTexture(nil, 'OVERLAY')
    swatchBorder:SetPoint('TOPLEFT', -0.75, 0.75)
    swatchBorder:SetPoint('BOTTOMRIGHT', 0.75, -0.75)
    swatchBorder:SetTexture(gradientTextures.border)

    local label = f:CreateFontString(nil, 'OVERLAY')
    label:SetFont(EXFrames.assets.font.default(), 11, 'OUTLINE')
    label:SetPoint('LEFT', swatch, 'RIGHT', 5, 0)
    f.label = label

    f.IsPopupOpen = function(self)
        return popup and popup.owner == self
    end

    f.RefreshSwatch = function(self)
        PaintGradient(self.swatchBase, self.swatchOverlay, self.value, GetBarColor(self))
    end

    f.Commit = function(self)
        self:RefreshSwatch()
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
        if self:IsPopupOpen() then
            popup:Close()
        end
    end

    f.SetOptionData = function(self, option)
        self.optionData = option
        self.onChange = nil
        self:SetLabel(option.label)
        self.value = CopyValue(option.currentValue and option.currentValue())
        if not option.allowBarColor and not self.value.from then
            self.value.from = GetBarColor(self)
        end
        self:RefreshSwatch()
        if self:IsPopupOpen() then
            popup:RefreshHandles()
            popup:RefreshBar()
        end
        self.onChange = option.onChange
    end

    f:SetScript('OnClick', function(self)
        if self:IsPopupOpen() then
            popup:Close()
            return
        end
        popup = popup or CreatePopup()
        popup:Open(self)
    end)

    f:HookScript('OnHide', function(self)
        if self:IsPopupOpen() then
            popup.startHandle:ClosePicker(true)
            popup.endHandle:ClosePicker(true)
            popup:Close()
        end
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
