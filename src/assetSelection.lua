-- Updates the shared preview and placement when a catalog asset or animation is selected.
local placement = require("src/placement")
local search = require("src/search")
local npcAnimationSets

local selection = {}
local locConfig
local parts = {}
local firstLocShapes = {}

local function showInfo(view, kind, assetId, clientName, asset)
    local displayName = search.displayName(kind, assetId, asset)
    view.info.content = kind .. " " .. assetId .. (displayName and (" — " .. displayName) or "")
    view.setClientName(clientName or "")
end

local shapeNames = {
    [0] = "WALL_STRAIGHT", [1] = "WALL_DIAGONALCORNER", [2] = "WALL_L",
    [3] = "WALL_SQUARECORNER", [4] = "WALLDECOR_STRAIGHT_NOOFFSET",
    [5] = "WALLDECOR_STRAIGHT_OFFSET", [6] = "WALLDECOR_DIAGONAL_OFFSET",
    [7] = "WALLDECOR_DIAGONAL_NOOFFSET", [8] = "WALLDECOR_DIAGONAL_BOTH",
    [9] = "WALL_DIAGONAL", [10] = "CENTREPIECE_STRAIGHT",
    [11] = "CENTREPIECE_DIAGONAL", [12] = "ROOF_STRAIGHT",
    [13] = "ROOF_DIAGONAL_WITH_ROOFEDGE", [14] = "ROOF_DIAGONAL",
    [15] = "ROOF_L_CONCAVE", [16] = "ROOF_L_CONVEX",
    [17] = "ROOF_FLAT", [18] = "ROOFEDGE_STRAIGHT",
    [19] = "ROOFEDGE_DIAGONALCORNER", [20] = "ROOFEDGE_L",
    [21] = "ROOFEDGE_SQUARECORNER", [22] = "GROUNDDECOR",
    [23] = "WALL_L_ALT", [24] = "WALLDECOR_DIAGONAL_BOTH_ALT",
}

-- Each tab keeps its own Seq while sharing the preview and placed model.
local seqFields = { npc = "seqId", models = "assetSeqId", loc = "locSeqId", obj = "objSeqId" }
local seqStatus = {
    npc = "Seq applied. An incompatible skeleton may show no movement.",
    models = "Seq applied to model. An incompatible rig may show no movement.",
    loc = "Seq applied to Loc models. Some models may not animate.",
    obj = "Seq applied to Obj. Most items have no compatible animation.",
}

local function showSeq(view, seqId, name)
    view.setSeqInfo("Seq " .. seqId .. "  " .. (name or view.names.seq[seqId] or ""))
    view.baseSetHint.hidden = true
end

local function showStillNpc(view)
    view.setSeqInfo(view.npcBaseSet or "No Seq selected")
    view.baseSetHint.hidden = view.npcBaseSet == nil or (view.npcSeqNames ~= nil and view.npcSeqNames.count > 0)
end

-- A Seq in the catalog may be absent from this game cache. Check it before
-- replacing the animation currently shown in the preview.
function selection.setSeq(view, kind, seqId)
    local seq = config.Seq.FromID(seqId)
    if not seq then
        view.setStatus("Seq " .. seqId .. " is unavailable in this game cache.")
        return
    end

    view.state[seqFields[kind]] = seqId
    view.model.animID = seqId
    if kind == "npc" then view.state.npcSeqMode = "manual" end
    if kind == "loc" then
        for _, part in ipairs(parts) do part.animID = seqId end
    end
    placement.setAnimation(kind, seqId)
    showSeq(view, seqId, view.names.seq[seqId] or seq.configName)
    view.setStatus(seqStatus[kind])
end

function selection.clearSeq(view, kind)
    view.state[seqFields[kind]] = nil
    view.model.animID = -1
    if kind == "loc" then
        for _, part in ipairs(parts) do part.animID = -1 end
    end
    placement.setAnimation(kind, -1)
    if kind == "npc" then
        view.state.npcSeqMode = "manual"
        showStillNpc(view)
    else
        view.setSeqInfo("No Seq selected")
    end
