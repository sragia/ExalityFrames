local _, ns = ...
---@class ExalityFrames
local EXFrames = ns.EXFrames

---@class ExalityFramesMenuItemOptions : {onClick: function}

---@class ExalityFramesMenuItem
local menuItem = EXFrames:GetFrame('menu-item')

menuItem.pool = {}

local COMPACT_SIZE = 30
local COMPACT_ICON_SIZE = 24
local EXPANDED_ICON_SIZE = 20
local EXPANDED_ICON_GAP = 6
local EXPANDED_ICON_NUDGE = 6
local HOVER_DURATION = 0.15
local HOVER_GLOW_ALPHA = 0.3

menuItem.COMPACT_SIZE = COMPACT_SIZE

menuItem.Init = function(self)
    self.pool = CreateFramePool('Button', UIParent)
end

local function IsSpriteIcon(spec)
    return type(spec) == 'table' and spec.texture and spec.inactive and spec.active
end

local function ApplyIconState(button, selected)
    local spec = button.iconSpec
    if not button.icon or not spec then
        return
    end
    if IsSpriteIcon(spec) then
        local coords = selected and spec.active or spec.inactive
        button.icon:SetVertexColor(1, 1, 1, 1)
        button.icon:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
    end
end

local function ApplySelectionChrome(button, selected)
    if not button.accentBar then
        return
    end
    local compact = button.__owner and button.__owner.isCompact
    if selected and not compact then
        button.accentBar:SetWidth(EXFrames:ScalePixels(2, button))
        button.accentBar:SetVertexColor(unpack(EXFrames.Theme.accent))
        button.glow:SetVertexColor(unpack(EXFrames.Theme.accent))
        button.accentBar:Show()
        button.glow:Show()
    else
        button.accentBar:Hide()
        button.glow:Hide()
    end
end

local function LayoutCompactIcon(button)
    local icon = button.icon
    icon:ClearAllPoints()
    icon:SetSize(COMPACT_ICON_SIZE, COMPACT_ICON_SIZE)
    icon:SetPoint('CENTER')
end

local function LayoutExpandedIcon(button, inset)
    local icon = button.icon
    local text = button.text
    local iconLeft = math.max(4, (inset or 8) - EXPANDED_ICON_NUDGE)
    icon:ClearAllPoints()
    icon:SetSize(EXPANDED_ICON_SIZE, EXPANDED_ICON_SIZE)
    icon:SetPoint('LEFT', button, 'LEFT', iconLeft, 0)
    text:ClearAllPoints()
    text:SetPoint('LEFT', icon, 'RIGHT', EXPANDED_ICON_GAP, 0)
    local owner = button.__owner
    if owner and owner.isExpandable then
        text:SetPoint('RIGHT', button.expand, 'LEFT', -4, 0)
    else
        text:SetPoint('RIGHT', button, 'RIGHT', -8, 0)
    end
end

local function ApplyVisual(button, r, g, b, a, glowAlpha)
    local v = button.visual
    v[1], v[2], v[3], v[4], v[5] = r, g, b, a, glowAlpha
    button.text:SetTextColor(r, g, b, a)
    if button.icon and not IsSpriteIcon(button.iconSpec) then
        button.icon:SetVertexColor(r, g, b, a)
    end
    button.hoverGlow:SetAlpha(glowAlpha)
end

local function OnVisualUpdate(button, elapsed)
    local t = math.min(button.visualProgress + elapsed / HOVER_DURATION, 1)
    button.visualProgress = t
    local from, to = button.visualFrom, button.visualTo
    ApplyVisual(button,
        from[1] + (to[1] - from[1]) * t,
        from[2] + (to[2] - from[2]) * t,
        from[3] + (to[3] - from[3]) * t,
        from[4] + (to[4] - from[4]) * t,
        from[5] + (to[5] - from[5]) * t)
    if t >= 1 then
        button:SetScript('OnUpdate', nil)
    end
end

local function ApplyTextState(button, selected, hovered, instant)
    local th = EXFrames.Theme
    local color = selected and th.white or (hovered and th.text or th.textMuted)
    local compact = button.__owner and button.__owner.isCompact
    local glowAlpha = (hovered and not selected and not compact) and HOVER_GLOW_ALPHA or 0
    if button.icon and IsSpriteIcon(button.iconSpec) then
        ApplyIconState(button, selected)
    end
    ApplySelectionChrome(button, selected)

    if instant then
        button:SetScript('OnUpdate', nil)
        ApplyVisual(button, color[1], color[2], color[3], color[4], glowAlpha)
        return
    end

    local from, to = button.visualFrom, button.visualTo
    for i = 1, 5 do
        from[i] = button.visual[i]
    end
    to[1], to[2], to[3], to[4], to[5] = color[1], color[2], color[3], color[4], glowAlpha
    button.visualProgress = 0
    button:SetScript('OnUpdate', OnVisualUpdate)
