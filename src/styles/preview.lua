-- Builds native sample components and owns their local preview controls.
local controls = require("src/ui/components/controls")
local colourPicker = require("src/ui/colourPicker")
local preview = {}
local defaultBackground = 0x141311
local samples = {
    Button = { 168, 24, "Sample Button", true }, Check = { 164, 32, "Sample option", true },
    InputField = { 168, 24, "Sample text", true }, RadioGroup = { 260, 88 },
    List = { 220, 32 }, ComboField = { 220, 32 }, Slider = { 240, 35 },
    GroupBox = { 230, 104, "Sample group" }, Carousel = { 240, 32 },
    PagedCarousel = { 280, 32 }, PagedLayer = { 320, 84 },
    RadialProgressOverlay = { 94, 94 },
}
local options = { "First option", "Second option", "Third option", "Fourth option", "Fifth option", "Sixth option" }
local sampleColors = { 0x697389FF, 0x658B71FF, 0x855B56FF }
local radioButton = { 24, 24, nil, true }
local stepButton = { 23, 23, nil, true }
local progressBarPrefix = "GROUPBOX_PROGRESS_BAR"

local function sampleFor(entry)
    if entry.component.key == "Button" then
        if entry.name:match("^BUTTON_RADIO_") then return radioButton end
        if entry.name:match("^BUTTON_INCREASE_23PX") or entry.name:match("^BUTTON_DECREASE_23PX") then
            return stepButton
        end
    elseif entry.component.key == "GroupBox"
        and (entry.name == progressBarPrefix or entry.name:find(progressBarPrefix .. "_", 1, true) == 1) then
        local height = tonumber(entry.name:match("_(%d+)PX")) or 22
        local isFill = entry.name:find("_FILL_", 1, true) ~= nil or entry.name:sub(-5) == "_FILL"
        return { 230, height }, isFill
    end
    return samples[entry.component.key]
end

local function addPages(component)
    component.numPages = #sampleColors
    for index, colour in ipairs(sampleColors) do
        -- Newly created children belong to the currently active native page.
        component.activePage = index - 1
        component:SetPageLabel(index - 1, "Page " .. index)
        local label = controls.label(component, "Page " .. index, 0, 0, 1, colour)
        label:SetSize(0, 0, 1, 1)
        label:AlignTo(ui.AlignMode.CENTRE)
    end
    component.activePage = 0
end

local builders = {
    Button = function(sample, text)
        sample.label = text or ""
    end,
    Check = function(sample, text)
        sample.label = text
    end,
    InputField = function(sample, text)
        sample:Setup(ui.TextContentVisibilityMode.VISIBLE, ui.InputFieldFilterMode.NONE, 160)
        sample.emptyText = "Type here"
        sample.content = text
    end,
    RadioGroup = function(sample)
        sample:SetVisualParams(1, 4, 16, 6)
        sample:SetSelectionLimits(1, 1)
        for index = 1, 3 do sample:Add(index, options[index]) end
        sample:SetOptionSelected(1, true, false)
    end,
    List = function(sample)
        sample.dropdownMaxVisibleEntries = 4
        sample.maxSelected = 1
        sample:SetEntries(options)
    end,
    ComboField = function(sample)
        sample.dropdownMaxVisibleEntries = 4
        sample:SetEntries(options)
    end,
    Slider = function(sample)
        assert(sample:Setup(0, 100, 50, 1, 1), "Slider range unavailable")
    end,
    GroupBox = function(sample, text)
        if not text then return end
        sample:SetHeaderLayout(150, 24, 0, 0, ui.GroupBoxHeaderAlignMode.CENTRE)
        sample.headerText.content = text
        controls.label(sample, "Sample content", 12, 32, 160)
    end,
    Carousel = function(sample)
        for index = 1, 3 do sample:Add(index, options[index]) end
    end,
    PagedCarousel = addPages,
    PagedLayer = addPages,
    RadialProgressOverlay = function(sample)
        sample:Start(0, 100, 0)
        sample.curValue = 50
    end,
}

