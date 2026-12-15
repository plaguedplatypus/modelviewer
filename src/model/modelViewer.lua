-- Owns the model viewer window, its shared preview, and the camera controls.
local modelCatalog = require("src/model/catalog/modelCatalog")
local search = require("src/search")
local searchPanels = require("src/model/ui/searchPanels")
local placement = require("src/model/placement")
local selection = require("src/model/assetSelection")
local framing = require("src/model/previewFraming")
local controls = require("src/ui/components/controls")
local button, label = controls.positionedButton, controls.text
local colourPicker = require("src/ui/colourPicker")
local windows = require("src/ui/windows/toolWindow")

local viewer = {}
local window
local npcNames
local seqNames
local modelNames
local locNames
local objNames
local model
local group
local cameraId
local status
local distanceField
local yawField
local pitchField
local drawHeight
local drag
local defaultBackground = colourPicker.defaultPreviewBackground
local assetWidth = 258
local sidebarWidth = 280
local accentColour = 0xF3C971FF
local mutedColour = 0xB8AA90FF
local borderColour = 0x665B4DFF
local panelColour = 0x28241DFF
local previewFov = 50
local tanHalfFov = math.tan(math.rad(previewFov / 2))
local previewFrame = framing.estimate("npc")
local distanceFields = { npc = "npcDistance", models = "assetDistance", loc = "locDistance", obj = "objDistance" }

-- Each asset tab keeps its own model angle, camera distance, height, and pan.
local state = {
    npcId = 0,
    assetId = 0,
    locId = nil,
    objId = nil,
    seqId = nil,
    assetSeqId = nil,
    locSeqId = nil,
    tab = "npc",
    distance = 2200,
    npcDistance = nil,
    assetDistance = nil,
    locDistance = nil,
    objDistance = nil,
    shapeIndex = 1,
    height = 700,
    lockPitch = true,
    background = defaultBackground,
    heightShift = { npc = 0, models = 0, loc = 0, obj = 0 },
    rotation = {
        npc = { yaw = 0, pitch = 0 },
        models = { yaw = 0, pitch = 0 },
        loc = { yaw = 0, pitch = 0 },
        obj = { yaw = 0, pitch = 0 },
    },
    pan = {
        npc = { x = 0, y = 0 },
        models = { x = 0, y = 0 },
        loc = { x = 0, y = 0 },
        obj = { x = 0, y = 0 },
    },
}

-- Asset handlers share the current preview and labels. The window fills in
-- component references when it opens or the host rebuilds its interface.
local view = {
    state = state,
    names = {},
}

-- Return a setter that wraps long config names within words, even after a resize.
local function wrappedTextSetter(text)
    local content = text.content
    local font = config.Font.FromID(text.font)
    local function refresh()
        if font and content ~= "" and text.width > 0 then
            text.content = table.concat(font:SplitString(content, text.width, true, true), "\n")
        else
            text.content = content
        end
    end
    text:Subscribe(ui.Hook.ONRESIZE, refresh)
    return function(value)
        content = value
        refresh()
    end
end

local function field(parent, content, x, y, width)
    local input = ui.InputField.new(parent)
    input:SetPos(x, y)
    input:SetSize(width, 30)
    input.stylesheetID = id.StyleSheet.INPUT_DEFAULT
    input:Setup(ui.TextContentVisibilityMode.VISIBLE, ui.InputFieldFilterMode.NONE, 80)
    input.content = content
    return input
end

local function rectangle(parent, colour, filled)
    local shape = ui.Rectangle.new(parent)
    shape.fill = filled
    if not filled then shape.outlineThickness = 1 end
    shape.rgba = colour
    shape.clickthrough = true
    return shape
end

local function heading(parent, caption)
    local title = label(parent, caption, 0, 0, 0, accentColour)
    title:SetWidth(0, 1)
    local divider = rectangle(parent, borderColour, true)
    divider:SetPos(0, 21)
    divider:SetSize(0, 1, 1, 0)
end

local function setStatus(message)
    if status and windows.isAttached(window) then status.content = message end
end

placement.init(state, setStatus)