end

local function StyleButton(f, isMain)
    local th = EXFrames.Theme

    local text = f:CreateFontString(nil, 'OVERLAY')
    text:SetFont(EXFrames.assets.font.default(), 13, '')
    text:SetPoint('LEFT', 8, 0)
    text:SetJustifyH('LEFT')
    text:SetWordWrap(false)
    text:SetTextColor(unpack(th.textMuted))
    f.text = text

    local hoverGlow = f:CreateTexture(nil, 'ARTWORK', nil, -1)
    hoverGlow:SetTexture(EXFrames.assets.textures.splitOptions.glow)
    hoverGlow:SetVertexColor(1, 1, 1, 1)
    hoverGlow:SetAllPoints()
    hoverGlow:SetAlpha(0)
    f.hoverGlow = hoverGlow

    f.visual = { th.textMuted[1], th.textMuted[2], th.textMuted[3], th.textMuted[4], 0 }
    f.visualFrom = {}
    f.visualTo = {}
    f.visualProgress = 1

    if (isMain) then
        local accentBar = f:CreateTexture(nil, 'ARTWORK', nil, 1)
        accentBar:SetTexture(EXFrames.assets.textures.solidWhite)
        accentBar:SetSnapToPixelGrid(true)
        accentBar:SetTexelSnappingBias(0)
        accentBar:SetPoint('TOPLEFT', f, 'TOPLEFT', 0, 0)
        accentBar:SetPoint('BOTTOMLEFT', f, 'BOTTOMLEFT', 0, 0)
        accentBar:Hide()
        f.accentBar = accentBar

        local glow = f:CreateTexture(nil, 'ARTWORK', nil, 0)
        glow:SetTexture(EXFrames.assets.textures.splitOptions.glow)
        glow:SetPoint('TOPLEFT', accentBar, 'TOPRIGHT', 0, 0)
        glow:SetPoint('BOTTOMLEFT', accentBar, 'BOTTOMRIGHT', 0, 0)
        glow:SetPoint('RIGHT', f, 'RIGHT', 0, 0)
        glow:Hide()
        f.glow = glow

        local icon = f:CreateTexture(nil, 'OVERLAY')
        icon:SetSize(COMPACT_ICON_SIZE, COMPACT_ICON_SIZE)
        icon:SetPoint('CENTER')
        icon:SetVertexColor(unpack(th.textMuted))
        icon:Hide()
        icon:SetAlpha(0)
        f.icon = icon

        local expand = CreateFrame('Button', nil, f)
        expand:SetPropagateMouseClicks(true)
        expand:SetPropagateMouseMotion(true)
        expand:EnableMouse(false)
        expand:SetSize(16, 16)
        expand:SetPoint('RIGHT', -4, 0)

        local expandIcon = expand:CreateTexture(nil, 'ARTWORK')
        expandIcon:SetTexture(EXFrames.assets.textures.icon.chevronDown)
        expandIcon:SetSize(8, 8)
        expandIcon:SetPoint('CENTER')
        expandIcon:SetVertexColor(unpack(th.textMuted))
        expandIcon:SetRotation(math.rad(-90))
        expand.icon = expandIcon

        f.expand = expand
        expand:Hide()
        text:SetPoint('RIGHT', expand, 'LEFT', -4, 0)
    else
        text:SetPoint('RIGHT', -8, 0)
    end

    f:SetScript('OnEnter', function(self)
        local selected = (self.__owner and self.__owner.main == self) and self.__owner.isSelected or self.isSelected
        ApplyTextState(self, selected, true)

        local owner = self.__owner
        if (owner and owner.isCompact and owner.tooltipText) then
            if (not owner.tooltip) then
                owner.tooltip = EXFrames:GetFrame('tooltip'):Create(self, { text = owner.tooltipText })
            else
                owner.tooltip:SetText(owner.tooltipText)
            end
            owner.tooltip:ShowTooltip()
        end
    end)

    f:SetScript('OnLeave', function(self)
        local selected = (self.__owner and self.__owner.main == self) and self.__owner.isSelected or self.isSelected
        ApplyTextState(self, selected, false)

        local owner = self.__owner
        if (owner and owner.tooltip) then
            owner.tooltip:HideTooltip()
        end
    end)
