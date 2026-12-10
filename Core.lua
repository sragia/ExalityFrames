local addonName, ns = ...

---@class ExalityFrames
ns.EXFrames = {}

local BASE_PATH = 'Interface\\Addons\\' .. addonName .. '\\ExalityFrames\\'

local initIndx = 0
ns.EXFrames.frames = {}

ns.EXFrames.config = {}

ns.EXFrames.pixelPerfectBackdrops = {}
ns.EXFrames.inputBorders = {}
ns.EXFrames.panelChromeFrames = {}

local function resolveScale(region)
  if region and region.GetEffectiveScale then
    return region:GetEffectiveScale()
  end
  return UIParent:GetEffectiveScale()
end

local function toPhysicalPixels(value, scale)
  return Round(value * scale / PixelUtil.GetPixelToUIUnitFactor())
end

local function fromPhysicalPixels(pixels, scale)
  return pixels * PixelUtil.GetPixelToUIUnitFactor() / scale
end

local ANCHOR_COORDS = {
  TOPLEFT = function(left, bottom, width, height)
    return left, bottom + height
  end,
  TOP = function(left, bottom, width, height)
    return left + width * 0.5, bottom + height
  end,
  TOPRIGHT = function(left, bottom, width, height)
    return left + width, bottom + height
  end,
  LEFT = function(left, bottom, width, height)
    return left, bottom + height * 0.5
  end,
  CENTER = function(left, bottom, width, height)
    return left + width * 0.5, bottom + height * 0.5
  end,
  RIGHT = function(left, bottom, width, height)
    return left + width, bottom + height * 0.5
  end,
  BOTTOMLEFT = function(left, bottom, width, height)
    return left, bottom
  end,
  BOTTOM = function(left, bottom, width, height)
    return left + width * 0.5, bottom
  end,
  BOTTOMRIGHT = function(left, bottom, width, height)
    return left + width, bottom
  end,
}

local function getAnchorCoord(left, bottom, width, height, anchor)
  local fn = ANCHOR_COORDS[anchor]
  if not fn then
    return left, bottom
  end
  return fn(left, bottom, width, height)
end

local function getRelativeAnchorCoord(relativeTo, relativePoint)
  local left, bottom, width, height = relativeTo:GetRect()
  if not left or not bottom or not width or not height then
    return 0, 0
  end
  return getAnchorCoord(left, bottom, width, height, relativePoint)
end

---Snap a UI-unit value to the nearest physical pixel. Override via config.scalePixel.
ns.EXFrames.ScalePixel = function(self, value, region, minPixels)
  if self.config.scalePixel then
    return self.config.scalePixel(value, region, minPixels)
  end
  return PixelUtil.GetNearestPixelSize(value, resolveScale(region), minPixels)
end

---Convert a desired physical pixel count into exact UI units.
ns.EXFrames.ScalePixels = function(self, pixelCount, region)
  local scale = resolveScale(region)
  return fromPhysicalPixels(pixelCount, scale)
end

---Align a frame's screen rect to the physical pixel grid. Override via config.snapFrame.
ns.EXFrames.SnapFrameToPixels = function(self, frame)
  if self.config.snapFrame then
    return self.config.snapFrame(frame)
  end

  local point, relativeTo, relativePoint = frame:GetPoint(1)
  if not point then
    return
  end
  relativeTo = relativeTo or UIParent
  relativePoint = relativePoint or point

  local scale = resolveScale(frame)
  local left = frame:GetLeft()
  local bottom = frame:GetBottom()
  local width = frame:GetWidth()
  local height = frame:GetHeight()
  if not left or not bottom or not width or not height then
    return
  end

  local pxLeft = toPhysicalPixels(left, scale)
  local pxBottom = toPhysicalPixels(bottom, scale)
  local pxRight = toPhysicalPixels(left + width, scale)
  local pxTop = toPhysicalPixels(bottom + height, scale)

  if pxRight <= pxLeft then
    pxRight = pxLeft + 1
  end
  if pxTop <= pxBottom then
    pxTop = pxBottom + 1
  end

  local newWidth = fromPhysicalPixels(pxRight - pxLeft, scale)
  local newHeight = fromPhysicalPixels(pxTop - pxBottom, scale)
  local newLeft = fromPhysicalPixels(pxLeft, scale)
  local newBottom = fromPhysicalPixels(pxBottom, scale)

  frame:SetSize(newWidth, newHeight)

  local frameX, frameY = getAnchorCoord(newLeft, newBottom, newWidth, newHeight, point)
  local relX, relY = getRelativeAnchorCoord(relativeTo, relativePoint)

  frame:ClearAllPoints()
  frame:SetPoint(point, relativeTo, relativePoint, frameX - relX, frameY - relY)
end

ns.EXFrames.RegisterPixelPerfectBackdrop = function(self, frame, borderSize)
  borderSize = borderSize or 1
  table.insert(self.pixelPerfectBackdrops, { frame = frame, borderSize = borderSize })
  frame:SetBackdrop(self.assets.backdrop.pixelPerfect(borderSize, frame))
