-- Renders recycled stylesheet results using the shared scrollbar.
local controls = require("src/ui/components/controls")
local rowScroll = require("src/ui/components/rowScroll")
local listView = {}
local rowHeight = 24

function listView.new(panel, window, split, onSelect)
    local pool, items = {}, {}
    local selected, visible, render
    local backdrop = controls.fill(panel, 0x1B1917FF, 0, 0, 0, 0)
    backdrop:SetSize(0, 0, 1, 1)
    backdrop.clickthrough = false
    local scroll = rowScroll.create(panel, window, rowHeight, function() render() end)
    scroll.view:BindWheel(backdrop)

    local function paint(row)
        row.shade.rgba = row.item == selected and 0x66502DFF
            or (row.root.isMouseOver and 0x494039FF or row.normal)
    end

    local function addRow(index)
        local root = ui.Layer.new(scroll.view.content)
        root:SetPos(0, (index - 1) * rowHeight)
        root:SetSize(0, rowHeight, 1, 0)
        root.clickthrough = false
        local normal = index % 2 == 0 and 0x25221EFF or 0x1B1917FF
        local shade = controls.fill(root, normal, 0, 0, 0, rowHeight)
        shade:SetWidth(0, 1)
        local label = controls.label(root, "", 6, 1, 1)
        label:SetWidth(-10, split)
        local value = controls.label(root, "", 0, 1, 1)
        value:SetPos(6, 1, split, 0)
        value:SetWidth(-10, 1 - split)
        local row = { root = root, shade = shade, label = label, value = value, normal = normal }
        root:Subscribe(ui.Hook.ONMOUSEOVER, function() paint(row) end)
        root:Subscribe(ui.Hook.ONMOUSELEAVE, function() paint(row) end)
        root:Subscribe(ui.Hook.ONCLICK, function()
            if row.item then
                selected = row.item
                onSelect(row.item)
                render()
            end
            return false
        end)
        scroll.view:BindWheel(root)
        return row
    end

    render = function()
        local offset = scroll.getOffset()
        for index, row in ipairs(pool) do
            local item = index <= visible and items[index + offset] or nil
            row.item, row.root.hidden = item, item == nil
            if item then
                row.label.content, row.value.content = item.name, tostring(item.id)
                paint(row)
            end
        end
    end

    local function resize()
        visible = scroll.resize()
        for index = #pool + 1, visible do pool[index] = addRow(index) end
        scroll.setRange(#items, visible, true)
        render()
    end
    panel:Subscribe(ui.Hook.ONRESIZE, resize)
    resize()

    return function(nextItems, selection, keepScroll)
        items, selected = nextItems, selection
        scroll.setRange(#items, visible, keepScroll)
        render()
    end
end

return listView
