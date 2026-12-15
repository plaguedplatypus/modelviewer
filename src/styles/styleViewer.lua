-- Owns the StyleSheet Viewer window, search, and selected preview.
local catalog = require("src/styles/catalog")
local preview = require("src/styles/preview")
local listView = require("src/styles/listView")
local controls = require("src/ui/components/controls")
local windows = require("src/ui/windows/toolWindow")
local colourPicker = require("src/ui/colourPicker")

local viewer = {}
local window, available

local function layer(parent, x, y, width, height, relativeWidth, relativeHeight)
    local item = ui.Layer.new(parent)
    item:SetPos(x, y)
    item:SetSize(width, height, relativeWidth or 0, relativeHeight or 0)
    return item
end

local function dropdown(parent, options, x, y, width, onSelect)
    local input = ui.List.new(parent)
    input:SetPos(x, y)
    input:SetSize(width, 26)
    input.stylesheetID = id.StyleSheet.DROPDOWN_DEFAULT_LEGACY
    input.dropdownMaxVisibleEntries = math.min(8, #options)
    input.maxSelected = 1
    input.clickthrough = false
    local labels = {}
    for index, option in ipairs(options) do labels[index] = option.label end
    input:SetEntries(labels)
    local firstId = input:HasEntry(0) and 0 or 1
    input:Subscribe(ui.Hook.ONSELECTIONCHANGED, function(_, entryId, event)
        local option = options[entryId - firstId + 1]
        if event == ui.SelectionChangeEvent.SELECTED and option then onSelect(option) end
    end)
    return input
end

function viewer.shutdown()
    if window then colourPicker.close(window) end
    windows.destroy(window)
    window, available = nil, nil
end

function viewer.update()
    if not window then return end
    if windows.isAttached(window) then windows.update(window) else viewer.shutdown() end
end

function viewer.openWindow()
    if windows.show(window) then return end
    viewer.shutdown()
    window = windows.create({
        title = "StyleSheet Viewer", style = "stone", width = 1010, height = 730,
        minWidth = 855, minHeight = 640,
    }, function() colourPicker.close(window) end)
    if not window then return end

    available = catalog.load()
    local content = window.content
    local left = layer(content, 10, 10, 302, -20, 0, 1)
    local right = layer(content, 324, 10, -334, -20, 1, 1)
    local selected
    local matches = {}
    local filter = "all"
    local searchStyles, selectStyle

    local query = controls.input(left, {
        x = 0, y = 0, width = 227, maxLength = 160, placeholder = "Search by stylesheet name or ID",
        onSubmit = function() searchStyles() end,
    })
    controls.positionedButton(left, "Search", 233, 0, 69, function() searchStyles() end, 28)
    local filters = { { label = "All component types", key = "all" } }
    for _, component in ipairs(catalog.types) do filters[#filters + 1] = component end
    local filterMenu = dropdown(left, filters, 0, 34, 180, function(option)
        filter = option.key
        searchStyles()
    end)
    local count = controls.label(left, "", 187, 37, 115)
    local resultPanel = layer(left, 0, 68, 302, -68, 0, 1)
    local showResults = listView.new(resultPanel, window, 0.82, function(entry) selectStyle(entry) end)
    -- Keep the expanded filter above the results so it can receive input.
    filterMenu:MoveToFront()

    local title = controls.label(right, "StyleSheet preview", 0, 0, 1, controls.gold)
    title:SetWidth(0, 1)
    local componentLabel = controls.label(right, "", 0, 25, 1)
    componentLabel:SetWidth(0, 1)
    local stage = layer(right, 0, 51, 0, -144, 1, 1)
    local showPreview = preview.mount(stage, window)

    local function copyField(label, position)
        local caption = controls.label(right, label, 0, 0, 102)
        caption:SetPos(0, position, 0, 1)
        local set, field = controls.copyField(right, { x = 0, y = 0, width = 1, height = 24 })
        field:SetPos(105, position, 0, 1)
        field:SetWidth(-105, 1)
        return set
    end

    local setName, setId, setReference = copyField("Name", -80), copyField("ID", -53), copyField("Lua reference", -26)

    local function refreshPreview()
        componentLabel.content = selected and (selected.component.label .. " (" .. selected.confidence .. ")") or ""
        showPreview(selected)
    end

    selectStyle = function(entry)
        selected = entry
        title.content = selected and (entry.name or ("Stylesheet " .. entry.id)) or "StyleSheet preview"
        setName(selected and entry.name)
        setId(selected and tostring(entry.id))
        setReference(selected and catalog.reference(entry))
        showResults(matches, selected, true)
        refreshPreview()
    end

    searchStyles = function()
        matches = available and available.find(query.content, filter) or {}
        count.content = available and (#matches .. " styles") or "Catalog unavailable"
        showResults(matches, selected)
    end
    searchStyles()
    refreshPreview()
end

return viewer