end

local function CollapseSubButtons(f)
    for _, btn in ipairs(f.subButtons) do
        btn:ClearPoint('TOPLEFT')
        btn:Hide()
        btn.onClick = nil
    end
    f.isExpanded = false
end

local function ApplyCompactLayout(f, compact)
    if (compact) then
        CollapseSubButtons(f)
        f:SetSize(COMPACT_SIZE, COMPACT_SIZE)
        f.main:SetSize(COMPACT_SIZE, COMPACT_SIZE)
        f.main:ClearAllPoints()
        f.main:SetAllPoints()
        f.main.expand:Hide()
        f.main.text:Hide()
        f.main.icon:Show()
        f.main.icon:SetAlpha(1)
        f.main.text:SetAlpha(0)
        LayoutCompactIcon(f.main)
    else
        f:SetHeight(30)
        f.main:SetHeight(30)
        f.main:ClearAllPoints()
        f.main:SetPoint('TOPLEFT')
        f.main:SetPoint('RIGHT')
        f.main.text:Show()
        f.main.text:SetAlpha(1)
        f.main.icon:Show()
        f.main.icon:SetAlpha(1)
        LayoutExpandedIcon(f.main, f.labelInset)
        if (f.isExpandable) then
            f.main.expand:Show()
        end
    end
    ApplyTextState(f.main, f.isSelected, false, true)
end

