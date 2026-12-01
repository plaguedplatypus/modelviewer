-- Owns the model viewer window, its shared preview, and the camera controls.
local search = require("src/search")
local modelSearch = require("src/modelSearch")
local placement = require("src/placement")
local selection = require("src/assetSelection")
local playerEmotes = require("src/playerEmotes")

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
local defaultBackground = 0x12110F
local assetWidth = 258
local sidebarWidth = 280
local accentColour = 0xF3C971FF
local mutedColour = 0xB8AA90FF
local borderColour = 0x665B4DFF
local panelColour = 0x28241DFF

-- Each asset tab keeps its own model angle, camera distance, height, and pan.
local state = {
    npcId = 0,
    assetId = 0,
    locId = nil,
    objId = nil,
    seqId = nil,
    assetSeqId = nil,
    locSeqId = nil,
    objSeqId = nil,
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
    fitCentre = {},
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

-- Use the same native text, input, and button styles throughout the window.
local function label(parent, content, x, y, width, colour)
    local text = ui.Text.new(parent)
    text:SetPos(x, y)
    text:SetSize(width, 22)
    text.content = content
    text.font = id.Font.MUSEO_SANS_15PT_REGULAR
    text.rgba = colour or 0xE8DDC7FF
    text.clickthrough = true
    return text
end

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

local function button(parent, caption, x, y, width, pressed, height)
    local control = ui.Button.new(parent)
    control:SetPos(x, y)
    control:SetSize(width, height or 30)
    control.stylesheetID = id.StyleSheet.BUTTON_DEFAULT
    control.label = caption
    control:Subscribe(ui.Hook.ONBUTTONPRESSED, pressed)
    return control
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
    status.content = message
end

placement.init(state, setStatus)

local function getCentre()
    return (state.fitCentre[state.tab] or (state.tab == "obj" and 0 or state.height / 2))
        + state.heightShift[state.tab]
end

-- Picking bounds are available for some NPCs and Locs, but they are not
-- rendered model bounds. Use their tile footprint as a minimum estimate.
local function getFitBounds()
    local asset, spanX, spanZ, height
    if state.tab == "npc" then
        asset = config.NPC.FromID(state.npcId)
        if not asset then return end
        spanX = math.max(1, asset.gridSize) * 512
        spanZ = spanX
        height = math.max(700, asset.overlayHeight, spanX * 1.6)
    elseif state.tab == "loc" and state.locId then
        asset = config.Loc.FromID(state.locId)
        if not asset then return end
        spanX = math.max(1, asset.width) * 512
        spanZ = math.max(1, asset.length) * 512
        height = math.max(700, math.max(spanX, spanZ) * 2.3)
    else
        return
    end

    local minX, maxX = -spanX / 2, spanX / 2
    local minY, maxY = 0, height
    local minZ, maxZ = -spanZ / 2, spanZ / 2
    local bounds = asset.customBounding
    if bounds then
        minX, maxX = math.min(minX, bounds.minX), math.max(maxX, bounds.maxX)
        minY, maxY = math.min(minY, bounds.minY), math.max(maxY, bounds.maxY)
        minZ, maxZ = math.min(minZ, bounds.minZ), math.max(maxZ, bounds.maxZ)
    end
    return minX, maxX, minY, maxY, minZ, maxZ
end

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
    -- Convert drag distance in interface units to model units at this zoom.
    -- Compensate for pitch around the same centre the camera looks at.
    if group.height <= 0 then return end
    local pan = state.pan[state.tab]
    local angle = state.rotation[state.tab]
    local pitch = math.rad(angle.pitch)
    local centre = getCentre()
    local worldPerUnit = state.distance * 2 * math.tan(math.rad(25)) / group.height
    local position = Vector3.new(
        pan.x * worldPerUnit,
        -pan.y * worldPerUnit + centre * (1 - math.cos(pitch)),
        -centre * math.sin(pitch)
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
    -- Item models sit near their origin. Looking above it puts small Objs near
    -- the bottom of the preview; other tabs use their height estimate. The
    -- slider adjusts that starting point without changing the model itself.
    local centre = getCentre()
    local cameraType = ui.ModelCamera or ui.ModelCameraInfo
    local camera = cameraType.new()
    camera:SetFOV(50, 0)
    camera:SetPosition(Vector3.new(0, centre, -state.distance), 0)
    camera:SetLookAt(Vector3.new(0, centre, 0), 0)
    -- A near plane of 1 spreads depth precision too thin at normal zoom.
    -- Armour and clothing surfaces can then fight over which one is in front.
    camera:SetClipPlanes(math.max(1, state.distance * 0.05), math.max(state.distance * 10, centre * 10))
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
    if state.tab == "npc" then
        state.npcDistance = distance
    elseif state.tab == "models" then
        state.assetDistance = distance
    elseif state.tab == "loc" then
        state.locDistance = distance
    else
        state.objDistance = distance
    end
    distanceField.content = string.format("%.0f", distance)
    applyCamera()
    applyPreviewTransform()
end

view.setStatus = setStatus
view.setDistance = setDistance

-- NPCs, Locs, Objs, Seqs, and raw assets use the same sparse-ID catalog search.
-- Each asset tab keeps its own asset and Seq searches visible side by side.
local assetFields = { NPC = "npcId", Model = "assetId", Loc = "locId", Obj = "objId" }
local seqFields = { NPC = "seqId", Model = "assetSeqId", Loc = "locSeqId", Obj = "objSeqId" }
local function makeSearchPanels(panels, kind, names, selected, seqSelected)
    local assetSearch, animations = panels.assets, panels.animations
    local isLoc, isNpc = kind == "Loc", kind == "NPC"
    local hasConfigured = isLoc or isNpc
    local hasEmotes = isNpc or kind == "Model"
    local hasModes = hasConfigured or hasEmotes
    local seqTop = hasModes and 34 or 0
    local function makeSeqLayer()
        local layer = ui.Layer.new(animations)
        layer:SetPos(0, seqTop)
        layer:SetSize(0, -seqTop, 1, 1)
        layer.hidden = hasModes
        return layer
    end

    local function createSearch(layer, options, selectedField)
        options.getSelected = options.getSelected or function() return state[selectedField] end
        options.setStatus = function(message)
            if not assetSearch.hidden and not layer.hidden then setStatus(message) end
        end
        options.label = label
        options.field = field
        options.button = button
        return modelSearch.create(layer, options)
    end

    createSearch(assetSearch, {
        kind = kind,
        width = assetWidth,
        names = names,
        select = selected,
        acceptsLoc = isLoc and selection.findLocShape or nil,
    }, assetFields[kind])

    local seqField = seqFields[kind]
    local seqSearch = makeSeqLayer()
    local allLabel = isLoc and "All" or "All Seq"
    local refreshAll = createSearch(seqSearch, {
        kind = "Seq", names = seqNames, select = seqSelected,
        width = sidebarWidth,
        caption = not hasModes and allLabel or nil,
    }, seqField)
    if not hasModes then return refreshAll end

    local modes = {}
    local modeLine = rectangle(animations, accentColour, true)
    local modeWidth = isNpc and 89 or 104
    local function showMode(active)
        for _, mode in ipairs(modes) do mode.layer.hidden = mode ~= active end
        modeLine:SetPos(active.x, 28)
        modeLine:SetSize(modeWidth, 2)
    end

    local modeChosen = false
    local function addMode(caption, layer, refresh, onShow)
        local x = #modes * (modeWidth + 6)
        local mode = { layer = layer, x = x, refresh = refresh }
        modes[#modes + 1] = mode
        button(animations, caption, x, 0, modeWidth, function()
            modeChosen = true
            showMode(mode)
            refresh()
            if onShow then onShow() end
        end, 26)
        return mode
    end

    local configuredMode
    local setConfiguredCatalog
    local catalogField = isNpc and "npcSeqNames" or "locSeqNames"
    if hasConfigured then
        local configuredLabel = isNpc and "Default" or "Configured"
        local animationDescription = configuredLabel:lower() .. " animations"
        local configuredSearch = makeSeqLayer()
        local refreshConfigured, setCatalog = createSearch(configuredSearch, {
            kind = "Seq", names = { count = 0, maxId = 0, source = configuredLabel .. " animations" },
            width = sidebarWidth, select = seqSelected,
        }, seqField)
        setConfiguredCatalog = setCatalog
        configuredMode = addMode(configuredLabel, configuredSearch, refreshConfigured, function()
            local catalog = view[catalogField]
            if not catalog then
                local article = isNpc and "an " or "a "
                setStatus("Select " .. article .. kind .. " to see its " .. animationDescription .. ".")
            elseif catalog.count == 0 then
                setStatus("No " .. animationDescription .. " for this " .. kind .. ". Choose " .. allLabel .. " to try a Seq.")
            end
        end)
    end

    if hasEmotes then
        local emoteSearch = makeSeqLayer()
        local seqByEmote, emoteBySeq, selectedEmote
        local refreshEmotes, setEmoteCatalog = createSearch(emoteSearch, {
            kind = "Emote", names = { count = 0, maxId = 0, source = "Player emotes" },
            width = sidebarWidth,
            getSelected = function()
                local seqId = state[seqField]
                if not seqId or not emoteBySeq then return nil end
                if seqByEmote[selectedEmote] == seqId then return selectedEmote end
                return emoteBySeq[seqId]
            end,
            select = function(emoteId)
                local seqId = seqByEmote[emoteId]
                if seqId then
                    selectedEmote = emoteId
                    seqSelected(seqId)
                else
                    setStatus("No body animation is available for this emote.")
                end
            end,
        }, seqField)
        addMode("Emotes", emoteSearch, refreshEmotes, function()
            if seqByEmote then return end
            local catalog
            catalog, seqByEmote, emoteBySeq = playerEmotes.load()
            setEmoteCatalog(catalog)
        end)
    end

    local allMode = addMode(allLabel, seqSearch, refreshAll)
    showMode(isLoc and configuredMode or allMode)
    if hasConfigured then
        local setCatalogField = isNpc and "setNpcSeqCatalog" or "setLocSeqCatalog"
        view[setCatalogField] = function(catalog)
            -- Prefer the BAS list when one is available, until the user picks a mode.
            if isNpc and not modeChosen then showMode(catalog.count > 0 and configuredMode or allMode) end
            setConfiguredCatalog(catalog)
        end
        if view[catalogField] then view[setCatalogField](view[catalogField]) end
    end
    return function()
        for _, mode in ipairs(modes) do mode.refresh() end
    end
end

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

-- PrettyUI hides this window on close, so reopening it keeps the player's
-- chosen position and the current viewer state.
function viewer.openWindow()
    if window and window.root and ui.Interfaces:GetInterface(window.interfaceID) then
        window:Show()
        return
    end
    -- The host can remove an interface on reload. Drop callbacks to its old
    -- components before building a new window.
    placement.setButton(nil)
    placement.cancel()
    window = nil
    selection.reset()
    view.npcBaseSet = nil
    view.npcSeqNames = nil
    view.setNpcSeqCatalog = nil
    view.locSeqNames = nil
    view.setLocSeqCatalog = nil

    local parent = ui.Interfaces:GetComponent(id.Component.TOPLEVEL_V2__PLUGIN_BUILD_LAYER_TOP)
    if not parent then return end

    -- Ask the active client for names when the viewer opens.
    npcNames = search.load("NPC")
    seqNames = search.load("Seq")
    view.names.npc = npcNames
    view.names.seq = seqNames
    local minWidth, minHeight = 1020, 650
    local width = math.max(minWidth, math.min(1200, parent.width))
    local height = math.max(minHeight, math.min(725, parent.height))
    window = prettyui.Window.new(parent, {
        title = "Model Viewer",
        width = width,
        height = height,
        minWidth = minWidth,
        minHeight = minHeight,
        xAnchor = 0.5,
        yAnchor = 0.5,
        x = -math.floor(width / 2),
        y = -math.floor(height / 2),
        resizable = true,
        -- Classic mode keeps the native interface locked.
        respectInterfaceLock = false,
        scrollable = false,
        destroyOnClose = false,
    })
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

    -- Each tab owns two browsers. Keep their queries while switching the shared preview.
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
        local animations = ui.Layer.new(sidebar)
        animations:SetSize(0, -animationFooter, 1, 1)
        animations.hidden = true
        tabs[kind] = { assets = assets, animations = animations }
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
        selection.clearSeq(view, state.tab)
        if seqRefresh[state.tab] then seqRefresh[state.tab]() end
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

    local placementControls = ui.Layer.new(sidebar)
    placementControls:SetPos(0, -92, 0, 1)
    placementControls:SetSize(0, 92, 1, 0)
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
    local drag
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

    local function drawHeight()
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
        applyPreviewTransform()
        setStatus("Model centered.")
    end)

    button(actions, "Fit model", 80, 0, 84, function()
        local minX, maxX, minY, maxY, minZ, maxZ = getFitBounds()
        local pan = state.pan[state.tab]
        pan.x, pan.y = 0, 0
        state.heightShift[state.tab] = 0
        if not minX then
            -- Raw models and Objs have no size data in the client API.
            state.fitCentre[state.tab] = nil
            drawHeight()
            setDistance(math.max(1200, state.height * 2.5))
            setStatus("No size data for this model. Use zoom and the Y slider.")
            return
        end

        local angle = state.rotation[state.tab]
        local yaw, pitch = math.rad(angle.yaw), math.rad(angle.pitch)
        local xRadius = math.max(math.abs(minX), math.abs(maxX))
        local yRadius = (maxY - minY) / 2
        local zRadius = math.max(math.abs(minZ), math.abs(maxZ))
        local across = math.abs(math.cos(yaw)) * xRadius + math.abs(math.sin(yaw)) * zRadius
        local along = math.abs(math.sin(yaw)) * xRadius + math.abs(math.cos(yaw)) * zRadius
        local vertical = math.abs(math.cos(pitch)) * yRadius + math.abs(math.sin(pitch)) * along
        local depth = math.abs(math.cos(pitch)) * along + math.abs(math.sin(pitch)) * yRadius
        local tanHalfFov = math.tan(math.rad(25))
        local distance = depth + 1.2 * math.max(
            vertical / tanHalfFov,
            across / (tanHalfFov * group.width / group.height)
        )
        state.fitCentre[state.tab] = (minY + maxY) / 2
        drawHeight()
        setDistance(math.max(1200, distance))
        setStatus("Fit estimated from config size. Use the Y slider or zoom to adjust it.")
    end)

    button(actions, "Reset view", 170, 0, 94, function()
        local angle = state.rotation[state.tab]
        local pan = state.pan[state.tab]
        angle.yaw, angle.pitch = 0, 0
        pan.x, pan.y = 0, 0
        state.fitCentre[state.tab] = nil
        state.heightShift[state.tab] = 0
        drawHeight()
        setDistance(math.max(1200, state.height * 2.5))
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
    local function applyBackground(colour)
        local rgb = math.floor(colour / 256)
        if state.background == rgb then return end
        state.background = rgb
        background.rgba = rgb * 256 + 255
    end
    local backgroundPicker = prettyui.ColourPicker.new(backgroundControls, {
        x = 92, y = 2, buttonSize = 26,
        value = state.background * 256 + 255,
        alphaSlider = false,
        windowTitle = "Model preview background",
        onChange = function(_, colour) applyBackground(colour) end,
    })
    local resetBackgroundWidth = 132
    local resetBackgroundButton = button(controls, "Reset background", 0, 29, resetBackgroundWidth, function()
        local colour = defaultBackground * 256 + 255
        backgroundPicker:SetValue(colour)
        applyBackground(colour)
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
    -- Switching tabs restores that tab's selected asset and Seq.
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
            panels.animations.hidden = kind ~= tab
        end
        locShapes.hidden = tab ~= "loc"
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
            if not seqRefresh.obj then
                objNames = objNames or search.load("Obj")
                view.names.obj = objNames
                seqRefresh.obj = makeSearchPanels(tabs.obj, "Obj", objNames,
                    function(objId) selection.selectObj(view, objId) end,
                    function(seqId) selection.setSeq(view, "obj", seqId) end)
            end
            if previous ~= "obj" then
                if state.objId then
                    selection.selectObj(view, state.objId)
                else
                    model:SetModel(ui.ModelType.NONE, 0)
                    model.animID = -1
                    assetInfo.content = "Select an Obj"
                    view.setClientName("")
                    view.setSeqInfo("No Seq selected")
                    setDistance(state.objDistance or 1750)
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
                    setDistance(state.locDistance or 1750)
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
    window:Show()
    drawHeight()
end

function viewer.shutdown()
    placement.shutdown()
    if window then window:Destroy() end
end

return viewer