end

ns.EXFrames.RefreshPixelPerfect = function(self)
  for i = #self.pixelPerfectBackdrops, 1, -1 do
    local entry = self.pixelPerfectBackdrops[i]
    if entry.frame and entry.frame.SetBackdrop then
      if entry.frame:GetNumPoints() == 1 and not entry.frame.windowId then
        self:SnapFrameToPixels(entry.frame)
      end
      local bgR, bgG, bgB, bgA = entry.frame:GetBackdropColor()
      local borderR, borderG, borderB, borderA = entry.frame:GetBackdropBorderColor()
      entry.frame:SetBackdrop(self.assets.backdrop.pixelPerfect(entry.borderSize, entry.frame))
      if bgR then
        entry.frame:SetBackdropColor(bgR, bgG, bgB, bgA)
      end
      if borderR then
        entry.frame:SetBackdropBorderColor(borderR, borderG, borderB, borderA)
      end
    else
      table.remove(self.pixelPerfectBackdrops, i)
    end
  end
  self:RefreshInputBorders()
  for i = #self.panelChromeFrames, 1, -1 do
    local frame = self.panelChromeFrames[i]
    if frame and frame.PPBorder and frame.IsShown and frame:IsShown() then
      frame.PPBorder:SetBorderThickness(frame.PPBorder.thicknessPixels or 1)
    else
      table.remove(self.panelChromeFrames, i)
    end
  end
end

local function configureBorderTexture(texture)
  texture:SetSnapToPixelGrid(true)
  texture:SetTexelSnappingBias(0)
end

local function applyBorderThickness(border, thickness, region)
  local size = ns.EXFrames:ScalePixels(thickness, region)
  local frame = border.anchor

  border.Top:ClearAllPoints()
  border.Top:SetHeight(size)
  border.Top:SetSnapToPixelGrid(false)
  border.Top:SetPoint('TOPLEFT', frame, 'TOPLEFT', 0, 0)
  border.Top:SetPoint('TOPRIGHT', frame, 'TOPRIGHT', 0, 0)

  border.Bottom:ClearAllPoints()
  border.Bottom:SetHeight(size)
  border.Bottom:SetSnapToPixelGrid(false)
  local bottomOffset = 0
  if border.outwardBottom ~= false then
    bottomOffset = -ns.EXFrames:ScalePixels(1, region)
  end
  border.Bottom:SetPoint('BOTTOMLEFT', frame, 'BOTTOMLEFT', 0, bottomOffset)
  border.Bottom:SetPoint('BOTTOMRIGHT', frame, 'BOTTOMRIGHT', 0, bottomOffset)

  border.Left:ClearAllPoints()
  border.Left:SetWidth(size)
  border.Left:SetSnapToPixelGrid(false)
  border.Left:SetPoint('TOPLEFT', frame, 'TOPLEFT', 0, 0)
  border.Left:SetPoint('BOTTOMLEFT', frame, 'BOTTOMLEFT', 0, 0)

  border.Right:ClearAllPoints()
  border.Right:SetWidth(size)
  border.Right:SetSnapToPixelGrid(false)
  border.Right:SetPoint('TOPRIGHT', frame, 'TOPRIGHT', 0, 0)
  border.Right:SetPoint('BOTTOMRIGHT', frame, 'BOTTOMRIGHT', 0, 0)
end

---Create a 1px-style border from four textures on the frame.
---@param options? { layer?: string, outwardBottom?: boolean }
ns.EXFrames.AddPixelPerfectBorder = function(self, frame, thickness, options)
  thickness = thickness or 1
  options = options or {}
  local layer = options.layer or 'BORDER'
  local solid = (self.assets and self.assets.textures and self.assets.textures.solidWhite)
    or 'Interface\\Buttons\\WHITE8X8.blp'

  local border = {
    anchor = frame,
    thicknessPixels = thickness,
    outwardBottom = options.outwardBottom,
  }

  border.Top = frame:CreateTexture(nil, layer, nil, 1)
  border.Top:SetTexture(solid)
  configureBorderTexture(border.Top)

  border.Bottom = frame:CreateTexture(nil, layer, nil, 2)
  border.Bottom:SetTexture(solid)
  configureBorderTexture(border.Bottom)

  border.Left = frame:CreateTexture(nil, layer, nil, 3)
  border.Left:SetTexture(solid)
  configureBorderTexture(border.Left)

  border.Right = frame:CreateTexture(nil, layer, nil, 4)
  border.Right:SetTexture(solid)
  configureBorderTexture(border.Right)

  applyBorderThickness(border, thickness, frame)

  border.SetBorderColor = function(selfBorder, r, g, b, a)
    selfBorder.Top:SetVertexColor(r, g, b, a)
    selfBorder.Bottom:SetVertexColor(r, g, b, a)
    selfBorder.Left:SetVertexColor(r, g, b, a)
    selfBorder.Right:SetVertexColor(r, g, b, a)
  end

  border.SetBorderThickness = function(selfBorder, nextThickness)
    selfBorder.thicknessPixels = nextThickness or selfBorder.thicknessPixels or 1
    applyBorderThickness(selfBorder, selfBorder.thicknessPixels, selfBorder.anchor)
  end

  border.Show = function(selfBorder)
    selfBorder.Top:Show()
    selfBorder.Bottom:Show()
    selfBorder.Left:Show()
    selfBorder.Right:Show()
  end

  border.Hide = function(selfBorder)
    selfBorder.Top:Hide()
    selfBorder.Bottom:Hide()
    selfBorder.Left:Hide()
    selfBorder.Right:Hide()
  end

  return border
