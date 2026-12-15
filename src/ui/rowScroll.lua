-- Adapts the shared pixel scroll view to the viewers' recycled, fixed-height rows.
local scrollView = require("src/ui/components/scrollView")
local windows = require("src/ui/windows/toolWindow")

local rowScroll = { barWidth = scrollView.barWidth, inset = 4 }

-- Mount rows inside the returned view's content. The window owns view cleanup.
function rowScroll.create(panel, window, rowHeight, renderRows)
    local inset = rowScroll.inset
    local offset = 0
    local view
    view = windows.addScrollView(window, panel, {
        x = inset,
        y = inset,
        width = math.max(1, panel.width - 2 * inset),
        height = math.max(1, panel.height - 2 * inset),
        scrollStep = rowHeight,
        virtual = true,
        onScroll = function()
            local nextOffset = math.floor(view.scrollY / rowHeight + 0.5)
            if offset == nextOffset then return end
            offset = nextOffset
            renderRows()
        end,
    })

    local list = { view = view }

    function list.getOffset()
        return offset
    end

    -- Keep the original panel inset and expose only rows that fit in full.
    function list.resize()
        local height = math.max(1, panel.height - 2 * inset)
        view.root:SetSize(math.max(1, panel.width - 2 * inset), height)
        return height // rowHeight
    end

    -- Virtual overflow represents only the rows outside the viewport. Reset
    -- pending wheel and thumb input when a search or page replaces the rows.
    function list.setRange(count, visibleRows, keepScroll)
        if not keepScroll then
            view:cancelDrag()
            view:SetScrollPosition(0)
        end
        local overflow = visibleRows > 0 and math.max(0, count - visibleRows) or 0
        view:SetContentHeight(view.root.height + overflow * rowHeight)
    end

    return list
end

return rowScroll
