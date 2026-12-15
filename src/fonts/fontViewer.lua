-- Owns font search, sample text, and preview colours in the Font Viewer.
local search = require("src/search")
local controls = require("src/ui/components/controls")
local button = controls.positionedButton
local colourPicker = require("src/ui/colourPicker")
local rowScroll = require("src/ui/rowScroll")
local windows = require("src/ui/windows/toolWindow")

local viewer = {}
local window
local defaultBackground = colourPicker.defaultPreviewBackground
local backgroundColour = defaultBackground
local defaultFontColour = 0xE8DDC7
local fontColour = defaultFontColour

local function label(parent, content, x, y, width, colour)
    return controls.text(parent, content, x, y, width, colour, 24)
end

local function field(parent, content, x, y, width)
    local input = ui.InputField.new(parent)
    input:SetPos(x, y)
    input:SetSize(width, 30)
    input.stylesheetID = id.StyleSheet.INPUT_DEFAULT
    input:Setup(ui.TextContentVisibilityMode.VISIBLE, ui.InputFieldFilterMode.NONE, 160)
    input.content = content
    return input
end

-- The text component does not break a long unspaced word by itself. Use the
-- chosen font's widths so glyph samples stay inside the preview panel.
local function wrap(font, content, width)
    local lines = {}
    for _, line in ipairs(font:SplitString(content, width, true, false)) do
        if font:GetStringWidth(line, true) > width then
            for _, part in ipairs(font:SplitString(line, width, true, true)) do
                lines[#lines + 1] = part
            end
        else
            lines[#lines + 1] = line
        end
    end
    return table.concat(lines, "\n")
end

function viewer.shutdown()
    if window then colourPicker.close(window) end
    windows.destroy(window)
    window = nil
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
        title = "Font Viewer", 
        style = "stone",
        width = 760,
        height = 600,
    }, function()
        colourPicker.close(window)
    end)
    if not window then return end

    local owner = window
    local names = search.load("Font")
    local content = window.content
    local status = label(content, "", 12, 500, 724)
    status:SetPos(12, -34, 0, 1)
    status:SetSize(-18, 22, 1, 0)

    local count = label(content, "", 12, 10, 296, 0xF3C971FF)
    local query = field(content, "", 12, 39, 214)
    query.emptyText = "Font ID or name"

    label(content, "Preview text", 336, 10, 390, 0xF3C971FF)
    local sample = field(content, "The quick brown fox jumps over the lazy dog 0123456789", 336, 39, 390)
    label(content, "Font name", 336, 85, 78, 0xF3C971FF)
    local setFontName = controls.copyField(content, { x = 418, y = 80, width = 236 })
    local selectedIdLabel = label(content, "", 662, 85, 64)
    local panel = ui.Rectangle.new(content)
    panel:SetPos(336, 120)
    panel:SetSize(390, 320)
    panel.fill = true
    panel.rgba = backgroundColour * 256 + 255
    panel.clickthrough = true
    local preview = label(content, "", 344, 128, 374)
    preview:SetSize(374, 304)
    preview.maxLines = 0
    preview.rgba = fontColour * 256 + 255
    local selectedId

    local function updateSample()
        if not selectedId then return end
        local font = config.Font.FromID(selectedId)
        if not font then
            preview.content = ""
            status.content = "Font " .. selectedId .. " is unavailable in this cache."
            return
        end
        local contentText = wrap(font, sample.content, 366) .. "\n\n"
            .. wrap(font, "ABCDEFGHIJKLMNOPQRSTUVWXYZ", 366) .. "\n"
            .. wrap(font, "abcdefghijklmnopqrstuvwxyz", 366)
        preview.maxLines = math.min(255, math.max(1,
            math.floor((304 - font.maxAscent - font.maxDescent) / math.max(1, font.baseline))))
        preview.content = contentText
        local lineCount = select(2, contentText:gsub("\n", "")) + 1
        if lineCount > preview.maxLines then
            status.content = "Preview is clipped. Try a shorter sample or a smaller font."
        end
    end

    local function selectFont(fontId)
        selectedId = fontId
        setFontName(names[fontId])
        selectedIdLabel.content = "ID " .. fontId
        preview.font = fontId
        status.content = "Some fonts contain only icons or special glyphs."
        updateSample()
    end

    -- Reuse a fixed pool of visible rows. Selection stays tied to the font ID as rows scroll.
    local list = ui.Layer.new(content)
    local listWidth, listHeight, rowHeight = 296, 420, 24
    list:SetPos(12, 80)
    list:SetSize(listWidth, listHeight)
    list.clickthrough = false
    local background = ui.Rectangle.new(list)
    background:SetSize(0, 0, 1, 1)
    background.fill, background.rgba, background.clickthrough = true, 0x1B1917FF, false
    local rows, matches = {}, {}
    local rowWidth = listWidth - rowScroll.barWidth - 3 * rowScroll.inset
    local renderRows
    local scroll = rowScroll.create(list, owner, rowHeight, function() renderRows() end)
    local visibleRows = scroll.resize()
    scroll.view:BindWheel(background)

    local function styleRow(row, hovered)
        local selected = row.fontId == selectedId
        row.shade.rgba = selected and (hovered and 0x806538FF or 0x66502DFF)
            or (hovered and 0x494039FF or 0x282521FF)
        row.text.rgba = selected and 0xF3C971FF or 0xE8DDC7FF
    end

    for index = 1, visibleRows do
        local root = ui.Layer.new(scroll.view.content)
        root:SetPos(0, (index - 1) * rowHeight)
        root:SetSize(rowWidth, rowHeight)
        root.clickthrough = false
        local shade = ui.Rectangle.new(root)
        shade:SetSize(0, 0, 1, 1)
        shade.fill, shade.clickthrough = true, true
        local text = label(root, "", 5, 0, rowWidth - 10)
        text.maxLines = 1
        local row = { root = root, shade = shade, text = text }
        rows[index] = row
        scroll.view:BindWheel(root)
        root:Subscribe(ui.Hook.ONMOUSEOVER, function() styleRow(row, true) end)
        root:Subscribe(ui.Hook.ONMOUSELEAVE, function() styleRow(row, false) end)
        root:Subscribe(ui.Hook.ONCLICK, function()
            if row.fontId and row.fontId ~= selectedId then
                selectFont(row.fontId)
                renderRows()
            end
            return false
        end)
    end

    local border = ui.Rectangle.new(list)
    border:SetSize(0, 0, 1, 1)
    border.fill, border.rgba, border.clickthrough = false, 0x665B4DFF, true
    border.outlineThickness = 1

    renderRows = function()
        local offset = scroll.getOffset()
        for index, row in ipairs(rows) do
            local fontId = matches[offset + index]
            row.fontId = fontId
            row.root.hidden = fontId == nil
            if fontId then
                row.text.content = fontId .. "  " .. names[fontId]
                styleRow(row, row.root.isMouseOver)
            end
        end
    end

    local function runSearch()
        matches = search.find(names, query.content)
        count.content = "Fonts  " .. #matches .. " results"
        if #matches == 0 then
            status.content = "No fonts match that ID or name."
        elseif #matches == 1 then
            selectFont(matches[1])
        end
        scroll.setRange(#matches, visibleRows, false)
        renderRows()
    end

    button(content, "Search", 234, 39, 74, runSearch)
    label(content, "Background", 336, 453, 96)
    local setBackground = colourPicker.swatch(window, content, 432, 452, 26,
        "Font preview background", backgroundColour, function(rgb)
            backgroundColour = rgb
            panel.rgba = rgb * 256 + 255
        end)
    label(content, "Font colour", 490, 453, 96)
    local setFontColour = colourPicker.swatch(window, content, 576, 452, 26,
        "Font preview colour", fontColour, function(rgb)
            fontColour = rgb
            preview.rgba = rgb * 256 + 255
        end)
    button(content, "Reset colours", 616, 450, 110, function()
        setBackground(defaultBackground)
        setFontColour(defaultFontColour)
    end)
    button(content, "Update sample", 336, 485, 160, updateSample)
    runSearch()
    if names[id.Font.MUSEO_SANS_15PT_REGULAR] then
        selectFont(id.Font.MUSEO_SANS_15PT_REGULAR)
        renderRows()
    end
end

return viewer
