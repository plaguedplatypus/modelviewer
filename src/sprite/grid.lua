-- Owns the fixed 10-by-5 inventory grid and reuses its tiles on each page.
local controls = require("src/ui/components/controls")
local grid = {}

local pitch, tile = 64, 60
local iconSpace = 38
local columns, rows = 10, 5
grid.pageSize = columns * rows
grid.width = (columns - 1) * pitch + tile
grid.height = (rows - 1) * pitch + tile

function grid.create(parent, tip, onSelect)
    local entries, cells = {}, {}
    local selected
    local render
    local slotId = id.Sprite.RS3_INV_ICON_SLOT_LARGE

    local function style(cell, hovered)
        local isSelected = cell.entry ~= nil and cell.entry == selected
        cell.outline.hidden = not (isSelected or hovered)
        if isSelected then
            cell.outline.rgba = controls.gold
        elseif hovered then
            cell.outline.rgba = 0x9D8051FF
        end
    end

    local function makeCell(index)
        local root = ui.Layer.new(parent)
        root:SetPos(((index - 1) % columns) * pitch, ((index - 1) // columns) * pitch)
        root:SetSize(tile, tile)
        root.clickthrough = false
        if slotId then
            local slot = ui.Sprite.new(root)
            slot:SetSize(tile, tile)
            slot.spriteID = slotId
            slot.clickthrough = true
        else
            controls.fill(root, 0x282521FF, 0, 0, tile, tile)
        end
        local outline = ui.Rectangle.new(root)
        outline:SetSize(tile, tile)
        outline.fill, outline.clickthrough, outline.hidden = false, true, true
        outline.outlineThickness = 1
        local sprite = ui.Sprite.new(root)
        sprite.clickthrough = true
        local label = controls.label(root, "", 0, 38, tile)
        label.alignHorizontal = ui.AlignMode.CENTRE
        local cell = { root = root, outline = outline, sprite = sprite, label = label }
        local function hover()
            if cell.entry then tip:show(root, cell.entry.name) end
        end
        root:Subscribe(ui.Hook.ONMOUSEOVER, function()
            style(cell, true)
            hover()
        end)
        root:Subscribe(ui.Hook.ONMOUSEREPEAT, hover)
        root:Subscribe(ui.Hook.ONMOUSELEAVE, function()
            style(cell, false)
            if tip.target == root then tip:hide() end
        end)
        root:Subscribe(ui.Hook.ONCLICK, function()
            if cell.entry and cell.entry ~= selected then
                selected = cell.entry
                onSelect(selected)
                render()
            end
            return false
        end)
        return cell
    end

    render = function()
        tip:hide()
        for index, cell in ipairs(cells) do
            local entry = entries[index]
            cell.root.hidden = entry == nil
            if entry then
                if cell.entry ~= entry then
                    local width, height = iconSpace, iconSpace
                    if entry.size then
                        local scale = math.min(1, iconSpace / entry.size[1], iconSpace / entry.size[2])
                        width = math.max(1, math.floor(entry.size[1] * scale + 0.5))
                        height = math.max(1, math.floor(entry.size[2] * scale + 0.5))
                    end
                    cell.sprite:SetPos((tile - width) // 2, (40 - height) // 2)
                    cell.sprite:SetSize(width, height)
                    cell.sprite.spriteID = entry.id
                    cell.label.content = tostring(entry.id)
                end
                cell.entry = entry
                style(cell, cell.root.isMouseOver)
            else
                cell.entry = nil
            end
        end
    end

    for index = 1, grid.pageSize do cells[index] = makeCell(index) end

    return function(matches, autoSelect)
        entries = matches
        if autoSelect and #matches == 1 then
            selected = matches[1]
            onSelect(selected)
        end
        render()
    end
end

return grid