end

-- The BAS config identifies the set. Resolve its known members by client
-- ID so a missing Seq stays out of the list and cannot autoplay.
local movementRoles = {
    { 0, "Walk forward" }, { 40, "Walk back" }, { 41, "Walk left" }, { 42, "Walk right" },
    { 6, "Run" }, { 7, "Run back" }, { 8, "Run left" }, { 9, "Run right" },
    { 2, "Crawl" }, { 3, "Crawl back" }, { 4, "Crawl left" }, { 5, "Crawl right" },
    { 38, "Turn" }, { 39, "Turn" },
    { 46, "Additional" }, { 47, "Additional" }, { 48, "Additional" },
    { 49, "Additional" }, { 50, "Additional" }, { 51, "Additional" },
}

local function loadNpcSeqs(group)
    local catalog = { count = 0, maxId = 0, source = "Default animations", labels = {} }
    if not group then return catalog end
    local function add(id, role)
        if id == nil then return nil end
        local searchRole = role:upper():gsub("%s+", "_")
        if catalog[id] then
            catalog[id] = catalog[id] .. " " .. searchRole
            return id
        end
        local seq = config.Seq.FromID(id)
        if not seq then return nil end
        catalog[id] = searchRole .. " " .. (seq.configName or "")
        catalog.labels[id] = role
        catalog.count = catalog.count + 1
        catalog.maxId = math.max(catalog.maxId, id)
        return id
    end
    local idleId = add(group[1], "Idle")
    for _, id in ipairs(group.idleVariants or {}) do
        -- Pick the first available idle variant for a repeatable preview.
        local variant = add(id, "Idle variant")
        idleId = idleId or variant
    end
    for _, entry in ipairs(movementRoles) do
        add(group[entry[1]], entry[2])
    end
    return catalog, idleId
end

-- The catalog lists IDs from the client, but the active cache decides whether
-- a particular NPC can be drawn.
function selection.selectNpc(view, npcId)
    local npcConfig = config.NPC.FromID(npcId)
    if not npcConfig then
        view.setStatus("NPC " .. npcId .. " is unavailable in this game cache.")
        return
    end

    local state = view.state
    local changed = state.npcId ~= npcId
    -- Returning from another tab keeps the chosen framing. A different NPC
    -- starts centered with a distance estimated from its overlay height.
    if changed then
        state.npcDistance = nil
        state.fitCentre.npc = nil
        state.pan.npc.x, state.pan.npc.y = 0, 0
    end
    state.npcId = npcId
    -- The overlay height can be absent or unrelated to a particular pose.
    state.height = npcConfig.overlayHeight > 0 and npcConfig.overlayHeight or 700

    local baseSet = npcConfig.bas
    local baseName = baseSet and baseSet.configName
    local group
    if baseSet then
        npcAnimationSets = npcAnimationSets or require("src/npcAnimationSets")
        group = npcAnimationSets and npcAnimationSets[baseSet.id]
    end
    local catalog, idleId = loadNpcSeqs(group)
    if changed or not state.npcSeqMode then
        -- Unmapped NPCs can still share a manually chosen Seq for comparison.
        -- Drop an automatic idle when leaving the NPC that selected it.
        if group or state.npcSeqMode == "idle" then state.seqId = idleId end
        state.npcSeqMode = idleId and "idle" or "manual"
    end
    view.npcSeqNames = catalog
    local baseSuffix = baseName and baseName ~= "" and (" — " .. baseName) or ""
    view.npcBaseSet = baseSet and ("Base set " .. baseSet.id .. baseSuffix) or nil

    view.model:SetModel(ui.ModelType.NPC_MODEL, npcId)
    view.model.animID = state.seqId or -1
    placement.setAsset("npc", npcId, view.model.animID, state.height)
    view.setDistance(state.npcDistance or math.max(1200, state.height * 2.5))
    showInfo(view, "NPC", npcId, view.names.npc[npcId], npcConfig)
    if view.setNpcSeqCatalog then view.setNpcSeqCatalog(catalog) end
    if state.seqId then
        showSeq(view, state.seqId)
    else
        showStillNpc(view)
    end
    view.setStatus((baseSet or state.seqId) and "NPC loaded." or "NPC loaded. Choose a Seq under All Seq.")