function preview.mount(parent, window)
    local stage = ui.Layer.new(parent)
    stage:SetPos(0, 0)
    stage:SetSize(0, -68, 1, 1)
    local background = controls.fill(stage, defaultBackground * 256 + 255, 0, 0, 0, 0)
    background:SetSize(0, 0, 1, 1)
    local status = controls.label(stage, "", 10, 9, 1)
    status:SetWidth(-20, 1)
    local toolbar = ui.Layer.new(parent)
    toolbar:SetPos(0, -63, 0, 1)
    toolbar:SetSize(0, 61, 1, 0)
    local settings
    local setBackground = colourPicker.swatch(window, toolbar, 90, 33, 24, "StyleSheet preview background",
        defaultBackground, function(rgb) background.rgba = rgb * 256 + 255 end)
    controls.label(toolbar, "Background", 0, 34, 88)

    local root, header, primary, layout, selectedEntry
    local draw
    local reset = controls.positionedButton(toolbar, "Reset preview", 0, 33, 111, function()
        setBackground(defaultBackground)
        draw(selectedEntry)
    end, 24)
    reset:SetPos(-111, 33, 1, 0)

    local function clear()
        if root then root:Destroy() end
        root, header, primary, layout = nil, nil, nil, nil
    end
    stage:Subscribe(ui.Hook.ONRESIZE, function() if layout then layout() end end)

    draw = function(entry)
        if settings then settings:Destroy() end
        settings = ui.Layer.new(toolbar)
        settings:SetSize(0, 61, 1, 0)
        clear()
        selectedEntry = entry
        reset.enabled = entry ~= nil
        status.content = "Select a stylesheet."
        if not entry then return end

        local kind = entry.component.key
        local data, isProgressFill = sampleFor(entry)
        local width, height = data[1], data[2]
        local fillPercent = 50
        local headerHeight = kind == "PagedLayer" and 36 or 0
        local headerSpacing = kind == "PagedLayer" and 2 or 0
        local pageOffset = headerHeight + headerSpacing
        local dropdown = kind == "List" or kind == "ComboField"
        local ok, reason = pcall(function()
            root = ui.Layer.new(stage)
            root:SetSize(0, 0, 1, 1)
            -- A neutral track shows the full width while the styled fill changes size.
            local progressTrack = isProgressFill and controls.fill(root, 0x302B24FF, 0, 0, width, height)
            primary = assert(ui[kind].new(root), "Client could not create the sample")
            primary:SetSize(width, height)
            primary.stylesheetID = entry.id
            primary.clickthrough = false
            builders[kind](primary, data[3])
            if data[4] then primary.enabled = true end
            if kind == "PagedLayer" then
                header = assert(primary:AddHeader(root), "Client could not create the page header")
                -- The client draws the tabs in a row even when isHorizontal reads false.
                header.clickthrough = false
            end

            layout = function()
                local w = math.max(1, math.min(width, stage.width - 20))
                local h = math.max(1, math.min(height, stage.height - pageOffset - 20))
                -- Use pixel offsets because the client can offset self-relative anchors in the wrong direction.
                local x = (stage.width - w) // 2
                local y = (stage.height - h - pageOffset) // 2
                if dropdown and primary.dropdownMaxVisibleEntries > 0 then
                    local menuHeight = primary.dropdownMaxVisibleEntries * math.max(primary.entryHeight, 24)
                    y = math.min(y, math.max(10, stage.height - h - menuHeight - 10))
                end
                if progressTrack then
                    progressTrack:SetSize(w, h)
                    progressTrack:SetPos(x, y)
                    local filledWidth = w * fillPercent // 100
                    primary.hidden = filledWidth == 0
                    primary:SetSize(math.max(1, filledWidth), h)
                else
                    primary:SetSize(w, h)
                end
                primary:SetPos(x, y + pageOffset)
                if header then
                    header:SetSize(w, headerHeight)
                    header:SetPos(x, y)
                end
            end
            layout()

            local function number(caption, x, initial, onApply)
                controls.label(settings, caption, x, 4, 48)
                local field
                field = controls.input(settings, {
                    x = x + 48, y = 2, width = 48, height = 26, text = tostring(initial()),
                    maxLength = 5, filterMode = ui.InputFieldFilterMode.NUMBERS_AS_TEXT,
                    onSubmit = function(text)
                        local number = math.tointeger(text)
                        if number then onApply(number) end
                        field.content = tostring(initial())
                    end,
                })
                return field
            end
            number("Width", 0, function() return width end, function(value)
                width = math.max(16, math.min(value, stage.width - 20))
                layout()
            end)
            local heightField = number("Height", 102, function() return height end, function(value)
                height = math.max(math.min(16, data[2]), math.min(value, stage.height - pageOffset - 20))
                layout()
            end)
            if isProgressFill then
                number("Fill %", 204, function() return fillPercent end, function(value)
                    fillPercent = math.max(0, math.min(value, 100))
                    layout()
                end)
            elseif kind == "RadialProgressOverlay" then
                number("Value", 204, function() return math.floor(primary.curValue) end, function(value)
                    primary.curValue = math.max(0, math.min(value, 100))
                end)
            elseif kind == "Slider" then
                local function range(minimum, maximum)
                    if minimum < maximum then
                        primary:Setup(minimum, maximum, math.max(minimum, math.min(primary.value, maximum)), 1, 1)
                    end
                end
                number("Min", 204, function() return primary.minValue end, function(value)
                    range(value, primary.maxValue)
                end)
                number("Max", 306, function() return primary.maxValue end, function(value)
                    range(primary.minValue, value)
                end)
            elseif kind == "RadioGroup" then
                controls.toggle(settings, "Horizontal", 204, 1, 112, false, function(active)
                    primary:SetVisualParams(active and 3 or 1, 4, 16, 6)
                end)
            elseif kind == "List" then
                controls.toggle(settings, "Regular list", 204, 1, 123, false, function(active)
                    primary.dropdownMaxVisibleEntries = active and 0 or 4
                    height = active and 106 or data[2]
                    heightField.content = tostring(height)
                    layout()
                end)
            elseif data[3] then
                local field = controls.input(settings, {
                    x = 204, y = 2, width = 1, height = 26, text = data[3],
                    placeholder = "Sample text", maxLength = 160,
                    onSubmit = function(text)
                        if kind == "InputField" then
                            primary.content = text
                        elseif kind == "GroupBox" then
                            primary.headerText.content = text
                        else
                            primary.label = text
                        end
                    end,
                })
                field:SetWidth(kind == "Check" and -320 or -204, 1)
                if kind == "Check" then
                    local align = controls.toggle(settings, "Right align", 0, 1, 110, false, function(active)
                        local alignment = active and ui.CheckAlignMode.RIGHT or ui.CheckAlignMode.LEFT
                        primary.alignment = alignment
                    end)
                    align:SetPos(-110, 1, 1, 0)
                end
            end
            if data[4] then
                controls.toggle(settings, "Enabled", 124, 32, 103, true, function(active)
                    primary.enabled = active
                end)
            end
        end)
        if ok then
            status.content = ""
        else
            clear()
            settings:Destroy()
            settings = nil
            status.content = "The client could not render this preview."
            print("RS Library StyleSheet Viewer could not preview " .. entry.name .. ": " .. tostring(reason))
        end
    end

    return draw
end

return preview
