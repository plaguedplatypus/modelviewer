-- Fits sprites to the preview and supports manual zoom and pan.
local controls = require("src/ui/components/controls")
local colourPicker = require("src/ui/colourPicker")
local preview = {}
local minimumZoom, maximumZoom = 1 / 16, 16
local fallbackPreviewSize = 160
local maximumTrialSize = 4096
local wheelZoomStep = 1.25
local defaultBackground = colourPicker.defaultPreviewBackground
local backgroundColour = defaultBackground

function preview.create(parent, owner)
    local title = controls.label(parent, "Sprite preview", 0, 0, 160, controls.gold)
    title:SetWidth(-198, 1)
    local setScale, zoomBy
    local actual = controls.positionedButton(parent, "100%", 0, 0, 60, function() setScale(1) end, 24)
    actual:SetPos(-190, 0, 1, 0)
    local fit = controls.positionedButton(parent, "Fit", 0, 0, 52, function() setScale(nil) end, 24)
    fit:SetPos(-124, 0, 1, 0)
    local zoomOut = controls.positionedButton(parent, "-", 0, 0, 28, function() zoomBy(0.5) end, 24)
    zoomOut:SetPos(-66, 0, 1, 0)
    local zoomIn = controls.positionedButton(parent, "+", 0, 0, 32, function() zoomBy(2) end, 24)
    zoomIn:SetPos(-32, 0, 1, 0)

    local viewport = ui.Layer.new(parent)
    viewport:SetPos(0, 32)
    viewport:SetSize(0, -205, 1, 1)
    local background = controls.fill(viewport, backgroundColour * 256 + 255, 0, 0, 0, 0)
    background:SetSize(0, 0, 1, 1)
    local sprite = ui.Sprite.new(viewport)
    sprite.clickthrough = true
    sprite.hidden = true

    local backgroundControls = ui.Layer.new(parent)
    backgroundControls:SetPos(0, -170, 0, 1)
    backgroundControls:SetSize(0, 28, 1, 0)
    controls.label(backgroundControls, "Background", 0, 2, 88)
    local setBackground = colourPicker.swatch(owner, backgroundControls, 88, 0, 26,
        "Sprite preview background", backgroundColour, function(rgb)
            backgroundColour = rgb
            background.rgba = rgb * 256 + 255
        end)
    controls.positionedButton(backgroundControls, "Reset background", 124, 0, 132, function()
        setBackground(defaultBackground)
    end, 26)

    local message = controls.label(parent, "Select a sprite from the grid.", 0, 0, 1)
    message:SetPos(0, -132, 0, 1)
    message:SetWidth(0, 1)
    local bounds = controls.label(parent, "", 0, 0, 1)
    bounds:SetPos(0, -108, 0, 1)
    bounds:SetWidth(0, 1)
    local imageInfo = controls.label(parent, "", 0, 0, 1)
    imageInfo:SetPos(0, -84, 0, 1)
    imageInfo:SetWidth(0, 1)
    local name = controls.label(parent, "Sprite name", 0, 0, 1, controls.gold)
    name:SetPos(0, -52, 0, 1)
    name:SetWidth(0, 1)
    local setName, nameField = controls.copyField(parent, { x = 0, y = 0, width = parent.width })
    nameField:SetPos(0, -29, 0, 1)
    nameField:SetWidth(0, 1)

    local selected, drag, trialSize
    local manualScale, renderedScale
    local panX, panY = 0, 0
    local maxPanX, maxPanY = 0, 0
    local function layOutSprite()
        if not selected then return end
        local width, height = viewport.width, viewport.height
        if width < 1 or height < 1 then return end
        local size = selected.size or trialSize
        if not size then
            -- The client can draw the ID while the dimensions catalog catches up.
            local side = math.min(fallbackPreviewSize, width, height)
            sprite:SetSize(side, side)
            sprite:SetPos((width - side) // 2, (height - side) // 2)
            return
        end
        local scale = manualScale or math.min(1, width / size[1], height / size[2])
        renderedScale = selected.size and scale
        local spriteWidth = math.max(1, math.floor(size[1] * scale + 0.5))
        local spriteHeight = math.max(1, math.floor(size[2] * scale + 0.5))
        maxPanX, maxPanY = math.max(0, spriteWidth - width), math.max(0, spriteHeight - height)
        panX, panY = math.max(0, math.min(panX, maxPanX)), math.max(0, math.min(panY, maxPanY))
        sprite:SetSize(spriteWidth, spriteHeight)
        sprite:SetPos(math.max(0, (width - spriteWidth) // 2) - panX,
            math.max(0, (height - spriteHeight) // 2) - panY)
        local caption = "Original size unknown"
        if selected.size then
            controls.mark(actual, manualScale == 1)
            controls.mark(fit, manualScale == nil)
            zoomOut.enabled, zoomIn.enabled = scale > minimumZoom, scale < maximumZoom
            caption = string.format("Zoom %.0f%%", 100 * scale)
        end
        message.content = (maxPanX > 0 or maxPanY > 0) and (caption .. "  |  Drag to pan") or caption
    end

    setScale = function(scale)
        manualScale, panX, panY = scale, 0, 0
        layOutSprite()
    end

    zoomBy = function(factor)
        if not renderedScale then return end
        local nextScale = math.max(minimumZoom, math.min(maximumZoom, renderedScale * factor))
        if nextScale == renderedScale then return end
        -- Keep the point under the middle of the preview in place as the sprite grows.
        local ratio = nextScale / renderedScale
        local centerX, centerY = viewport.width / 2, viewport.height / 2
        panX = math.floor((centerX - sprite.x) * ratio - centerX + 0.5)
        panY = math.floor((centerY - sprite.y) * ratio - centerY + 0.5)
        manualScale = nextScale
        layOutSprite()
    end

    actual.enabled, fit.enabled, zoomOut.enabled, zoomIn.enabled = false, false, false, false

    -- Trial dimensions affect only the current preview. The catalog remains the source of verified sizes.
    local sizeControls = ui.Layer.new(parent)
    sizeControls:SetPos(0, -84, 0, 1)
    sizeControls:SetSize(0, 28, 1, 0)
    sizeControls.hidden = true
    local widthField, heightField
    local function applyTrialSize()
        if not selected or selected.size then return end
        local width = math.tointeger(widthField.content)
        local height = math.tointeger(heightField.content)
        if not width or not height or width < 1 or height < 1
            or width > maximumTrialSize or height > maximumTrialSize then
            message.content = "Enter width and height from 1 to " .. maximumTrialSize .. " px."
            return
        end
        trialSize, drag = { width, height }, nil
        bounds.content = string.format("ID %d  |  Preview %d x %d px", selected.id, width, height)
        setScale(1)
    end
    controls.label(sizeControls, "Width", 0, 2, 44)
    widthField = controls.input(sizeControls, {
        x = 46, y = 0, width = 52, height = 24, maxLength = 4,
        filterMode = ui.InputFieldFilterMode.NUMBERS_AS_TEXT, onSubmit = applyTrialSize,
    })
    controls.label(sizeControls, "Height", 110, 2, 49)
    heightField = controls.input(sizeControls, {
        x = 160, y = 0, width = 52, height = 24, maxLength = 4,
        filterMode = ui.InputFieldFilterMode.NUMBERS_AS_TEXT, onSubmit = applyTrialSize,
    })
    controls.positionedButton(sizeControls, "Apply size", 222, 0, 78, applyTrialSize, 24)

    viewport.clickthrough = false
    viewport:Subscribe(ui.Hook.ONRESIZE, layOutSprite)
    viewport:Subscribe(ui.Hook.ONSCROLLWHEEL, function(_, delta)
        -- Positive deltas scroll down, so decrease the preview scale.
        if delta ~= 0 then
            drag = nil
            zoomBy(wheelZoomStep ^ -delta)
        end
        return false
    end)
    viewport:Subscribe(ui.Hook.ONCLICK, function(_, x, y)
        if maxPanX > 0 or maxPanY > 0 then drag = { x = x + panX, y = y + panY } end
        return false
    end)
    viewport:Subscribe(ui.Hook.ONHOLD, function(_, x, y)
        if drag then
            panX, panY = drag.x - x, drag.y - y
            layOutSprite()
        end
        return false
    end)
    local function cancelDrag() drag = nil end
    viewport:Subscribe(ui.Hook.ONRELEASE, cancelDrag)
    viewport:Subscribe(ui.Hook.ONMOUSELEAVE, cancelDrag)

    local function select(entry)
        selected, drag, trialSize = entry, nil, nil
        local size = entry.size
        sizeControls.hidden = size ~= nil
        if not size then
            widthField.content = tostring(fallbackPreviewSize)
            heightField.content = tostring(fallbackPreviewSize)
        end
        sprite.spriteID = entry.id
        sprite.hidden = false
        if not size then
            renderedScale = nil
            maxPanX, maxPanY = 0, 0
            zoomOut.enabled, zoomIn.enabled = false, false
            controls.mark(actual, false)
            controls.mark(fit, false)
            message.content = "Scaled preview. Original size unknown."
        end
        setName(entry.name)
        actual.enabled, fit.enabled = size ~= nil, size ~= nil
        bounds.content = size and string.format("ID %d     %d x %d px", entry.id, size[1], size[2])
            or ("ID " .. entry.id)
        if size and size[7] then
            imageInfo.content = string.format("First image %d x %d px at %d, %d%s",
                size[5], size[6], size[3], size[4], size[7] > 1 and ("  |  " .. size[7] .. " images") or "")
        else
            imageInfo.content = ""
        end
        setScale(nil)
    end
    return select, cancelDrag
end

return preview