-- Model pitch follows the model's yawed local axis. Convert a tilt around the
-- screen's horizontal axis to yaw/pitch/roll so it keeps its direction at 180 degrees.
local function modelRotation(angle)
    local yaw, pitch = math.rad(angle.yaw), math.rad(angle.pitch)
    local sinYaw, cosYaw = math.sin(yaw), math.cos(yaw)
    local sinPitch, cosPitch = math.sin(pitch), math.cos(pitch)
    local localPitch = math.max(-1, math.min(1, sinPitch * cosYaw))
    return Vector3.new(
        math.atan(sinYaw, cosPitch * cosYaw),
        math.asin(localPitch),
        math.atan(sinPitch * sinYaw, cosPitch)
    )
end

local function applyPreviewTransform()
    -- Keep the estimated centre stationary while the model turns. Apply manual
    -- pan in screen directions, using world units at the current camera distance.
    if group.height <= 0 then return end
    local pan = state.pan[state.tab]
    local angle = state.rotation[state.tab]
    local frame = previewFrame
    local x, y, z = framing.rotatePivot(frame, math.rad(angle.yaw), math.rad(angle.pitch))
    local worldPerUnit = state.distance * 2 * tanHalfFov / group.height
    local position = Vector3.new(
        (frame.offsetX or 0) + frame.x - x + pan.x * worldPerUnit,
        (frame.offsetY or 0) + frame.y - y - pan.y * worldPerUnit,
        (frame.offsetZ or 0) + frame.z - z
    )
    angle.transform = modelRotation(angle)
    if state.tab == "loc" then
        selection.applyLocTransform(view, position, angle.transform)
    else
        model:SetTransform(position, angle.transform, Vector3.new(1, 1, 1), 0)
    end
end

-- Rebuild the fixed group camera when zoom or the displayed model's height changes.
local function applyCamera()
    local frame = previewFrame
    local x = frame.x + (frame.offsetX or 0)
    local y = frame.y + (frame.offsetY or 0) + state.heightShift[state.tab]
    local z = frame.z + (frame.offsetZ or 0)
    local cameraType = ui.ModelCamera or ui.ModelCameraInfo
    local camera = cameraType.new()
    camera:SetFOV(previewFov, 0)
    camera:SetPosition(Vector3.new(x, y, z - state.distance), 0)
    camera:SetLookAt(Vector3.new(x, y, z), 0)
    -- A near plane of 1 spreads depth precision too thin at normal zoom.
    -- Armour and clothing surfaces can then fight over which one is in front.
    camera:SetClipPlanes(math.max(1, state.distance * 0.05), math.max(state.distance * 10, math.abs(y) * 10))
    -- Like the placement overlay, let the UI behind the model group show through.
    -- The UI draws the selected colour directly, outside the camera's colour grading.
    camera.clearColour = Vector4.new(0, 0, 0, 0)
    camera.useLookAt = true

    local previous = cameraId
    cameraId = group:AddCamera(camera)
    group:SwitchCamera(cameraId, ui.ModelCameraTransition.NONE, -1, 0)
    -- Zoom changes create a new camera. Remove the old one after the switch.
    if previous then group:DeleteCamera(previous) end
end

-- Each tab remembers its own camera distance.
local function setDistance(distance)
    state.distance = distance
    state[distanceFields[state.tab]] = distance
    distanceField.content = string.format("%.0f", distance)
    applyCamera()
    applyPreviewTransform()
end

local function getFitDistance()
    if not previewFrame.halfWidth or group.width <= 0 or group.height <= 0 then return end
    local angle = state.rotation[state.tab]
    return framing.fitDistance(previewFrame, math.rad(angle.yaw), math.rad(angle.pitch),
        group.width / group.height, tanHalfFov)
end

local function getStartingDistance()
    local distance = state.tab == "npc" and math.max(1200, state.height * 2.5) or 1750
    if previewFrame.autoFit then distance = math.max(distance, getFitDistance() or 0) end
    return distance
end

-- Called after each asset or shape loads. Returning to the same asset keeps its zoom.
function view.frameAsset(asset)
    previewFrame = framing.estimate(state.tab, asset, state.height)
    drawHeight()
    setDistance(state[distanceFields[state.tab]] or getStartingDistance())
end

view.setStatus = setStatus

local function numberFrom(input, description)
    local value = tonumber(input.content)
    if not value or value <= 0 or value == math.huge or value ~= value then
        setStatus(description .. " must be a positive number.")
        return nil
    end
    return value
end

local function applyDistance()
    local value = numberFrom(distanceField, "Camera distance")
    if not value then return end
    setDistance(value)
    setStatus("Camera distance set to " .. value .. ".")
end

