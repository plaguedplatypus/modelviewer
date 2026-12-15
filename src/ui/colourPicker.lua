-- Owns the native RGB editor for each preview window's colour swatches.
local controls = require("src/ui/components/controls")
local button, fill = controls.positionedButton, controls.fill
local windows = require("src/ui/windows/toolWindow")

local picker = { defaultPreviewBackground = 0x12110F }
local editors = {}

-- Closing one tool only releases its own editor.
function picker.close(owner)
    local editor = editors[owner]
    if not editor then return end
    editors[owner] = nil
    windows.destroy(editor.window)
end

function picker.update()
    for owner, editor in pairs(editors) do
        if not windows.isVisible(owner) or not windows.isAttached(editor.window) then picker.close(owner) end
    end
end

function picker.closeAll()
    for owner in pairs(editors) do picker.close(owner) end
end

local function label(parent, caption, x, y, width)
    return controls.text(parent, caption, x, y, width, nil, 24)
end

local function parseHex(content)
    local digits = content:match("^%s*#?(%x%x%x%x%x%x)%s*$")
    return digits and tonumber(digits, 16)
end

local function open(owner, title, rgb, setColour)
    if not windows.isVisible(owner) then return end
    local previous = editors[owner]
    if previous and windows.isAttached(previous.window) then
        windows.show(owner)
        return
    end
    local window = windows.create({ title = title, width = 340, height = 278, owner = owner }, function()
        editors[owner] = nil
    end)
    if not window then return end
    local editor = { window = window, setColour = setColour }
    editors[owner] = editor
    local content = window.content
    local function isOpen()
        return editors[owner] == editor and windows.isVisible(window)
    end

    local preview = fill(content, rgb * 256 + 255, 12, 12, 310, 28)
    label(content, "Hex", 12, 49, 48)
    local hex = ui.InputField.new(content)
    hex:SetPos(60, 45)
    hex:SetSize(124, 30)
    hex.stylesheetID = id.StyleSheet.INPUT_DEFAULT
    hex:Setup(ui.TextContentVisibilityMode.VISIBLE, ui.InputFieldFilterMode.NONE, 16)
    hex.content = string.format("#%06X", rgb)
    local status = label(content, "", 12, 186, 310)
    status.rgba = 0xF3C971FF

    local channels = {}
    local function showColour(value)
        preview.rgba = value * 256 + 255
        status.content = ""
    end
    local function updateFromChannels()
        local value = (channels[1].value * 256 + channels[2].value) * 256 + channels[3].value
        hex.content = string.format("#%06X", value)
        showColour(value)
    end

    for index, name in ipairs({ "Red", "Green", "Blue" }) do
        local y = 80 + (index - 1) * 34
        label(content, name, 12, y + 6, 48)
        local slider = ui.Slider.new(content)
        slider:SetPos(60, y)
        slider:SetSize(262, 32)
        slider.stylesheetID = id.StyleSheet.SLIDER_DEFAULT
        slider:Setup(0, 255, (rgb >> ((3 - index) * 8)) & 0xFF, 1, 1)
        channels[index] = slider
        slider:Subscribe(ui.Hook.ONSELECTIONCHANGED, function(_, _, selected)
            if selected == 1 and isOpen() then updateFromChannels() end
        end)
    end

    hex:Subscribe(ui.Hook.ONCONTENTCHANGED, function(_, _, newContents)
        if not isOpen() then return end
        local value = parseHex(newContents)
        if not value then return end
        for index, slider in ipairs(channels) do
            slider:SetValue((value >> ((3 - index) * 8)) & 0xFF, false)
        end
        showColour(value)
    end)
    button(content, "Apply", 146, 212, 84, function()
        if not isOpen() then return end
        -- Validate the field again in case the user just pasted or cleared it.
        local value = parseHex(hex.content)
        if not value then
            status.content = "Enter six hex digits, such as #1B1917."
            return
        end
        setColour(value)
    end)
    button(content, "Cancel", 238, 212, 84, function()
        if isOpen() then picker.close(owner) end
    end)
end

-- The input and callback use 0xRRGGBB. The returned setter also updates the
-- swatch and discards a draft for that swatch when the viewer resets its colour.
function picker.swatch(owner, parent, x, y, size, title, initialRgb, onChange)
    local rgb = initialRgb
    local chip
    local function setColour(value)
        local editor = editors[owner]
        if editor and editor.setColour == setColour then picker.close(owner) end
        rgb = value
        chip.rgba = rgb * 256 + 255
        onChange(rgb)
    end
    button(parent, "", x, y, size, function()
        open(owner, title, rgb, setColour)
    end, size)
    chip = fill(parent, rgb * 256 + 255, x + 4, y + 4, size - 8, size - 8)
    return setColour
end

return picker
