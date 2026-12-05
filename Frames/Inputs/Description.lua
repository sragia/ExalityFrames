local _, ns = ...
---@class ExalityFrames
local EXFrames = ns.EXFrames

--[[
Basically a dummy frame to fill space in options
]]

---@class ExalityFramesDescription
local description = EXFrames:GetFrame('description')

description.pool = {}

description.Init = function(self)
    self.pool = CreateFramePool('Frame', UIParent)
end

local HORIZONTAL_PADDING = 5
local VERTICAL_PADDING = 4
local MIN_HEIGHT = 15
local TEXT_COLOR = { 0.65, 0.63, 0.64, 1 }

local function ConfigureFrame(f)
    f:SetSize(100, MIN_HEIGHT)

    local descriptionText = f:CreateFontString(nil, 'OVERLAY')
    descriptionText:SetFont(EXFrames.assets.font.default(), 11, '')
    descriptionText:SetShadowOffset(1, -1)
    descriptionText:SetShadowColor(0, 0, 0, 1)
    descriptionText:SetTextColor(unpack(TEXT_COLOR))
    descriptionText:SetPoint('TOPLEFT', HORIZONTAL_PADDING, -VERTICAL_PADDING)
    descriptionText:SetJustifyH('LEFT')
    descriptionText:SetWordWrap(true)
    descriptionText:SetSpacing(2)
    f.descriptionText = descriptionText

    f.UpdateLayout = function(self, width)
        width = width or self:GetWidth()
        self:SetWidth(width)
        self.descriptionText:SetWidth(math.max(1, width - HORIZONTAL_PADDING * 2))
        local height = self.descriptionText:GetStringHeight() + VERTICAL_PADDING * 2
        self:SetHeight(math.max(MIN_HEIGHT, height))
    end
    f.SetFrameWidth = function(self, width)
        self:UpdateLayout(width)
    end
    f.SetOptionData = function(self, option)
        self.optionData = option
        self.descriptionText:SetText(option.label)
        self:UpdateLayout()
    end

    f.configured = true
end

---Create/Get Title element
---@param self ExalityFramesDescription
---@return Frame
description.Create = function(self)
    local f = self.pool:Acquire()
    if (not f.configured) then
        ConfigureFrame(f)
    end
    f.Destroy = function(self)
        description.pool:Release(self)
    end

    f:Show()
    return f
end

EXFrames.FrameBase.StandardizeCreate(description)
