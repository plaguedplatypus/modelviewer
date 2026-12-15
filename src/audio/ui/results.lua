-- Shows one searchable catalog using a pooled page of rows inside a native viewport.
local catalog = require("src/audio/catalog")
local uiParts = require("src/ui/components/controls")
local windows = require("src/ui/windows/toolWindow")

local results = {}
local rowHeight = 24
local listTop = 86
local pageSize = 50
local scrollStep = rowHeight * 3

function results.new(parent, options)
    local tab, width, settings = options.tab, options.width, options.settings
    local view = {}
    local rows, matches, buffer = {}, {}, {}
    local previousTerm
    local entries, selected
    local page, pages = 1, 1
    local initialized = false
    local jumpLabelWidth, jumpFieldWidth, jumpTotalWidth = 100, 54, 54
    local jumpWidth = jumpLabelWidth + 4 + jumpFieldWidth + 6 + jumpTotalWidth
    local previousEnd, nextStart = 122, width - 102
    -- Give the page jump its own row when it would overlap either button group.
    local jumpBelow = nextStart - previousEnd < jumpWidth + 12
    local jumpOffsetY = jumpBelow and 30 or 0
    local visibleRows = math.max(1, (parent.height - listTop - 34 - jumpOffsetY) // rowHeight)
    local listHeight = visibleRows * rowHeight
    local pagerY = listTop + listHeight + 4
    local resultText = uiParts.label(parent, "", 0, 34, width - 126)
    local autoPlay, setAutoPlay = uiParts.toggle(parent, "Auto-play", width - 114, 32, 114,
        settings.autoPlay, function(active)
            settings.autoPlay = active
        end)
    options.tip:bind(autoPlay, "Start a preview when you select a row.")

    uiParts.fill(parent, 0x2B261EFF, 0, 62, width, 24)
    uiParts.label(parent, "Name", 8, 62, width - 210, uiParts.gold)
    local header = uiParts.label(parent, "Resource ID", width - 102, 62, 94, uiParts.gold)
    header.alignHorizontal = ui.AlignMode.BOTTOMRIGHT

    uiParts.fill(parent, 0x1B1917FF, 0, listTop, width, listHeight)
    local list = windows.addScrollView(options.window, parent, {
        y = listTop, width = width, height = listHeight, scrollStep = scrollStep,
        immediateWheel = true, fullTrackPage = true,
    })
    function view.setVisible(visible)
        if not options.window.isAttached() then return end
        parent.hidden = not visible
        list:updateInput()
    end

    local jumpX = (width - jumpWidth) // 2
    if not jumpBelow then jumpX = math.max(previousEnd + 6, math.min(jumpX, nextStart - jumpWidth - 6)) end
    local jumpY = pagerY + jumpOffsetY
    local jumpFieldX = jumpX + jumpLabelWidth + 4
    uiParts.label(parent, "Go to page", jumpX, jumpY + 3, jumpLabelWidth)
    local pageTotal = uiParts.label(parent, "", jumpFieldX + jumpFieldWidth + 6, jumpY + 3, jumpTotalWidth)
    local pageField
    local first, previous, nextPage, last
    local playingEntry, playingStatus

    local function drawRow(row)
        local entry = row.entry
        if not entry then return end
        row.bg.rgba = entry == selected and 0x66502DFF
            or (row.root.isMouseOver and 0x494039FF or row.base)
        row.name.rgba = entry == selected and uiParts.gold or uiParts.textColour
        local isPreview = entry == playingEntry
        row.activity.content = isPreview and playingStatus or ""
        if row.speaker then row.speaker.hidden = not isPreview end
    end

    local function redrawEntry(entry)
        local index = catalog.indexOf(matches, entry)
        if not index then return end
        local row = rows[index - (page - 1) * pageSize]
        if row and row.entry == entry then drawRow(row) end
    end

    local function makeRow(index)
        local root = ui.Layer.new(list.content)
        root:SetPos(0, (index - 1) * rowHeight)
        root:SetSize(0, rowHeight, 1)
        root.clickthrough = false
        local base = index % 2 == 0 and 0x24211EFF or 0x1B1917FF
        local row = { root = root, base = base }
        row.bg = uiParts.fill(root, base, 0, 0, width, rowHeight)
        row.bg:SetSize(0, rowHeight, 1)
        row.name = uiParts.label(root, "", 8, 1, width - 224)
        local speakerId = id.Sprite.RS3_AUDIO_OPTION_ICONS_9
        if speakerId then
            row.speaker = ui.Sprite.new(root)
            row.speaker:SetPos(-204, 5, 1)
            row.speaker:SetSize(14, 14)
            row.speaker.spriteID = speakerId
            row.speaker.clickthrough = true
        end
        row.activity = uiParts.label(root, "", 0, 1, 82, uiParts.gold)
        row.activity:SetPos(-185, 1, 1)
        row.id = uiParts.label(root, "", 0, 1, 94)
        row.id:SetPos(-102, 1, 1)
        row.id.alignHorizontal = ui.AlignMode.BOTTOMRIGHT
        root:Subscribe(ui.Hook.ONCLICK, function()
            if row.entry then
                local entry = row.entry
                local changed = entry ~= selected
                view.select(entry)
                options.onClick(entry, changed)
            end
            return false
        end)
        root:Subscribe(ui.Hook.ONMOUSEOVER, function() drawRow(row) end)
        root:Subscribe(ui.Hook.ONMOUSELEAVE, function() drawRow(row) end)
        list:BindWheel(root)
        return row
    end

    local function showPage(number, scrollY)
        page = math.max(1, math.min(number, pages))
        local startIndex = (page - 1) * pageSize
        local count = math.min(pageSize, #matches - startIndex)
        list:cancelDrag()
        list:SetContentHeight(count * rowHeight)
        list:SetScrollPosition(scrollY or 0)
        header:SetPos(list.contentWidth - 102, 62)
        -- Allocate at most one page of rows and reuse them on later pages.
        for index = #rows + 1, count do rows[index] = makeRow(index) end
        for index, row in ipairs(rows) do
            local entry = index <= count and matches[startIndex + index] or nil
            row.entry = entry
            row.root.hidden = entry == nil
            if entry then
                row.name:SetSize(list.contentWidth - 224, 22)
                row.name.content = entry.label
                row.id.content = tostring(entry.resourceId)
                drawRow(row)
            end
        end
        local hasResults = #matches > 0
        pageField.content = hasResults and tostring(page) or ""
        pageField.enabled = pages >= 2
        pageTotal.content = hasResults and ("of " .. pages) or ""
        first.enabled, previous.enabled = page > 1, page > 1
        nextPage.enabled, last.enabled = page < pages, page < pages
        options.onChange()
    end

    pageField = uiParts.input(parent, {
        x = jumpFieldX, y = jumpY, width = jumpFieldWidth, height = 28,
        filterMode = ui.InputFieldFilterMode.NUMBERS_AS_TEXT, maxLength = 10,
        onSubmit = function(value)
            local target = math.tointeger(value)
            if not target or target < 1 then
                pageField.content = tostring(page)
                return
            end
            showPage(target)
        end,
    })
    options.tip:bind(pageField, "Enter a page number and press Enter.")
    first = uiParts.positionedButton(parent, "First", 0, pagerY, 46, function() showPage(1) end, 28)
    previous = uiParts.positionedButton(parent, "Previous", 50, pagerY, 72, function() showPage(page - 1) end, 28)
    nextPage = uiParts.positionedButton(parent, "Next", nextStart, pagerY, 52, function() showPage(page + 1) end, 28)
    last = uiParts.positionedButton(parent, "Last", width - 46, pagerY, 46, function() showPage(pages) end, 28)

    local function filter(query, pageNumber, scrollY, revealSelection)
        settings.query[tab] = query
        matches, previousTerm = catalog.find(entries or {}, query, buffer, previousTerm)
        pages = math.max(1, math.ceil(#matches / pageSize))
        if not entries then
            resultText.content = "Client catalog unavailable"
        elseif #entries == 0 and tab == "Favorites" then
            resultText.content = "No favorites yet"
        elseif #matches == 0 then
            resultText.content = "No matches"
        else
            resultText.content = string.format("%d %s", #matches, #matches == 1 and "result" or "results")
        end
        local selectedIndex = revealSelection and catalog.indexOf(matches, selected)
        if selectedIndex then
            showPage(math.ceil(selectedIndex / pageSize), ((selectedIndex - 1) % pageSize) * rowHeight)
        else
            showPage(pageNumber, scrollY)
        end
    end

    local field = uiParts.input(parent, {
        x = 0, y = 0, width = width - 70, maxLength = 200,
        placeholder = "Search by name or ID",
        text = settings.query[tab] or "",
        onChange = function(text)
            if settings.query[tab] ~= text then filter(text, 1) end
        end,
    })
    uiParts.positionedButton(parent, "Clear", width - 64, 1, 64, function()
        if field.content == "" then return showPage(1) end
        field.content = ""
        if settings.query[tab] ~= "" then filter("", 1) end
    end, 28)

    function view.load()
        setAutoPlay(settings.autoPlay)
        if entries then
            options.onChange()
            return
        end
        entries = options.getEntries(tab)
        previousTerm = nil
        selected = nil
        local lastName = settings.selection[tab]
        if entries and lastName then
            for _, entry in ipairs(entries) do
                if entry.fullName == lastName then
                    selected = entry
                    break
                end
            end
        end
        filter(field.content, page, list.scrollY, not initialized)
        initialized = entries ~= nil
    end

    function view.invalidate()
        entries = nil
    end

    function view.selection()
        return selected
    end

    function view.select(entry)
        local oldSelection = selected
        selected = entry
        settings.selection[tab] = entry.fullName
        local index = catalog.indexOf(matches, entry)
        local targetPage = math.ceil(index / pageSize)
        local y = ((index - 1) % pageSize) * rowHeight
        if targetPage ~= page or y < list.scrollY or y + rowHeight > list.scrollY + listHeight then
            showPage(targetPage, y)
        elseif oldSelection ~= selected then
            redrawEntry(oldSelection)
            redrawEntry(selected)
        end
    end

    -- Advance within the filtered results, across page boundaries.
    function view.adjacent(delta, preview)
        local index = catalog.indexOf(matches, preview) or catalog.indexOf(matches, selected)
        if index then return matches[index + delta] end
        if delta > 0 then return matches[(page - 1) * pageSize + list.scrollY // rowHeight + 1] end
    end

    function view.refresh(preview)
        local entry = preview and preview.entry
        local status = preview and preview.status
        if entry == playingEntry and status == playingStatus then return end
        local previousEntry = playingEntry
        playingEntry, playingStatus = entry, status
        if previousEntry ~= entry then redrawEntry(previousEntry) end
        redrawEntry(entry)
    end

    return view
end

return results