end

ns.EXFrames.ApplyInputBorder = function(self, frame, borderSize)
  borderSize = borderSize or 1
  if not frame.PPBorder then
    if self.config.addPixelPerfectBorder then
      frame.PPBorder = self.config.addPixelPerfectBorder(frame, borderSize, { register = false })
    else
      frame.PPBorder = self:AddPixelPerfectBorder(frame, borderSize)
    end
    if frame.PPBorder then
      table.insert(self.inputBorders, frame)
    end
  end
  if frame.PPBorder then
    frame.PPBorder:SetBorderThickness(borderSize)
    frame.PPBorder:SetBorderColor(unpack(self.Theme.border))
  end
  if not frame.SetInputBorderActive then
    local theme = self.Theme
    frame.SetInputBorderActive = function(activeFrame, active)
      if not activeFrame.PPBorder then return end
      if active then
        activeFrame.PPBorder:SetBorderColor(unpack(theme.accent))
      else
        activeFrame.PPBorder:SetBorderColor(unpack(theme.border))
      end
    end
  end
  return frame.PPBorder
end

local function AddCornerMask(texture, corner, parent, ...)
  local mask = parent:CreateMaskTexture()
  mask:SetTexture(texture, 'CLAMPTOBLACKADDITIVE', 'CLAMPTOBLACKADDITIVE')
  mask:SetTextureSliceMargins(corner, corner, corner, corner)
  mask:SetTextureSliceMode(Enum.UITextureSliceMode.Stretched)
  mask:SetAllPoints(parent)
  for i = 1, select('#', ...) do
    select(i, ...):AddMaskTexture(mask)
  end
  return mask
end

-- Rounds the corners (5px) of the given textures to the parent's rect
ns.EXFrames.AddRoundedMask = function(self, parent, ...)
  return AddCornerMask(self.assets.textures.generic.bg5, 5, parent, ...)
end

-- Same as AddRoundedMask with 3px corners, for small swatches
ns.EXFrames.AddSmallRoundedMask = function(self, parent, ...)
  return AddCornerMask(self.assets.textures.generic.bg3, 3, parent, ...)
end

-- Rounded (5px) popup background with a soft shadow outside the frame and a border on top
ns.EXFrames.ApplyPopupChrome = function(self, frame)
  local generic = self.assets.textures.generic
  local shadow, corner = 7, 5

  local bg = frame:CreateTexture(nil, 'BACKGROUND')
  bg:SetPoint('TOPLEFT', -shadow, shadow)
  bg:SetPoint('BOTTOMRIGHT', shadow, -shadow)
  bg:SetTexture(generic.shadowBg5)
  bg:SetTextureSliceMargins(shadow + corner, shadow + corner, shadow + corner, shadow + corner)
  bg:SetTextureSliceMode(Enum.UITextureSliceMode.Stretched)
  bg:SetVertexColor(unpack(self.Theme.backgroundDeep))

  local border = frame:CreateTexture(nil, 'BORDER')
  border:SetAllPoints()
  border:SetTexture(generic.border5)
  border:SetTextureSliceMargins(corner + 1, corner + 1, corner + 1, corner + 1)
  border:SetTextureSliceMode(Enum.UITextureSliceMode.Stretched)
  border:SetVertexColor(unpack(self.Theme.border))

  frame.PopupBg, frame.PopupBorder = bg, border
end

