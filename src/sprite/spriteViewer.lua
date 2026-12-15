-- Owns the Sprite Viewer window, search results, current selection, and tooltip lifetime.
local catalog = require("src/sprite/catalog")
local grid = require("src/sprite/grid")
local preview = require("src/sprite/preview")
local controls = require("src/ui/components/controls")
local colourPicker = require("src/ui/colourPicker")
local tooltip = require("src/ui/components/compactTooltip")
local windows = require("src/ui/windows/toolWindow")

local viewer = {}
local window, tip, cancelDrag

function viewer.cancelInput()
    if cancelDrag then cancelDrag() end
    if tip then tip:hide() end
end

function viewer.shutdown()
    if tip then tip:destroy() end
    if window then colourPicker.close(window) end
    windows.destroy(window)
    window, tip, cancelDrag = nil, nil, nil
end

function viewer.update()
    if not window then return end
    if windows.isAttached(window) then
        windows.update(window)
    else
        viewer.shutdown()
    end
end

function viewer.openWindow()
    if windows.show(window) then return end
    viewer.shutdown()
    window = windows.create({
        title = "Sprite Viewer", style = "stone", width = 1110, height = 560, minWidth = 980, minHeight = 480,
    }, function()
        viewer.cancelInput()
        colourPicker.close(window)
    end)
    if not window then return end

    local content = window.content
    local inset, columnGap = 10, 12
    local gridTop, pagerHeight = 66, 28
    local pagerTop = gridTop + grid.height + 8
    local browser = ui.Layer.new(content)
    browser:SetPos(inset, inset)
    browser:SetSize(grid.width, pagerTop + pagerHeight)

    -- The fixed grid sets the window minimum. Only the preview uses extra space.
    local previewX = inset + grid.width + columnGap
    local details = ui.Layer.new(content)
    details:SetPos(previewX, inset)
    details:SetSize(-previewX - inset, -2 * inset, 1, 1)

    local select
    select, cancelDrag = preview.create(details, window)
    tip = tooltip.new(window.surface, window.isAttached, { dismissWhenTargetUnavailable = true })

    local entries = catalog.load()
    local matches, page, pageCount = entries, 1, 1
    local filter = catalog.filters[1]
    local count = controls.label(browser, "", 0, 35, 1)
    count:SetPos(179, 35)
    count:SetWidth(-179, 1)
    local cells = ui.Layer.new(browser)
    cells:SetPos(0, gridTop)
    cells:SetSize(grid.width, grid.height)
    local showMatches = grid.create(cells, tip, select)

    local pagerWidth, buttonWidth = 332, 76
    local pager = ui.Layer.new(browser)
    pager:SetPos((grid.width - pagerWidth) // 2, pagerTop)
    pager:SetSize(pagerWidth, pagerHeight)
    local previous, nextPage, pageField
    controls.label(pager, "Page", 91, 3, 36)
    local pageTotal = controls.label(pager, "", 184, 3, 60)
    local function showPage(number, autoSelect)
        page = math.max(1, math.min(number, pageCount))
        local first = (page - 1) * grid.pageSize + 1
        local last = math.min(first + grid.pageSize - 1, #matches)
        local items = {}
        for index = first, last do items[#items + 1] = matches[index] end
        showMatches(items, autoSelect and #matches == 1)
        previous.enabled, nextPage.enabled = page > 1, page < pageCount
        pageField.enabled = pageCount > 1
        pageField.content = #matches > 0 and tostring(page) or ""
        pageTotal.content = #matches > 0 and ("of " .. pageCount) or ""
    end

    previous = controls.positionedButton(pager, "Previous", 0, 0, buttonWidth, function() showPage(page - 1) end, 28)
    nextPage = controls.positionedButton(pager, "Next", pagerWidth - buttonWidth, 0, buttonWidth, function() showPage(page + 1) end, 28)
    pageField = controls.input(pager, {
        x = 128, y = 0, width = 52, maxLength = 8,
        filterMode = ui.InputFieldFilterMode.NUMBERS_AS_TEXT,
        onSubmit = function(value) showPage(math.tointeger(value) or page) end,
    })

    local function search(query)
        matches = catalog.find(entries, query, filter.includes)
        pageCount = math.max(1, math.ceil(#matches / grid.pageSize))
        if #entries == 0 then
            count.content = "The sprite list is unavailable."
        elseif #matches == 0 then
            count.content = "No matching sprites"
        else
            count.content = #matches .. (#matches == 1 and " sprite" or " sprites")
        end
        showPage(1, query ~= "")
    end

    local query = controls.input(browser, {
        x = 0, y = 0, width = browser.width - 85, maxLength = 160,
        placeholder = "Search by sprite name or ID", onSubmit = search,
    })
    query:SetWidth(-85, 1)
    local searchButton = controls.positionedButton(browser, "Search", 0, 0, 78, function()
        search(query.content)
    end, 28)
    searchButton:SetPos(-78, 0, 1, 0)
    local dropdown = ui.List.new(browser)
    dropdown:SetPos(0, 34)
    dropdown:SetSize(164, 26)
    dropdown.stylesheetID = id.StyleSheet.DROPDOWN_DEFAULT
    dropdown.dropdownMaxVisibleEntries = math.min(8, #catalog.filters)
    dropdown.maxSelected = 1
    local labels = {}
    for index, option in ipairs(catalog.filters) do labels[index] = option.label end
    -- The native dropdown selects the first entry by default. Its generated
    -- IDs can start at zero while the Lua filter table starts at one.
    dropdown:SetEntries(labels)
    local firstEntryId = dropdown:HasEntry(0) and 0 or 1
    dropdown:Subscribe(ui.Hook.ONSELECTIONCHANGED, function(_, entryId, event)
        if event ~= ui.SelectionChangeEvent.SELECTED then return end
        local selectedFilter = catalog.filters[entryId - firstEntryId + 1]
        if selectedFilter and selectedFilter ~= filter then
            filter = selectedFilter
            search(query.content)
        end
    end)
    search("")
end

return viewer
