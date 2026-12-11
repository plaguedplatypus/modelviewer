-- Draws and pages the asset and animation catalogs in the viewer's side columns.
local modelCatalog = require("src/model/catalog/modelCatalog")
local search = require("src/search")
local catalogCategories = require("src/model/catalog/catalogCategories")
local rowScroll = require("src/ui/components/rowScroll")

local modelSearch = {}
local catalogBatchSize = 3000
local locBatchSize = 100

-- Return callbacks to refresh highlighting and replace the catalog.
-- Replacing the catalog keeps the query without applying a matching result.
-- acceptsLoc is optional and filters Loc IDs to shapes with a model.
-- A catalog can supply row labels by ID separately from its searchable names.
-- width is the usable column width in interface units. The rows fill its height.
function modelSearch.create(parent, options, window)
    local kind, names = options.kind, options.names
    local selected, getSelected = options.select, options.getSelected
    local setStatus, acceptsLoc = options.setStatus, options.acceptsLoc
    local label, field, button = options.label, options.field, options.button
    local groups = catalogCategories[kind]
    local width = options.width
    local includeName
    local y = groups and 36 or 0
    local pageX = options.caption and 110 or 65
    local prevX = width - 106
    label(parent, options.caption or kind, 0, y, pageX, 0xF3C971FF)
    local pageText = label(parent, "", pageX, y, prevX - pageX - 6)
    pageText.alignHorizontal = ui.AlignMode.CENTRE
    local input = field(parent, "", 0, y + 29, width - 72)
    input.emptyText = "ID or name"

    -- Native lists keep selected rows, which prevents selecting the same NPC
    -- or Seq again. Reuse a few clickable rows and scroll their contents.
    local listTop = y + 67
    local panel = ui.Layer.new(parent)
    panel:SetPos(0, listTop)
    panel:SetSize(width, -listTop, 0, 1)
    panel.clickthrough = false
    local background = ui.Rectangle.new(panel)
    background:SetSize(0, 0, 1, 1)
    background.fill = true
    background.rgba = 0x1B1917FF
    background.clickthrough = false

    local rowHeight = 20
    local rowWidth = width - rowScroll.barWidth - 3 * rowScroll.inset
    local visibleRows = 0
    local rows = {}
    local displayNames = {}
    local matches = {}
    local filtering = false
    local page = 1
    -- Paging avoids creating a UI component for every entry in a large catalog.
    local pageSize = 500
    local first, last = 1, 0
    local renderRows
    local scroll = rowScroll.create(panel, window, rowHeight, function() renderRows() end)
    scroll.view:BindWheel(background)

    local function addRow(index)
        local row = ui.Layer.new(scroll.view.content)
        row:SetPos(0, (index - 1) * rowHeight)
        row:SetSize(rowWidth, rowHeight)
        row.clickthrough = false
        local shade = ui.Rectangle.new(row)
        shade:SetSize(rowWidth, rowHeight)
        shade.fill = true
        shade.rgba = 0x282521FF
        shade.clickthrough = true
        local text = label(row, "", 5, 0, rowWidth - 10)
        text.maxLines = 1
        rows[index] = { root = row, shade = shade, text = text }
        row:Subscribe(ui.Hook.ONCLICK, function()
            local matchId = rows[index].id
            if matchId then
                selected(matchId)
                renderRows()
            end
            return false
        end)
        scroll.view:BindWheel(row)
        row:Subscribe(ui.Hook.ONMOUSEOVER, function()
            shade.rgba = rows[index].isSelected and 0x806538FF or 0x494039FF
        end)
        row:Subscribe(ui.Hook.ONMOUSELEAVE, function()
            shade.rgba = rows[index].isSelected and 0x66502DFF or 0x282521FF
        end)
    end

    -- Refill the visible rows as the page scrolls. Reusing row components also
    -- avoids the native List selection state that blocked repeated clicks.
    renderRows = function()
        local offset = scroll.getOffset()
        local selectedId = getSelected()
        for index, row in ipairs(rows) do
            local resultIndex = first + offset + index - 1
            row.id = index <= visibleRows and resultIndex <= last and matches[resultIndex] or nil
            row.root.hidden = row.id == nil
            row.isSelected = row.id ~= nil and row.id == selectedId
            row.shade.rgba = row.isSelected and 0x66502DFF or 0x282521FF
            row.text.rgba = row.isSelected and 0xF3C971FF or 0xE8DDC7FF
            if row.id then
                local displayName = displayNames[row.id]
                if displayName == nil then
                    displayName = (names.labels and names.labels[row.id]) or modelCatalog.displayName(kind, row.id) or names[row.id]
                    displayNames[row.id] = displayName
                end
                row.text.content = row.id .. "  " .. displayName
            end
        end
    end

    local function resizeRows()
        visibleRows = scroll.resize()
        for index = #rows + 1, visibleRows do addRow(index) end
        scroll.setRange(last - first + 1, visibleRows, true)
        renderRows()
    end

    local border = ui.Rectangle.new(panel)
    border:SetSize(0, 0, 1, 1)
    border.fill = false
    border.outlineThickness = 1
    border.rgba = 0x665B4DFF
    border.clickthrough = true

    local function showPage(keepScroll, quiet)
        local pageCount = math.max(1, math.ceil(#matches / pageSize))
        pageText.content = page .. " / " .. (filtering and "..." or pageCount)
        first = (page - 1) * pageSize + 1
        last = math.min(first + pageSize - 1, #matches)
        -- The scrollbar covers the current page; Prev and Next reach other pages.
        scroll.setRange(last - first + 1, visibleRows, keepScroll)
        renderRows()
        if quiet then return end
        local source = (names.source or "Client catalog") .. ": " .. names.count .. ". "
        if filtering then
            local action = acceptsLoc and "Checking Locs for models" or "Applying filters"
            setStatus(source .. action .. ": " .. #matches .. " found so far.")
        elseif #matches == 0 then
            local hint = includeName and "Check the filters or change the search."
                or "Try an exact ID or part of a name."
            setStatus(source .. "No " .. kind .. " matches. " .. hint)
        else
            setStatus(source .. kind .. " results " .. first .. "-" .. last .. " of " .. #matches
                .. ". Scroll or use Prev / Next.")
        end
    end

    local function runSearch(autoSelect, quiet)
        if filtering then panel:Unsubscribe(ui.Hook.ONTIMER) end
        filtering = false
        local candidates = search.find(names, input.content)
        matches = candidates
        if acceptsLoc or includeName then
            local nameFilter = includeName
            local batchSize = acceptsLoc and locBatchSize or catalogBatchSize
            matches = {}
            local function appendMatches(firstIndex, lastIndex)
                for index = firstIndex, lastIndex do
                    local assetId = candidates[index]
                    if (not acceptsLoc or acceptsLoc(assetId)) and (not nameFilter or nameFilter(names[assetId])) then
                        matches[#matches + 1] = assetId
                    end
                end
            end
            if #candidates > batchSize then
                -- Keep large catalog scans within the client's Lua time limit.
                filtering = true
                local nextIndex = 1
                panel:Subscribe(ui.Hook.ONTIMER, function()
                    local lastIndex = math.min(nextIndex + batchSize - 1, #candidates)
                    appendMatches(nextIndex, lastIndex)
                    nextIndex = lastIndex + 1
                    if nextIndex > #candidates then
                        filtering = false
                        panel:Unsubscribe(ui.Hook.ONTIMER)
                    end
                    showPage(true, quiet)
                    if autoSelect and not filtering and #matches == 1 and panel.visibleGlobal then
                        selected(matches[1])
                        renderRows()
                    end
                end)
            else
                appendMatches(1, #candidates)
            end
        end
        page = 1
        showPage(false, quiet)
        if autoSelect and not filtering and #matches == 1 then
            selected(matches[1])
            renderRows()
        end
    end

    button(parent, "Search", width - 66, y + 29, 66, function() runSearch(true) end)
    button(parent, "Prev", prevX, y, 50, function()
        if page > 1 then page = page - 1; showPage() end
    end, 24)
    button(parent, "Next", width - 50, y, 50, function()
        if page * pageSize < #matches then page = page + 1; showPage() end
    end, 24)
    if groups then
        local filterMenu = ui.Layer.new(parent)
        local checkHeight = 24
        filterMenu:SetPos(0, 32)
        filterMenu:SetSize(218, (#groups + 1) * checkHeight + 12)
        filterMenu.clickthrough = false
        filterMenu.hidden = true
        local frame = ui.Rectangle.new(filterMenu)
        frame:SetSize(0, 0, 1, 1)
        frame.fill = true
        frame.rgba = 0x665B4DFF
        frame.clickthrough = true
        local fill = ui.Rectangle.new(filterMenu)
        fill:SetPos(1, 1)
        fill:SetSize(-2, -2, 1, 1)
        fill.fill = true
        fill.rgba = 0x1B1917FF
        fill.clickthrough = true

        local filterButton = button(parent, "Filters", 0, 0, 128, function()
            filterMenu.hidden = not filterMenu.hidden
            if not filterMenu.hidden then filterMenu:MoveToFront() end
        end, 28)

        local checks = {}
        for index = 1, #groups + 1 do
            local group = groups[index]
            local check = ui.Check.new(filterMenu)
            check:SetPos(8, 6 + (index - 1) * checkHeight)
            check:SetSize(202, checkHeight)
            check.stylesheetID = id.StyleSheet.CHECKBOX_DEFAULT
            check.label = group and group.label or "Other"
            check.buttonSize = 18
            check.value = true
            checks[index] = check
        end

        local function applyFilters()
            local hiddenGroups, checkedGroups = {}, {}
            for index, group in ipairs(groups) do
                local target = checks[index].value and checkedGroups or hiddenGroups
                target[#target + 1] = group
            end
            local showOther = checks[#checks].value
            includeName = modelCatalog.catalogFilter(hiddenGroups, not showOther and checkedGroups or nil)
            local unchecked = #hiddenGroups + (showOther and 0 or 1)
            filterButton.label = unchecked == 0 and "Filters" or ("Filters (" .. unchecked .. " off)")
            runSearch()
        end
        for _, check in ipairs(checks) do check:Subscribe(ui.Hook.ONBUTTONPRESSED, applyFilters) end
    end
    resizeRows()
    panel:Subscribe(ui.Hook.ONRESIZE, resizeRows)
    runSearch(true)
    local function setCatalog(catalog)
        names = catalog
        displayNames = {}
        runSearch(false, true)
    end
    return renderRows, setCatalog
end

return modelSearch