---@param options? { fillColor?: number[], borderColor?: number[], borderSize?: number, borderShown?: boolean, fillKey?: string }
ns.EXFrames.ApplyPanelChrome = function(self, frame, options)
  options = options or {}
  local solid = (self.assets and self.assets.textures and self.assets.textures.solidWhite)
    or 'Interface\\Buttons\\WHITE8X8.blp'
  local fillKey = options.fillKey or 'PanelFill'

  if not frame[fillKey] then
    local fill = frame:CreateTexture(nil, 'BACKGROUND')
    fill:SetTexture(solid)
    fill:SetAllPoints()
    frame[fillKey] = fill
    frame.Texture = fill
  end

  for i = #self.inputBorders, 1, -1 do
    if self.inputBorders[i] == frame then
      table.remove(self.inputBorders, i)
    end
  end

  local borderSize = options.borderSize or 1
  if not frame.PPBorder then
    if self.config.addPixelPerfectBorder then
      frame.PPBorder = self.config.addPixelPerfectBorder(frame, borderSize, { register = false })
    else
      frame.PPBorder = self:AddPixelPerfectBorder(frame, borderSize)
    end
  end
  if frame.PPBorder then
    frame.PPBorder:SetBorderThickness(borderSize)
    frame.PPBorder:SetBorderColor(unpack(self.Theme.border))
  end
  frame._panelChrome = true
  if not frame._panelChromeRegistered then
    table.insert(self.panelChromeFrames, frame)
    frame._panelChromeRegistered = true
  end

  frame._panelChromeFillKey = fillKey
  frame.SetPanelFillColor = function(activeFrame, r, g, b, a)
    a = a or 1
    local key = activeFrame._panelChromeFillKey or 'PanelFill'
    local tex = activeFrame[key] or activeFrame.PanelFill or activeFrame.Texture
    if tex then
      tex:SetVertexColor(r, g, b, a)
      tex:SetShown(a > 0)
    end
  end

  frame.SetPanelBorderColor = function(activeFrame, r, g, b, a)
    if not activeFrame.PPBorder then
      return
    end
    a = a or 1
    activeFrame.PPBorder:SetBorderColor(r, g, b, a)
    if a > 0 then
      activeFrame.PPBorder:Show()
    else
      activeFrame.PPBorder:Hide()
    end
  end

  frame.SetPanelBorderShown = function(activeFrame, shown)
    if not activeFrame.PPBorder then
      return
    end
    if shown then
      activeFrame.PPBorder:Show()
    else
      activeFrame.PPBorder:Hide()
    end
  end

  if options.fillColor then
    frame:SetPanelFillColor(unpack(options.fillColor))
  end
  if options.borderColor then
    frame:SetPanelBorderColor(unpack(options.borderColor))
  end
  if options.borderShown == false then
    frame:SetPanelBorderShown(false)
  elseif options.borderShown ~= false and frame.PPBorder then
    frame.PPBorder:Show()
  end

  return frame
end

ns.EXFrames.RefreshInputBorders = function(self)
  for i = #self.inputBorders, 1, -1 do
    local frame = self.inputBorders[i]
    if frame and frame.PPBorder then
      if frame:GetNumPoints() == 1 and not frame._panelChrome and not frame.windowId then
        self:SnapFrameToPixels(frame)
      end
      frame.PPBorder:SetBorderThickness(frame.PPBorder.thicknessPixels or 1)
    else
      table.remove(self.inputBorders, i)
    end
  end
end

-- Color palette. Override per-project with EXFrames:SetTheme().
ns.EXFrames.Theme = {
  white           = { 237 / 255, 237 / 255, 237 / 255, 1 }, -- #ededed
  backgroundLight = { 36 / 255, 31 / 255, 32 / 255, 1 },    -- #332b2d
  background      = { 25 / 255, 21 / 255, 22 / 255, 1 },    -- #191516  main window bg
  backgroundDeep  = { 0.059, 0.059, 0.059, 1 },             -- #0f0f0f  deepest dark
  backgroundPanel = { 40 / 255, 34 / 255, 35 / 255, 0.4 },  -- #282223  panels / header
  accent          = { 0.671, 0.137, 0.275, 1 },             -- #AB2346
  accentLight     = { 0.906, 0.200, 0.380, 1 },             -- #e73361
  accentDark      = { 135 / 255, 24 / 255, 51 / 255, 1 },   -- #871833
  border          = { 0.161, 0.133, 0.141, 1 },             -- #292224
  borderActive    = { 245 / 255, 7 / 255, 68 / 255, 1 },    -- #f50744  selected border
  text            = { 0.933, 0.933, 0.933, 1 },             -- #EEEEEE
  textMuted       = { 0.357, 0.384, 0.431, 1 },             -- #5b626e
  danger          = { 0.502, 0.067, 0.000, 1 },             -- close / destructive
  dangerHover     = { 0.671, 0.090, 0.000, 1 },
  dangerDark      = { 0.341, 0.039, 0.000, 1 },
  success         = { 0.173, 0.569, 0.000, 1 },
  successDark     = { 0.125, 0.412, 0.000, 1 },
  inProgress      = { 242 / 255, 109 / 255, 0, 1 },      -- #f26d00
  faded           = { 28 / 255, 28 / 255, 28 / 255, 1 }, -- #1c1c1c
  gray            = { 74 / 255, 61 / 255, 65 / 255, 1 }, -- #4a3d41
}

ns.EXFrames.SetTheme = function(self, overrides)
  for k, v in pairs(overrides) do
    self.Theme[k] = v
  end
end

ns.EXFrames.GetFrame = function(self, id)
  if (not self.frames[id]) then
    initIndx = initIndx + 1
    self.frames[id] = {
      _index = initIndx
    }
  end

  return self.frames[id]
end

ns.EXFrames.InitFrames = function(self)
  for _, frame in self.utils.spairs(self.frames, function(t, a, b) return t[a]._index < t[b]._index end) do
    if (frame.Init) then
      frame:Init()
    end
  end