end

function selection.selectModel(view, assetId)
    local state = view.state
    if state.assetId ~= assetId then
        state.assetDistance = nil
        state.fitCentre.models = nil
        state.pan.models.x, state.pan.models.y = 0, 0
    end
    state.assetId = assetId
    -- Plain model IDs have no config object with bounds or cache validation.
    -- Start from a neutral camera and let the user adjust unusual assets.
    state.height = 700

    view.model:SetModel(ui.ModelType.MODEL, assetId)
    view.model.animID = state.assetSeqId or -1
    placement.setAsset("models", assetId, view.model.animID, state.height)
    view.setDistance(state.assetDistance or math.max(1200, state.height * 2.5))
    showInfo(view, "Model", assetId, view.names.models[assetId])
    view.setSeqInfo(state.assetSeqId and ("Seq " .. state.assetSeqId .. "  " .. view.names.seq[state.assetSeqId])
        or "No Seq selected")
    view.setStatus("Model asset selected. Use camera distance to adjust the preview.")
end

-- An Obj ID identifies an item, not a raw model asset. The OBJECT model type
-- lets the client choose the item's model from its Obj config.
function selection.selectObj(view, objId)
    local obj = config.Obj.FromID(objId)
    if not obj then
        view.setStatus("Obj " .. objId .. " is unavailable in this game cache.")
        return
    end

    local state = view.state
    if state.objId ~= objId then
        state.objDistance = nil
        state.fitCentre.obj = nil
        state.pan.obj.x, state.pan.obj.y = 0, 0
    end
    state.objId = objId
    -- The API does not expose item model bounds, so start with a neutral fit.
    state.height = 700

    view.model:SetModel(ui.ModelType.OBJECT, objId)
    view.model.animID = state.objSeqId or -1
    placement.setAsset("obj", objId, view.model.animID, state.height)
    view.setDistance(state.objDistance or 1750)
    showInfo(view, "Obj", objId, view.names.obj[objId], obj)
    view.setSeqInfo(state.objSeqId and ("Seq " .. state.objSeqId .. "  " .. view.names.seq[state.objSeqId])
        or "No Seq selected")
    view.setStatus("Obj loaded. Use camera distance to adjust the preview.")
end

function selection.clearParts()
    for _, part in ipairs(parts) do part:Destroy() end
    parts = {}
end


-- The host can remove the previous window on reload. Its components are
-- already gone, so forget their references before building the new preview.
function selection.reset()
    parts = {}
    locConfig = nil
end

local function loadLocSeqs(view, loc)
    local names = { count = 0, maxId = 0, source = "Configured animations" }
    local function add(seq)
        local seqId = seq and seq.id
        if type(seqId) ~= "number" or seqId < 0 then return nil end
        if not names[seqId] then
            names[seqId] = view.names.seq[seqId] or seq.configName or tostring(seqId)
            names.maxId = math.max(names.maxId, seqId)
            names.count = names.count + 1
        end
        return seqId
    end
    local defaultId = add(loc.defaultAnimation)
    for _, seq in pairs(loc.animations or {}) do add(seq) end
    view.locSeqNames = names
    return defaultId
end

-- The Loc ID catalog includes MultiLoc selectors and other entries with no
-- direct models. Cache the first drawable shape for search and selection.
function selection.findLocShape(locId)
    local cached = firstLocShapes[locId]
    if cached ~= nil then return cached or nil end
    local loc = config.Loc.FromID(locId)
    if loc then
        for index, shape in ipairs(loc.locShapeTypes) do
            if #loc:GetModelIDs(shape) > 0 then
                firstLocShapes[locId] = index
                return index
            end
        end
    end
    firstLocShapes[locId] = false
    return nil