local function ConfigureFrame(f)
    EXFrames.utils.addObserver(f)
    f.isSelected = false
    f.isExpanded = false
    f.isExpandable = false
    f.isCompact = false
    f.subMenuItems = {}
    f.subButtons = {}
    f.data = nil
    f.tooltipText = nil
    f.tooltip = nil
    f._navModule = nil

    local mainButton = CreateFrame('Button', nil, f)
    mainButton:SetHeight(30)
    mainButton:SetPoint('TOPLEFT')
    mainButton:SetPoint('RIGHT')
    StyleButton(mainButton, true)
    f.main = mainButton
    mainButton.__owner = f

    mainButton:SetScript('OnClick', function(self)
        if (self.__owner.onClick) then
            self.__owner:onClick(self.__owner)
        end

        if (self.__owner.isExpandable) then
            self.__owner:SetValue('isExpanded', not self.__owner.isExpanded)
        end

        EXFrames:Callback('menuItemClick')
    end)

    f.SetText = function(self, text)
        self.main.text:SetText(text)
        self.tooltipText = text
    end

    f.SetLabelInset = function(self, inset)
        self.labelInset = inset or 8
        if not self.isCompact then
            LayoutExpandedIcon(self.main, self.labelInset)
        end
    end

    f.SetIcon = function(self, icon)
        self.main.iconSpec = icon
        if IsSpriteIcon(icon) then
            self.main.icon:SetTexture(icon.texture)
            ApplyIconState(self.main, self.isSelected)
        else
            self.main.icon:SetTexture(icon)
            self.main.icon:SetTexCoord(0, 1, 0, 1)
            self.main.icon:SetVertexColor(unpack(self.main.visual, 1, 4))
        end
        self.main.icon:Show()
        self.main.icon:SetAlpha(1)
        if (self.isCompact) then
            self.main.text:Hide()
            LayoutCompactIcon(self.main)
        else
            LayoutExpandedIcon(self.main, self.labelInset)
        end
    end

    f.IsCompact = function(self)
        return self.isCompact
    end

    f.SetCompact = function(self, compact)
        if (self.isCompact == compact) then
            return
        end
        self.isCompact = compact
        ApplyCompactLayout(self, compact)
    end

    f.SetSelected = function(self, value)
        if (self.isExpandable and not self.isCompact) then
            local found = false
            for _, btn in ipairs(self.subButtons) do
                local eq = btn.data:GetName() == value
                btn:SetValue('isSelected', eq)
                if (eq) then
                    self:SetValue('isSelected', true)
                    found = true
                end
            end
            if (not found) then
                self:SetValue('isSelected', false)
            end
        elseif (self.isExpandable and self.isCompact and self._navModule and self._navModule.subMenu) then
            local found = false
            for _, sub in ipairs(self._navModule.subMenu) do
                if (sub.data and sub.data:GetName() == value) then
                    found = true
                    break
                end
            end
            self:SetValue('isSelected', found)
        else
            self:SetValue('isSelected', self.data and self.data:GetName() == value)
        end
    end

    local function CreateSubButton(f)
        local subButton = CreateFrame('Button', nil, f)
        EXFrames.utils.addObserver(subButton)
        subButton.data = {}
        subButton:SetHeight(30)
        subButton:SetPoint('RIGHT')
        StyleButton(subButton, false)
        subButton.__owner = f
        subButton.onClick = nil
        subButton.isSelected = false

        subButton:Observe('isSelected', function(selected, wasSelected, _, self)
            if selected == wasSelected then
                return
            end
            local hovered = self:IsMouseOver()
            ApplyTextState(self, selected, hovered, not hovered)
        end)

        subButton:SetScript('OnClick', function(self)
            if (self.onClick) then
                self:onClick()
            end
            EXFrames:Callback('menuItemClick')
        end)

        return subButton
    end

    f.Expand = function(self)
        for _, btn in ipairs(self.subButtons) do
            btn:ClearPoint('TOPLEFT')
            btn.onClick = nil
        end
        table.sort(self.subMenuItems, function(a, b) return a.order < b.order end)

        for idx, item in ipairs(self.subMenuItems) do
            if (not self.subButtons[idx]) then
                self.subButtons[idx] = CreateSubButton(self)
            end
            self.subButtons[idx]:Show()
            self.subButtons[idx].text:SetText(item.name)
            self.subButtons[idx].onClick = item.onClick
            self.subButtons[idx].data = item.data
            ApplyTextState(self.subButtons[idx], self.subButtons[idx].isSelected, false, true)

            local prev = self.subButtons[idx - 1]
            if (prev) then
                self.subButtons[idx]:SetPoint('TOPLEFT', prev, 'BOTTOMLEFT', 0, -3)
            else
                self.subButtons[idx]:SetPoint('TOPLEFT', self.main, 'BOTTOMLEFT', 15, -3)
            end
        end

        self:SetHeight(30 * (#self.subMenuItems + 1) + (#self.subMenuItems) * 3)
    end

    f.Collapse = function(self)
        CollapseSubButtons(self)
        if (self.isCompact) then
            self:SetSize(COMPACT_SIZE, COMPACT_SIZE)
        else
            self:SetHeight(30)
        end
    end

    f.SetExpandable = function(self, expandable)
        self.isExpandable = expandable
        if not self.isCompact then
            LayoutExpandedIcon(self.main, self.labelInset)
        end
        if (not self.isCompact) then
            self.main.expand:SetShown(expandable)
        end
    end

    f:Observe('isSelected', function(selected, wasSelected, _, self)
        if selected == wasSelected then
            return
        end
        local hovered = self.main:IsMouseOver()
        ApplyTextState(self.main, selected, hovered, not hovered)
    end)

    f:Observe('isExpanded', function(expanded, _, _, self)
        if (self.isCompact) then
            return
        end
        if (expanded) then
            self:Expand()
            self.main.expand.icon:SetRotation(0)
        else
            self:Collapse()
            self.main.expand.icon:SetRotation(math.rad(-90))
        end
    end)

    f.SetSubMenuItems = function(self, items)
        self.subMenuItems = items
    end

    f.SetOnClick = function(self, onClick)
        self.onClick = onClick
    end

    f.SetData = function(self, data)
        self.data = data
    end

    f:SetHeight(30)

    f.configured = true
end

---@param self ExalityFramesMenuItem
---@param parent Frame
---@return Frame
menuItem.Create = function(self, parent)
    local f = self.pool:Acquire()
    if (not f.configured) then
        ConfigureFrame(f)
    end

    f.Destroy = function(self)
        if (self.tooltip) then
            self.tooltip:HideTooltip()
            self.tooltip = nil
        end
        self.data = nil
        self._navModule = nil
        menuItem.pool:Release(self)
    end

    if (parent) then
        f:SetParent(parent)
    else
        f:SetParent(nil)
    end

    if (f.configured) then
        f.isExpandable = false
        f.isExpanded = false
        f.isSelected = false
        f.onClick = nil
        f._navModule = nil
        if f.main.expand then
            f.main.expand:Hide()
            f.main.expand.icon:SetRotation(math.rad(-90))
        end
        ApplyTextState(f.main, false, false, true)
        if (f.isCompact) then
            f.isCompact = false
            ApplyCompactLayout(f, false)
        end
        if (f.tooltip) then
            f.tooltip:HideTooltip()
            f.tooltip = nil
        end
    end

    f:Show()
    return f
end

EXFrames.FrameBase.StandardizeCreate(menuItem, 'parent-only')