local function applyRotation()
    local yaw = tonumber(yawField.content)
    -- Lock pitch applies to typed rotation and dragging.
    local angle = state.rotation[state.tab]
    local pitch = state.lockPitch and angle.pitch or tonumber(pitchField.content)
    if not yaw or not pitch or math.abs(yaw) == math.huge or math.abs(pitch) == math.huge then
        setStatus("Yaw and pitch must be numbers in degrees.")
        return
    end
    angle.yaw, angle.pitch = yaw, pitch
    applyPreviewTransform()
    placement.setRotation(state.tab, angle)
    setStatus("Model rotation applied.")
end

function viewer.cancelPlacement()
    if not windows.isAttached(window) then placement.setButton(nil) end
    placement.cancel()
end

function viewer.logout()
    viewer.cancelPlacement()
    placement.clear()
end

local function releaseWindow()
    -- Tile-selection callbacks must release their button before the host disappears.
    placement.setButton(nil)
    placement.cancel()
    if window then colourPicker.close(window) end
    windows.destroy(window)
    window, status, drag = nil, nil, nil
    selection.reset()
end

function viewer.update()
    if not window then return end
    if windows.isAttached(window) then
        windows.update(window)
    else
        releaseWindow()
    end
end

function viewer.cancelInput()
    drag = nil
end