end

-- A Loc can use several model IDs, and each supported shape can use a
-- different set. Draw those IDs together in the same preview group.
local function setShape(view)
    selection.clearParts()
    local state = view.state
    local shapes = locConfig.locShapeTypes
    local shape = shapes[state.shapeIndex]
    state.height = 700
    showInfo(view, "Loc", state.locId, view.names.loc[state.locId], locConfig)

    if not shape then
        placement.setLoc(nil)
        view.model:SetModel(ui.ModelType.NONE, 0)
        view.model.animID = -1
        view.shapeInfo.content = locConfig.isMultiLoc and "MultiLoc: no direct shape" or "No model shapes"
        view.shapePage.content = "0 / 0"
        view.setSeqInfo("No model for this Loc")
        view.setDistance(state.locDistance or 1750)
        view.setStatus("This Loc has no direct model to preview.")
        return
    end

    view.shapeInfo.content = (shapeNames[shape] or "Shape") .. " (" .. shape .. ")"
    view.shapePage.content = state.shapeIndex .. " / " .. #shapes
    local ids = locConfig:GetModelIDs(shape)
    if #ids == 0 then
        placement.setLoc(nil)
        view.model:SetModel(ui.ModelType.NONE, 0)
        view.model.animID = -1
        view.setSeqInfo("No model for this shape")
        view.setDistance(state.locDistance or 1750)
        view.setStatus("This shape has no model to preview.")
        return
    end

    view.model:SetModel(ui.ModelType.MODEL, ids[1])
    view.model.animID = state.locSeqId or -1
    for index = 2, #ids do
        local part = ui.Model.new(view.group)
        part:SetSize(0, 0, 1, 1)
        part.clickthrough = true
        part:SetModel(ui.ModelType.MODEL, ids[index])
        part.animID = view.model.animID
        parts[#parts + 1] = part
    end
    placement.setLoc(ids, locConfig, state.locSeqId)
    if state.locSeqId then
        showSeq(view, state.locSeqId, view.locSeqNames[state.locSeqId])
    else
        view.setSeqInfo("No Seq selected")
    end
    view.setDistance(state.locDistance or 1750)
    view.setStatus("Loc shape loaded. Use camera distance to adjust the preview.")
end

function selection.selectLoc(view, locId)
    local found = config.Loc.FromID(locId)
    if not found then
        view.setStatus("Loc " .. locId .. " is unavailable in this game cache.")
        return
    end
    local state = view.state
    local changed = state.locId ~= locId
    if changed then
        state.locDistance = nil
        state.fitCentre.loc = nil
        state.pan.loc.x, state.pan.loc.y = 0, 0
        state.shapeIndex = selection.findLocShape(locId) or 1
    end
    if changed or not view.locSeqNames then
        local defaultId = loadLocSeqs(view, found)
        if changed then state.locSeqId = defaultId end
        if view.setLocSeqCatalog then view.setLocSeqCatalog(view.locSeqNames) end
    end
    state.locId = locId
    locConfig = found
    setShape(view)
end

function selection.stepShape(view, delta)
    if not locConfig then return end
    local count = #locConfig.locShapeTypes
    if count == 0 then return end
    view.state.shapeIndex = ((view.state.shapeIndex - 1 + delta) % count) + 1
    view.state.fitCentre.loc = nil
    setShape(view)
end

function selection.applyLocTransform(view, position, rotation)
    local scale = Vector3.new(1, 1, 1)
    if locConfig then
        -- Loc offsets apply before scale, followed by the post-offset.
        local offset, post = locConfig.modelOffset, locConfig.modelPostOffset
        scale = locConfig.modelScale
        position = Vector3.new(
            position.x + offset.x * scale.x + post.x,
            position.y + offset.y * scale.y + post.y,
            position.z + offset.z * scale.z + post.z
        )
    end
    view.model:SetTransform(position, rotation, scale, 0)
    for _, part in ipairs(parts) do
        part:SetTransform(position, rotation, scale, 0)
    end
end

return selection
