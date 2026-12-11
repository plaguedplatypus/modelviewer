-- Mounts the suite's tool launchers on the current Plugin Hub page.
local button = require("src/ui/components/controls").positionedButton
local ribbon = {}
local page

local function isAttached(current)
    return page == current and ui.Interfaces:GetInterface(current.interfaceId)
        and current.parent:GetChild(current.categoryId, current.dynamicId) == current.root
end

function ribbon.release()
    if page and isAttached(page) then page.root:Destroy() end
    page = nil
end

function ribbon.mount(parent, launchers)
    -- The client clears the Hub layer before ContentLayerReady, invalidating old controls.
    ribbon.release()
    local root = ui.Layer.new(parent, parent.categoryID < 0 and 0 or nil)
    if not root then return end
    root:SetSize(0, 0, 1, 1)
    root.clickthrough = true
    local current = {
        parent = parent, root = root, interfaceId = parent.interfaceID,
        categoryId = root.categoryID, dynamicId = root.dynamicID,
    }
    page = current
    for index, launcher in ipairs(launchers) do
        local control = button(root, launcher.label, 12, 12 + (index - 1) * 38, 0, function()
            if isAttached(current) and root.visibleGlobal then launcher.open() end
        end)
        control:SetWidth(-24, 1)
    end
end

return ribbon