-- Reuse the attached frame to keep its geometry, searches, and preview.
function viewer.openWindow()
    if windows.show(window) then return end
    releaseWindow()
    view.npcBaseSet = nil
    view.npcSeqNames = nil
    view.setNpcSeqCatalog = nil
    view.locSeqNames = nil
    view.setLocSeqCatalog = nil

    local parent = windows.getHost()
    if not parent then return end

    local minWidth, minHeight = 1020, 650
    local width = math.max(minWidth, math.min(1200, parent.width))
    local height = math.max(minHeight, math.min(725, parent.height))
    window = windows.create({
        title = "Model Viewer",
        style = "stone",
        width = width,
        height = height,
        minWidth = minWidth,
        minHeight = minHeight,
    }, function()
        drag = nil
        colourPicker.close(window)
    end)
    if not window then return end

    -- Ask the active client for names when the viewer opens.
    npcNames = search.load("NPC")
    seqNames = search.load("Seq")
    view.names.npc = npcNames
    view.names.seq = seqNames
    local searchOptions = {
        view = view, seqNames = seqNames, assetWidth = assetWidth, sidebarWidth = sidebarWidth,
        label = label, field = field, accentColour = accentColour,
    }
    local function makeSearchPanels(panels, kind, names, selected, seqSelected)
        return searchPanels.create(window, panels, kind, names, selected, seqSelected, searchOptions)
    end
    local content = window.content
    local inset, gap = 10, 12
    local assetColumn = ui.Layer.new(content)
    assetColumn:SetPos(inset, inset)
    assetColumn:SetSize(assetWidth, -2 * inset, 0, 1)
    local previewColumn = ui.Layer.new(content)
    previewColumn:SetPos(inset + assetWidth + gap, inset)
    previewColumn:SetSize(-(assetWidth + sidebarWidth + 2 * (inset + gap)), -2 * inset, 1, 1)
    local sidebar = ui.Layer.new(content)
    -- Anchor the fixed-width sidebar by its left edge. In the client, the
    -- self-relative offset could leave the whole column beyond the window.
    sidebar:SetPos(-(inset + sidebarWidth), inset, 1, 0)
    sidebar:SetSize(sidebarWidth, -2 * inset, 0, 1)

    local previewHeader = ui.Layer.new(previewColumn)
    previewHeader:SetSize(0, 44, 1, 0)
    local headerFill = rectangle(previewHeader, panelColour, true)
    headerFill:SetSize(0, 0, 1, 1)
    local headerBorder = rectangle(previewHeader, borderColour, false)
    headerBorder:SetSize(0, 0, 1, 1)
    local assetInfo = label(previewHeader, "", 10, 3, 0, accentColour)
    assetInfo:SetSize(-18, 38, 0.5, 0)
    assetInfo.maxLines = 2
    assetInfo.alignVertical = ui.AlignMode.CENTRE
    local clientInfo = label(previewHeader, "", 0, 3, 0, mutedColour)
    clientInfo:SetPos(0, 3, 0.5, 0)
    clientInfo:SetSize(-10, 38, 0.5, 0)
    clientInfo.maxLines = 2
    clientInfo:AlignTo(ui.AlignMode.BOTTOMRIGHT, ui.AlignMode.CENTRE)
    view.info = assetInfo
    view.setClientName = wrappedTextSetter(clientInfo)

    -- Keep each tab's searches in place while switching the shared preview.
    local animationFooter = 232
    local locShapeHeight = 62
    local tabTop = 38
    local seqRefresh = {}
    local tabs = {}
    for _, kind in ipairs({ "npc", "models", "loc", "obj" }) do
        local assets = ui.Layer.new(assetColumn)
        assets:SetPos(0, tabTop)
        assets:SetSize(0, -tabTop - (kind == "loc" and locShapeHeight or 0), 1, 1)
        assets.hidden = true
        local panels = { assets = assets }
        if kind ~= "obj" then
            local animations = ui.Layer.new(sidebar)
            animations:SetSize(0, -animationFooter, 1, 1)
            animations.hidden = true
            panels.animations = animations
        end
        tabs[kind] = panels
    end
    local locShapes = ui.Layer.new(assetColumn)
    locShapes:SetPos(0, -locShapeHeight + 5, 0, 1)
    locShapes:SetSize(0, locShapeHeight - 5, 1, 0)
    locShapes.hidden = true
    local shapeInfo = label(locShapes, "", 0, 0, assetWidth, accentColour)
    shapeInfo.maxLines = 2
    shapeInfo:SetHeight(34)
    local shapePage = label(locShapes, "", 0, 34, assetWidth - 108)
    view.shapeInfo = shapeInfo
    view.shapePage = shapePage
    button(locShapes, "Prev", assetWidth - 106, 33, 50, function() selection.stepShape(view, -1) end, 24)
    button(locShapes, "Next", assetWidth - 50, 33, 50, function() selection.stepShape(view, 1) end, 24)

    -- Keep animation actions, model details, and placement below the growing list.
    local clearAnimation = button(sidebar, "Clear animation", 0, 0, sidebarWidth, function()
        local refresh = seqRefresh[state.tab]
        if not refresh then return end
        selection.clearSeq(view, state.tab)
        refresh()
        setStatus("Animation cleared.")
    end)
    clearAnimation:SetPos(0, -animationFooter + 6, 0, 1)

    local modelInfo = ui.Layer.new(sidebar)
    modelInfo:SetPos(0, -189, 0, 1)
    modelInfo:SetSize(0, 93, 1, 0)
    heading(modelInfo, "Model information")
    local seqInfo = label(modelInfo, "No Seq selected", 0, 26, sidebarWidth)
    seqInfo:SetHeight(32)
    seqInfo.maxLines = 2
    view.setSeqInfo = wrappedTextSetter(seqInfo)
    local baseSetHint = label(modelInfo, "No default animations for this set.\nTry a Seq under All Seq.",
        0, 58, sidebarWidth, mutedColour)
    baseSetHint:SetHeight(35)
    baseSetHint.maxLines = 2
    baseSetHint.hidden = true
    view.baseSetHint = baseSetHint

    local placementHeight = 92
    -- Obj details fill the right column above the shared world placement controls.
    local objInfo = ui.Layer.new(sidebar)
    objInfo:SetSize(0, -placementHeight - gap, 1, 1)
    heading(objInfo, "Obj information")
    local objName = label(objInfo, "", 0, 30, sidebarWidth, accentColour)
    objName:SetHeight(42)
    objName.maxLines = 2
    local setObjName = wrappedTextSetter(objName)
    setObjName("Select an Obj to view its information.")

    -- Mount each property on its own row so native text wrapping cannot merge labels.
    local objDetails = ui.Layer.new(objInfo)
    objDetails:SetPos(0, 78)
    objDetails:SetSize(0, -78, 1, 1)
    objDetails.hidden = true
    label(objDetails, "Obj ID", 0, 0, sidebarWidth, mutedColour)
    local setObjId = controls.copyField(objDetails, { x = 0, y = 23, width = sidebarWidth })
    label(objDetails, "Config name", 0, 61, sidebarWidth, mutedColour)
    local setConfigName = controls.copyField(objDetails, { x = 0, y = 84, width = sidebarWidth })

    local detailsTop, rowHeight, labelWidth = 126, 28, 116
    local values = {}
    local captions = { "Members only", "Tradeable", "Stacking", "Base value", "Shop sell est.", "GE buy limit" }
    for index, caption in ipairs(captions) do
        local y = detailsTop + (index - 1) * rowHeight
        label(objDetails, caption, 0, y, labelWidth, mutedColour)
        values[index] = label(objDetails, "", labelWidth, y, sidebarWidth - labelWidth)
    end
    local stackNames = { [0] = "Depends on inventory", [1] = "Always", [2] = "Never" }
    function view.setObjInfo(obj, objId, displayName, clientName)
        local configName = clientName or obj.configName
        setObjName(displayName or configName or ("Obj " .. objId))
        setObjId(tostring(objId))
        setConfigName(configName)
        values[1].content = obj.isMembers and "Yes" or "No"
        values[2].content = obj.isTradeable and "Yes" or "No"
        values[3].content = stackNames[obj.stackType] or "Unavailable"
        local cost = math.tointeger(obj.cost)
        values[4].content = cost and (cost .. " gp") or "Unavailable"
        -- General stores typically buy at 30% of base value, rounded down.
        if obj.isTradeable and cost and cost > 0 then
            -- Split the percentage calculation to retain precision for 64-bit values.
            local shopSellValue = cost // 10 * 3 + cost % 10 * 3 // 10
            values[5].content = shopSellValue .. " gp"
        else
            values[5].content = "Unavailable"
        end
        local buyLimit = math.tointeger(obj.stockmarketBuyLimit)
        if obj.isStockmarket and buyLimit and buyLimit > 0 then
            values[6].content = buyLimit .. " per 4 hrs"
        else
            values[6].content = obj.isStockmarket and "Unavailable" or "Not GE-traded"
        end
        objDetails.hidden = false
    end

    local placementControls = ui.Layer.new(sidebar)
    placementControls:SetPos(0, -placementHeight, 0, 1)
    placementControls:SetSize(0, placementHeight, 1, 0)
    heading(placementControls, "World placement")
    local placeButton = button(placementControls, "Place on tile...", 0, 27, sidebarWidth, placement.toggle)
    placement.setButton(placeButton)
    local placementButtonWidth = (sidebarWidth - 6) / 2
    button(placementControls, "Remove last", 0, 62, placementButtonWidth, function()
        placement.cancel()
        if placement.removeLast() then
            setStatus("Most recent placement removed.")
        else
            setStatus("No placed models to remove.")
        end
    end)
    button(placementControls, "Clear all", placementButtonWidth + 6, 62, placementButtonWidth, function()
        placement.cancel()
        local count = placement.clear()
        setStatus(count > 0 and (count .. " placed models removed.") or "No placed models to remove.")
    end)

    local cameraHeight = 166
    local controls = ui.Layer.new(previewColumn)
    controls:SetPos(0, -cameraHeight, 0, 1)
    controls:SetSize(0, cameraHeight, 1, 0)
    heading(controls, "Camera & orientation")
    label(controls, "Distance", 0, 34, 86)
    distanceField = field(controls, tostring(state.distance), 88, 29, 109)
    button(controls, "Apply", 203, 29, 64, applyDistance)

    label(controls, "Yaw / Pitch", 0, 71, 86)
    yawField = field(controls, string.format("%.1f", state.rotation[state.tab].yaw), 88, 66, 52)
    pitchField = field(controls, string.format("%.1f", state.rotation[state.tab].pitch), 145, 66, 52)
    pitchField.enabled = not state.lockPitch
    button(controls, "Apply", 203, 66, 64, applyRotation)

    local pitchLock = ui.Check.new(controls)
    pitchLock:SetPos(282, 69)
    pitchLock:SetSize(108, 22)
    pitchLock.stylesheetID = id.StyleSheet.CHECKBOX_DEFAULT
    pitchLock.label = "Lock pitch"
    pitchLock.value = state.lockPitch
    pitchLock.alignment = ui.CheckAlignMode.LEFT
    pitchLock.buttonSize = 18
    pitchLock:Subscribe(ui.Hook.ONBUTTONPRESSED, function()
        state.lockPitch = pitchLock.value
        pitchField.enabled = not state.lockPitch
        if state.lockPitch then pitchField.content = string.format("%.1f", state.rotation[state.tab].pitch) end
    end)

    local dragHint = label(controls, "Drag to turn model  •  Shift + drag to pan", 0, 106, 0, mutedColour)
    dragHint:SetWidth(0, 1)
    local statusDivider = rectangle(controls, borderColour, true)
    statusDivider:SetPos(0, 128)
    statusDivider:SetSize(0, 1, 1, 0)
    status = label(controls, "", 0, 132, 0, mutedColour)
    status:SetSize(0, 34, 1, 0)
    status.maxLines = 2

    -- The preview grows in both directions; its controls sit inside the frame.
    local preview = ui.Layer.new(previewColumn)
    local previewTop = 48
    preview:SetPos(0, previewTop)
    preview:SetSize(0, -(previewTop + cameraHeight + 8), 1, 1)
    local background = rectangle(preview, state.background * 256 + 255, true)
    background:SetSize(0, 0, 1, 1)
    local previewBorder = rectangle(preview, borderColour, false)
    previewBorder:SetSize(0, 0, 1, 1)

    local viewport = ui.Layer.new(preview)
    viewport:SetPos(2, 2)
    viewport:SetSize(-44, -44, 1, 1)
    group = ui.ModelGroup.new(viewport)
    group:SetSize(0, 0, 1, 1)
    group.clickthrough = true
    model = ui.Model.new(group)
    model:SetSize(0, 0, 1, 1)
    model.clickthrough = true
    view.group = group
    view.model = model
    -- Keep Shift+drag panning at the same screen offset as the preview grows.
    group:Subscribe(ui.Hook.ONRESIZE, function() applyPreviewTransform() end)
    cameraId = nil
    model:SetModel(ui.ModelType.NPC_MODEL, state.npcId)
    model.animID = -1

    -- Keep the input area aligned with the rendered viewport as it resizes.
    local previewInput = ui.Layer.new(viewport)
    previewInput:SetSize(0, 0, 1, 1)
    previewInput.clickthrough = false

    -- Positive wheel deltas scroll down in the client, so they move the camera back.
    previewInput:Subscribe(ui.Hook.ONSCROLLWHEEL, function(_, delta)
        local distance = state.distance * (1.15 ^ delta)
        if distance < 10 then distance = 10 end
        if distance < math.huge then setDistance(distance) end
        return false
    end)

    -- Plain drag turns the model; Shift+drag pans it across the preview.
    previewInput:Subscribe(ui.Hook.ONCLICK, function(_, x, y)
        local pan = state.pan[state.tab]
        drag = {
            x = x, y = y,
            moving = Keyboard.IsAvailable() and Keyboard.IsShiftDown(),
            panX = pan.x, panY = pan.y,
            yaw = state.rotation[state.tab].yaw, pitch = state.rotation[state.tab].pitch,
        }
        return false
    end)
    previewInput:Subscribe(ui.Hook.ONHOLD, function(_, x, y)
        if not drag then return end
        if drag.moving then
            local pan = state.pan[state.tab]
            pan.x = drag.panX + x - drag.x
            pan.y = drag.panY + y - drag.y
            applyPreviewTransform()
            return false
        end
        local angle = state.rotation[state.tab]
        local yaw = drag.yaw - (x - drag.x) * 1.0
        local pitch = angle.pitch
        if not state.lockPitch then
            pitch = math.max(-89, math.min(89, drag.pitch - (y - drag.y) * 1.0))
        end
        if angle.yaw == yaw and angle.pitch == pitch then return false end
        angle.yaw, angle.pitch = yaw, pitch
        applyPreviewTransform()
        placement.setRotation(state.tab, angle)
        yawField.content = string.format("%.1f", yaw)
        pitchField.content = string.format("%.1f", pitch)
        return false
    end)
    previewInput:Subscribe(ui.Hook.ONRELEASE, function()
        if not drag then return end
        drag = nil
        return false
    end)

    local heightRail = rectangle(preview, panelColour, true)
    heightRail:SetPos(-42, 2, 1, 0)
    heightRail:SetSize(40, -44, 0, 1)
    local adjustLabel = label(preview, "Y", 0, 8, 42)
    adjustLabel:SetPos(-42, 8, 1, 0)
    adjustLabel.alignHorizontal = ui.AlignMode.CENTRE
    local heightValue = label(preview, "+0", 0, 0, 42)
    heightValue:SetPos(-42, -67, 1, 1)
    heightValue.alignHorizontal = ui.AlignMode.CENTRE

    -- The client slider is horizontal. Use a vertical track for the preview centre.
    local heightTrack = ui.Layer.new(preview)
    heightTrack:SetPos(-33, 33, 1, 0)
    heightTrack:SetSize(24, -102, 0, 1)
    heightTrack.clickthrough = false
    local trackFill = ui.Rectangle.new(heightTrack)
    trackFill:SetPos(8, 0)
    trackFill:SetSize(8, 0, 0, 1)
    trackFill.fill = true
    trackFill.rgba = 0x383127FF
    trackFill.clickthrough = true
    local midpoint = ui.Rectangle.new(heightTrack)
    midpoint:SetSize(24, 2)
    midpoint.fill = true
    midpoint.rgba = 0x8E7853FF
    midpoint.clickthrough = true
    local thumb = ui.Rectangle.new(heightTrack)
    thumb:SetSize(20, 14)
    thumb.fill = true
    thumb.rgba = 0xCDA753FF
    thumb.clickthrough = false

    drawHeight = function()
        local travel = heightTrack.height - 14
        if travel <= 0 then return end
        local value = state.heightShift[state.tab]
        midpoint:SetPos(0, math.floor(heightTrack.height / 2))
        thumb:SetPos(2, math.floor((1500 - value) * travel / 3000 + 0.5))
        heightValue.content = string.format("%+d", value)
    end

    local actions = ui.Layer.new(preview)
    actions:SetPos(8, -37, 0, 1)
    actions:SetSize(-16, 30, 1, 0)
    button(actions, "Center", 0, 0, 74, function()
        local pan = state.pan[state.tab]
        pan.x, pan.y = 0, 0
        state.heightShift[state.tab] = 0
        drawHeight()
        applyCamera()
        applyPreviewTransform()
        setStatus("Preview position reset.")
    end)

    button(actions, "Fit model", 80, 0, 84, function()
        local pan = state.pan[state.tab]
        pan.x, pan.y = 0, 0
        state.heightShift[state.tab] = 0
        local distance = getFitDistance()
        drawHeight()
        if not distance then
            setDistance(getStartingDistance())
            setStatus("No size data for this model. Use zoom and the Y slider.")
            return
        end
        setDistance(math.max(1200, distance))
        setStatus("Fit estimated from asset data. Use the Y slider or zoom to adjust it.")
    end)

    button(actions, "Reset view", 170, 0, 94, function()
        local angle = state.rotation[state.tab]
        local pan = state.pan[state.tab]
        angle.yaw, angle.pitch = 0, 0
        pan.x, pan.y = 0, 0
        state.heightShift[state.tab] = 0
        drawHeight()
        setDistance(getStartingDistance())
        placement.setRotation(state.tab, angle)
        yawField.content, pitchField.content = "0.0", "0.0"
        setStatus("Model and preview reset.")
    end)

    local backgroundControls = ui.Layer.new(actions)
    backgroundControls:SetPos(-120, 0, 1, 0)
    backgroundControls:SetSize(120, 30)
    local swatchBackdrop = rectangle(backgroundControls, panelColour, true)
    swatchBackdrop:SetSize(0, 0, 1, 1)
    label(backgroundControls, "Background", 6, 5, 86)
    local function applyBackground(rgb)
        if state.background == rgb then return end
        state.background = rgb
        background.rgba = rgb * 256 + 255
    end
    local setBackground = colourPicker.swatch(window, backgroundControls, 92, 2, 26,
        "Model preview background", state.background, applyBackground)
    local resetBackgroundWidth = 132
    local resetBackgroundButton = button(controls, "Reset background", 0, 29, resetBackgroundWidth, function()
        setBackground(defaultBackground)
        setStatus("Background reset.")
    end)
    resetBackgroundButton:SetPos(-resetBackgroundWidth, 29, 1, 0)

    local function chooseHeight(y)
        local travel = heightTrack.height - 14
        if travel <= 0 then return false end
        local fraction = math.max(0, math.min(1, (y - 7) / travel))
        state.heightShift[state.tab] = math.floor((1500 - fraction * 3000) / 25 + 0.5) * 25
        drawHeight()
        applyCamera()
        applyPreviewTransform()
        return false
    end

    heightTrack:Subscribe(ui.Hook.ONRESIZE, drawHeight)
    heightTrack:Subscribe(ui.Hook.ONCLICK, function(_, _, y) return chooseHeight(y) end)
    heightTrack:Subscribe(ui.Hook.ONHOLD, function(_, _, y) return chooseHeight(y) end)
    thumb:Subscribe(ui.Hook.ONCLICK, function(_, _, y) return chooseHeight(thumb.y + y) end)
    thumb:Subscribe(ui.Hook.ONHOLD, function(_, _, y) return chooseHeight(thumb.y + y) end)

    local tabWidth = 60
    local tabLine = rectangle(assetColumn, accentColour, true)
    tabLine:SetSize(tabWidth, 2)
    local tabPos = { npc = 0, models = 66, loc = 132, obj = 198 }
    local shownTab
    local function selectNpc(npcId)
        selection.selectNpc(view, npcId)
        if seqRefresh.npc then seqRefresh.npc() end
    end
    local function selectLoc(locId)
        -- A Loc search can finish after the user switches to another asset tab.
        if state.tab ~= "loc" then return end
        selection.selectLoc(view, locId)
        if seqRefresh.loc then seqRefresh.loc() end
    end
    local objSearchBuilt = false
    -- Switching tabs restores that tab's selected asset and any available Seq.
    local function showTab(tab)
        local previous = shownTab
        shownTab = tab
        state.tab = tab
        drawHeight()
        yawField.content = string.format("%.1f", state.rotation[tab].yaw)
        pitchField.content = string.format("%.1f", state.rotation[tab].pitch)
        if previous and previous ~= tab then placement.cancel() end
        if previous == "loc" and tab ~= "loc" then selection.clearParts() end
        for kind, panels in pairs(tabs) do
            panels.assets.hidden = kind ~= tab
            if panels.animations then panels.animations.hidden = kind ~= tab end
        end
        locShapes.hidden = tab ~= "loc"
        local showingObj = tab == "obj"
        objInfo.hidden = not showingObj
        clearAnimation.hidden = showingObj
        modelInfo.hidden = showingObj
        if tab ~= "npc" then baseSetHint.hidden = true end
        tabLine:SetPos(tabPos[tab], 32)
        if tab == "models" then
            if not seqRefresh.models then
                -- This is the largest catalog, so load it on first use.
                modelNames = modelNames or search.load("Model")
                view.names.models = modelNames
                seqRefresh.models = makeSearchPanels(tabs.models, "Model", modelNames,
                    function(assetId) selection.selectModel(view, assetId) end,
                    function(seqId) selection.setSeq(view, "models", seqId) end)
            end
            if previous ~= "models" then selection.selectModel(view, state.assetId) end
        elseif tab == "obj" then
            if not objSearchBuilt then
                objNames = objNames or search.load("Obj", modelCatalog.includeObjName)
                view.names.obj = objNames
                makeSearchPanels(tabs.obj, "Obj", objNames, function(objId)
                    selection.selectObj(view, objId)
                end)
                objSearchBuilt = true
            end
            if previous ~= "obj" then
                if state.objId then
                    selection.selectObj(view, state.objId)
                else
                    model:SetModel(ui.ModelType.NONE, 0)
                    model.animID = -1
                    assetInfo.content = "Select an Obj"
                    view.setClientName("")
                    view.frameAsset()
                    setStatus("Select an Obj to preview its item model.")
                end
            end
        elseif tab == "loc" then
            if not seqRefresh.loc then
                locNames = locNames or search.load("Loc")
                view.names.loc = locNames
                seqRefresh.loc = makeSearchPanels(tabs.loc, "Loc", locNames, selectLoc,
                    function(seqId) selection.setSeq(view, "loc", seqId) end)
            end
            if previous ~= "loc" then
                if state.locId then
                    selectLoc(state.locId)
                else
                    model:SetModel(ui.ModelType.NONE, 0)
                    model.animID = -1
                    assetInfo.content = "Select a Loc"
                    view.setClientName("")
                    view.setSeqInfo("No Seq selected")
                    shapeInfo.content = "Select a Loc to view its shapes"
                    shapePage.content = ""
                    view.frameAsset()
                    setStatus("Select a Loc to preview its models.")
                end
            end
        elseif not previous or previous ~= "npc" then
            if not seqRefresh.npc then
                seqRefresh.npc = makeSearchPanels(tabs.npc, "NPC", npcNames, selectNpc,
                    function(seqId) selection.setSeq(view, "npc", seqId) end)
            end
            selectNpc(state.npcId)
        end
    end

    button(assetColumn, "NPC", tabPos.npc, 0, tabWidth, function() showTab("npc") end)
    button(assetColumn, "Models", tabPos.models, 0, tabWidth, function() showTab("models") end)
    button(assetColumn, "Locs", tabPos.loc, 0, tabWidth, function() showTab("loc") end)
    button(assetColumn, "Objs", tabPos.obj, 0, tabWidth, function() showTab("obj") end)
    showTab(state.tab)
    drawHeight()
end

function viewer.shutdown()
    releaseWindow()
    placement.shutdown()
end

return viewer