end

---@param self ExalityFrames
---Host addons should mainly pass branding here (logo/font). Pixel helpers are built-in;
---optional overrides: scalePixel, snapFrame, addPixelPerfectBorder. Colors via SetTheme().
---@param config {logoPath?: string, defaultFontPath?: string, scalePixel?: function, snapFrame?: function, addPixelPerfectBorder?: function, persistentStore?: table|fun(): table}
ns.EXFrames.Configure = function(self, config)
  self.config = config or {}
  if self.config.persistentStore then
    self.persistentStore = self.config.persistentStore
  end
end

---Table, or a function that returns one, living in the host addon's SavedVariables.
---Recent colors are stored on that table under `exalityFramesRecentColors`.
---@param store table|fun(): table
ns.EXFrames.SetPersistentStore = function(self, store)
  self.persistentStore = store
end

local randCharSet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789"
ns.EXFrames.utils = {
  spairs = function(t, order)
    -- collect the keys
    local keys = {}
    for k in pairs(t) do
      keys[#keys + 1] = k
    end

    -- if order function given, sort by it by passing the table and keys a, b,
    -- otherwise just sort the keys
    if order then
      table.sort(
        keys,
        function(a, b)
          return order(t, a, b)
        end
      )
    else
      table.sort(keys)
    end

    -- return the iterator function
    local i = 0
    return function()
      i = i + 1
      if keys[i] then
        return keys[i], t[keys[i]]
      end
    end
  end,
  generateRandomString = function(length)
    length = length or 10
    local output = ""
    for i = 1, length do
      local rand = math.random(#randCharSet)
      output = output .. string.sub(randCharSet, rand, rand)
    end
    return output
  end,
  animation = {
    getAnimationGroup = function(f)
      return f:CreateAnimationGroup();
    end,
    fade = function(f, duration, from, to, ag)
      ag = ag or f:CreateAnimationGroup()
      local fade = ag:CreateAnimation('Alpha')
      fade:SetFromAlpha(from or 0)
      fade:SetToAlpha(to or 1)
      fade:SetDuration(duration or 1)
      fade:SetSmoothing((from > to) and 'OUT' or 'IN')
      local finishScript = ag:GetScript('OnFinished')
      ag:SetScript(
        'OnFinished',
        function(...)
          if (finishScript) then finishScript(...) end
          f:SetAlpha(to)
        end
      )
      return ag
    end,
    diveIn = function(f, duration, xOff, yOff, smoothing, ag)
      ag = ag or f:CreateAnimationGroup()
      local translate = ag:CreateAnimation('Translation')
      translate:SetOffset(xOff, -yOff)
      translate:SetDuration(duration)
      translate:SetSmoothing(smoothing)
      ag:SetScript('OnPlay', function()
        if (smoothing == 'OUT') then
          return
        end

        for i = 1, f:GetNumPoints() do
          local point, relativeTo, relativePoint, xOfs, yOfs = f:GetPoint(i)
          f:SetPoint(point, relativeTo, relativePoint, xOfs + xOff, yOfs + yOff)
        end
      end)
      local finishScript = ag:GetScript('OnFinished')
      ag:SetScript('OnFinished', function(...)
        if (finishScript) then finishScript(...) end

        if (smoothing == 'OUT') then
          return
        end

        for i = 1, f:GetNumPoints() do
          local point, relativeTo, relativePoint, xOfs, yOfs = f:GetPoint(i)
          f:SetPoint(point, relativeTo, relativePoint, xOfs - xOff, yOfs - yOff)
        end
      end)

      return ag
    end,
    slideIn = function(f, xOff, yOff, duration)
      local group = f.exfSlideIn
      if not group then
        group = f:CreateAnimationGroup()
        group.offset = group:CreateAnimation('Translation')
        group.offset:SetOrder(1)
        group.offset:SetDuration(0)
        local hide = group:CreateAnimation('Alpha')
        hide:SetOrder(1)
        hide:SetFromAlpha(0)
        hide:SetToAlpha(0)
        hide:SetDuration(0)
        group.move = group:CreateAnimation('Translation')
        group.move:SetOrder(2)
        group.move:SetSmoothing('OUT')
        group.fade = group:CreateAnimation('Alpha')
        group.fade:SetOrder(2)
        group.fade:SetFromAlpha(0)
        group.fade:SetToAlpha(1)
        group.fade:SetSmoothing('OUT')
        f.exfSlideIn = group
      end
      group:Stop()
      group.offset:SetOffset(xOff, yOff)
      group.move:SetOffset(-xOff, -yOff)
      group.move:SetDuration(duration)
      group.fade:SetDuration(duration)
      group:Play()
      return group
    end,
    move = function(f, duration, xOff, yOff, ag)
      ag = ag or f:CreateAnimationGroup()
      local translate = ag:CreateAnimation('Translation')
      translate:SetOffset(xOff, yOff)
      translate:SetDuration(duration)
      local finishScript = ag:GetScript('OnFinished')
      ag:SetScript('OnFinished', function(...)
        if (finishScript) then finishScript(...) end

        for i = 1, f:GetNumPoints() do
          local point, relativeTo, relativePoint, xOfs, yOfs = f:GetPoint(i)
          f:SetPoint(point, relativeTo, relativePoint, xOfs + xOff, yOfs + yOff)
        end
      end)

      return ag
    end,
    lerpSize = function(frame, duration, toW, toH, onFinished, onUpdate)
      local fromW = frame:GetWidth()
      local fromH = frame:GetHeight()
      local elapsed = 0
      local point, relativeTo, relativePoint, xOfs, yOfs = frame:GetPoint(1)
      local startX = xOfs or 0
      local startY = yOfs or 0

      frame:SetScript('OnUpdate', function(self, dt)
        elapsed = elapsed + dt
        local t = math.min(elapsed / duration, 1)
        local w = fromW + (toW - fromW) * t
        local h = fromH + (toH - fromH) * t

        self:SetSize(w, h)
        if (point == 'CENTER') then
          self:SetPoint(point, relativeTo, relativePoint, startX - (w - fromW) / 2, startY)
        end

        if (onUpdate) then
          onUpdate(t, w, h)
        end

        if (t >= 1) then
          self:SetScript('OnUpdate', nil)
          self:SetSize(toW, toH)
          if (point == 'CENTER') then
            self:SetPoint(point, relativeTo, relativePoint, startX - (toW - fromW) / 2, startY)
          end
          if (onFinished) then
            onFinished()
          end
        end
      end)
    end,
  },
  texture = {
    clampSliceMargins = function(left, top, right, bottom, width, height, minCenter)
      minCenter = minCenter or 1
      if (not width or not height or width <= 0 or height <= 0) then
        return left, top, right, bottom
      end

      local horizontal = left + right
      local maxHorizontal = width - minCenter
      if (horizontal > maxHorizontal and horizontal > 0) then
        local scale = maxHorizontal / horizontal
        left = left * scale
        right = right * scale
      end

      local vertical = top + bottom
      local maxVertical = height - minCenter
      if (vertical > maxVertical and vertical > 0) then
        local scale = maxVertical / vertical
        top = top * scale
        bottom = bottom * scale
      end

      return left, top, right, bottom
    end,
    applySlice = function(tex, margins, region, sliceMode)
      local left, top, right, bottom

      -- Support both static numbers and dynamic functions
      if (type(margins) == 'function') then
        -- Call the function with width and height to get adaptive margins
        margins = margins(region:GetWidth(), region:GetHeight())
      end

      if (type(margins) == 'number') then
        left, top, right, bottom = margins, margins, margins, margins
      else
        left, top, right, bottom = margins[1], margins[2], margins[3], margins[4]
      end

      left, top, right, bottom = ns.EXFrames.utils.texture.clampSliceMargins(
        left, top, right, bottom,
        region:GetWidth(),
        region:GetHeight()
      )

      tex:SetTextureSliceMargins(left, top, right, bottom)
      if (sliceMode) then
        tex:SetTextureSliceMode(sliceMode)
      end
    end,
    bindSliceToRegion = function(region, entries)
      local function update()
        if (region:GetWidth() <= 0 or region:GetHeight() <= 0) then
          return
        end
        for _, entry in ipairs(entries) do
          ns.EXFrames.utils.texture.applySlice(entry.tex, entry.margins, region, entry.mode)
        end
      end

      region:HookScript('OnSizeChanged', update)
      region:HookScript('OnShow', update)
      update()
    end,
  },
  addObserver = function(t, force)
    if (t.observable and not force) then
      return t
    end

    t.observable = {}
    t.Observe = function(_, key, onChangeFunc)
      if (type(key) == 'table') then
        for _, k in ipairs(key) do
          t.observable[k] = t.observable[k] or {}
          table.insert(t.observable[k], onChangeFunc)
        end
      else
        t.observable[key] = t.observable[key] or {}
        table.insert(t.observable[key], onChangeFunc)
      end
    end
    t.SetValue = function(self, key, value)
      local oldValue = t[key]
      t[key] = value
      if (t.observable[key]) then
        for _, func in ipairs(t.observable[key]) do
          func(value, oldValue, key, self)
        end
      end
      if (t.observable['']) then
        for _, func in ipairs(t.observable['']) do
          func(value, oldValue, key, self)
        end
      end
    end
    t.ObserveAll = function(_, onChangeFunc)
      t.observable[''] = t.observable[''] or {}
      table.insert(t.observable[''], onChangeFunc)
    end

    t.ClearObservable = function(self)
      self.observable = {}
    end

    return t
  end,
}

ns.EXFrames.assets = {
  textures = {
    solidWhite = "Interface\\Buttons\\WHITE8X8.blp",
    solidWhiteTexture = BASE_PATH .. "Assets\\white-textured.png",
    scrollThumb = BASE_PATH .. "Assets\\scroll-thumb.png",
    scrollTrack = BASE_PATH .. "Assets\\scroll-track.png",

    -- Rounded corner 9-slice shapes (3px / 5px). shadowBg has a 7px shadow around the same shape.
    generic = {
      bg3 = BASE_PATH .. "Assets\\Generics\\3px-bg.png",
      bg5 = BASE_PATH .. "Assets\\Generics\\5px-bg.png",
      border5 = BASE_PATH .. "Assets\\Generics\\5px-border.png",
      shadowBg5 = BASE_PATH .. "Assets\\Generics\\5px-shadow-bg.png",
    },

    -- Swap these for proper 9-slice PNGs when ready. See TEXTURE_GUIDE.md.
    ui = {
      panelBg        = BASE_PATH .. "Assets\\UI\\panel-bg.png",         -- fill,   margins 20
      panelBorder    = BASE_PATH .. "Assets\\UI\\panel-border.png",     -- border, margins 20
      buttonBg       = BASE_PATH .. "Assets\\UI\\button-bg.png",        -- fill,   margins 6
      inputBg        = BASE_PATH .. "Assets\\UI\\button-bg.png",        -- fill,   margins 40
      menuItemBg     = BASE_PATH .. "Assets\\UI\\menu-item-bg.png",     -- fill,   margins 6
      tabActive      = "Interface\\Buttons\\WHITE8X8.blp",              -- margins 12
      tabInactive    = "Interface\\Buttons\\WHITE8X8.blp",              -- margins 12
    },

    window = {
      bg = BASE_PATH .. 'Assets\\Window\\bg',
      resizeBtn = BASE_PATH .. 'Assets\\Window\\resize-btn',
      resizeBtnHighlight = BASE_PATH .. 'Assets\\Window\\resize-btn-highlight',
      mainBg = BASE_PATH .. 'Assets\\Window\\main-bg.png',
      topBar = BASE_PATH .. 'Assets\\Window\\top-bar.png',
      closeIcon = BASE_PATH .. 'Assets\\Window\\icon-close.png',
    },
    button = {
      sprite = BASE_PATH .. 'Assets\\Button\\sprite.png',
    },
    input = {
      buttonBg = BASE_PATH .. 'Assets\\Inputs\\button-bg.png',
      editBoxHover = BASE_PATH .. 'Assets\\Inputs\\editbox-hover',
      toggleBg = BASE_PATH .. 'Assets\\Inputs\\Toggle\\toggle-bg.png',
      toggleBgBorder = BASE_PATH .. 'Assets\\Inputs\\Toggle\\toggle-bg-border.png',
      toggleBorder = BASE_PATH .. 'Assets\\Inputs\\Toggle\\toggle-border.png',
      toggleOrb = BASE_PATH .. 'Assets\\Inputs\\Toggle\\toggle-orb.png',
      anchorPoint = {
        active = BASE_PATH .. 'Assets\\Inputs\\Anchor\\point-active.png',
        inactive = BASE_PATH .. 'Assets\\Inputs\\Anchor\\point-inactive.png',
      },
      checkbox = {
        base = BASE_PATH .. 'Assets\\Inputs\\Checkbox\\base.png',
        hover = BASE_PATH .. 'Assets\\Inputs\\Checkbox\\hover.png',
        mark = BASE_PATH .. 'Assets\\Inputs\\Checkbox\\mark.png',
        bg = BASE_PATH .. 'Assets\\Inputs\\Checkbox\\checkbox-bg.png',
        border = BASE_PATH .. 'Assets\\Inputs\\Checkbox\\checkbox-border.png',
        markIcon = BASE_PATH .. 'Assets\\Inputs\\Checkbox\\checkbox-mark.png',
        x = BASE_PATH .. 'Assets\\Inputs\\Checkbox\\checkbox-x.png',
      },
      colorPicker = {
        hueVertical = BASE_PATH .. 'Assets\\Inputs\\color-picker\\hue_vertical.png',
        alphaChecker = BASE_PATH .. 'Assets\\Inputs\\color-picker\\alpha_checker.png',
        marker = BASE_PATH .. 'Assets\\Inputs\\color-picker\\marker.png',
        lineSelector = BASE_PATH .. 'Assets\\Inputs\\color-picker\\line-selector.png',
        copy = BASE_PATH .. 'Assets\\Inputs\\color-picker\\copy-icon.png',
        paste = BASE_PATH .. 'Assets\\Inputs\\color-picker\\paste-icon.png',
      },
      gradient = {
        bg = BASE_PATH .. 'Assets\\Inputs\\gradient\\bg.png',
        border = BASE_PATH .. 'Assets\\Inputs\\gradient\\border.png',
        lighten = BASE_PATH .. 'Assets\\Inputs\\gradient\\lighten-icon.png',
        swap = BASE_PATH .. 'Assets\\Inputs\\gradient\\swap-icon.png',
        darken = BASE_PATH .. 'Assets\\Inputs\\gradient\\darken-icon.png',
      },
    },
    icon = {
      close = BASE_PATH .. 'Assets\\Icon\\close.png',
      chevronDown = BASE_PATH .. 'Assets\\Icon\\chevronDown',
      info = BASE_PATH .. 'Assets\\Icon\\info.png',
      eye = BASE_PATH .. 'Assets\\Icon\\eye.png',
      eyeOff = BASE_PATH .. 'Assets\\Icon\\eye-off.png',
    },
    tabs = {
      glow = BASE_PATH .. 'Assets\\Tabs\\glow-bottom.png',
      atlas = BASE_PATH .. 'Assets\\Tabs\\tabs.png',
    },
    panel = {
      background = BASE_PATH .. 'Assets\\Panel\\background.png',
      border = BASE_PATH .. 'Assets\\Panel\\border.png',
    },
    dialog = {
      sprite = BASE_PATH .. 'Assets\\dialog-sprite.png',
    },
    splitOptions = {
      glow = BASE_PATH .. 'Assets\\SplitOptions\\glow.png',
      atlas = BASE_PATH .. 'Assets\\SplitOptions\\buttons.png',
      itemIconMask = BASE_PATH .. 'Assets\\SplitOptions\\item-icon-mask.png',
      groupIconMask = BASE_PATH .. 'Assets\\SplitOptions\\group-icon-mask.png',
    },
  },
  backdrop = {
    DEFAULT = {
      bgFile = "Interface\\BUTTONS\\WHITE8X8.blp",
      edgeFile = "Interface\\BUTTONS\\WHITE8X8.blp",
      tile = false,
      tileSize = 0,
      edgeSize = 1,
      insets = { left = 0, right = 0, top = 0, bottom = 0 }
    },
    pixelPerfect = function(borderSize, region)
      borderSize = borderSize or 1
      local edge = ns.EXFrames:ScalePixels(borderSize, region)
      return {
        bgFile = "Interface\\BUTTONS\\WHITE8X8.blp",
        edgeFile = "Interface\\BUTTONS\\WHITE8X8.blp",
        tile = false,
        tileSize = 0,
        edgeSize = edge,
        insets = { left = 0, right = 0, top = 0, bottom = 0 }
      }
    end
  },
  font = {
    default = function()
      return ns.EXFrames.config.defaultFontPath or BASE_PATH .. 'Assets\\Font\\DMSans.ttf'
    end,
  }
}

local DIALOG_ATLAS_W, DIALOG_ATLAS_H = 220, 433
local DIALOG_SPRITE_RECTS = {
  background = { 10, 11, 209, 210 },
  border = { 10, 222, 209, 421 },
}

local function ApplyDialogSprite(tex, key)
  local rect = DIALOG_SPRITE_RECTS[key]
  local left, top, right, bottom = rect[1], rect[2], rect[3], rect[4]
  tex:SetTexture(ns.EXFrames.assets.textures.dialog.sprite)
  tex:SetTexCoord(left / DIALOG_ATLAS_W, (right + 1) / DIALOG_ATLAS_W, top / DIALOG_ATLAS_H, (bottom + 1) / DIALOG_ATLAS_H)
end

function ns.EXFrames:ApplyDialogArt(frame, fillColor, borderColor)
  if not frame.DialogFill then
    local fill = frame:CreateTexture(nil, 'BACKGROUND')
    fill:SetAllPoints()
    frame.DialogFill = fill
    local border = frame:CreateTexture(nil, 'BORDER')
    border:SetAllPoints()
    frame.DialogBorder = border
    ApplyDialogSprite(fill, 'background')
    ApplyDialogSprite(border, 'border')
    local sliceMode = Enum.UITextureSliceMode.Stretched
    self.utils.texture.bindSliceToRegion(frame, {
      { tex = fill, margins = 5, mode = sliceMode },
      { tex = border, margins = 5, mode = sliceMode },
    })
  end
  frame.DialogFill:SetVertexColor(unpack(fillColor or self.Theme.background))
  frame.DialogBorder:SetVertexColor(unpack(borderColor or self.Theme.border))
end

ns.EXFrames.handler = CreateFrame('Frame')
ns.EXFrames.handler:RegisterEvent('ADDON_LOADED')

ns.EXFrames.handler.eventHandlers = {
  --[[
    [event] = {
        [id] = function(event, ...)
    }
    ]]
}

ns.EXFrames.handler:SetScript('OnEvent', function(self, event, ...)
  if (event == 'ADDON_LOADED' and ... == addonName) then
    ns.EXFrames:InitFrames()
  end
end)

--- Callbacks
--[[
    {
        events = { 'event1', 'event2' },
        func = function(event, ...)
    }
]]
ns.EXFrames.callbacks = {}

ns.EXFrames.RegisterCallback = function(self, config)
  table.insert(ns.EXFrames.callbacks, config)
end

ns.EXFrames.Callback = function(self, event, ...)
  for _, callback in ipairs(self.callbacks) do
    if (FindInTable(callback.events, event)) then
      callback.func(event, ...)
    end
  end
end
