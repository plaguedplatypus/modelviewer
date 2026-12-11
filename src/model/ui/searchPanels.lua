-- Builds asset and animation search panels, including configured and emote modes.
local modelSearch = require("src/model/modelSearch")
local selection = require("src/model/assetSelection")
local playerEmotes = require("src/model/catalog/playerEmotes")
local controls = require("src/ui/components/controls")
local button = controls.positionedButton

local searchPanels = {}

-- NPCs, Locs, Objs, Seqs, and raw assets use the same sparse-ID catalog search.
-- Each tab keeps its asset search and mounts Seq searches when it has an animation panel.
local assetFields = { NPC = "npcId", Model = "assetId", Loc = "locId", Obj = "objId" }
local seqFields = { NPC = "seqId", Model = "assetSeqId", Loc = "locSeqId" }
function searchPanels.create(window, panels, kind, names, selected, seqSelected, options)
    local view, seqNames = options.view, options.seqNames
    local setStatus = view.setStatus
    local assetSearch, animations = panels.assets, panels.animations
    local isLoc, isNpc = kind == "Loc", kind == "NPC"
    local function createSearch(layer, searchOptions, selectedField)
        searchOptions.getSelected = function() return view.state[selectedField] end
        searchOptions.setStatus = function(message)
            if not assetSearch.hidden and not layer.hidden then setStatus(message) end
        end
        searchOptions.label = options.label
        searchOptions.field = options.field
        searchOptions.button = button
        return modelSearch.create(layer, searchOptions, window)
    end

    createSearch(assetSearch, {
        kind = kind,
        width = options.assetWidth,
        names = names,
        select = selected,
        acceptsLoc = isLoc and selection.findLocShape or nil,
    }, assetFields[kind])

    if not animations then return end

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

    local seqField = seqFields[kind]
    local seqSearch = makeSeqLayer()
    local allLabel = isLoc and "All" or "All Seq"
    local refreshAll = createSearch(seqSearch, {
        kind = "Seq", names = seqNames, select = seqSelected,
        width = options.sidebarWidth,
        caption = not hasModes and allLabel or nil,
    }, seqField)
    if not hasModes then return refreshAll end

    local modes = {}
    local modeLine = controls.fill(animations, options.accentColour, 0, 0, 0, 0)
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
            width = options.sidebarWidth, select = seqSelected,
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
        local emoteCatalog
        local refreshEmotes, setEmoteCatalog = createSearch(emoteSearch, {
            kind = "Seq", names = { count = 0, maxId = 0, source = "Player emotes" },
            width = options.sidebarWidth, select = seqSelected,
        }, seqField)
        addMode("Emotes", emoteSearch, refreshEmotes, function()
            if emoteCatalog then return end
            emoteCatalog = playerEmotes.load(seqNames)
            setEmoteCatalog(emoteCatalog)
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

return searchPanels
