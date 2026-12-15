-- Mounts tool windows and owns their scroll input and child dialog lifetimes.
local modal = require("src/ui/components/modal")
local dragCapture = require("src/ui/components/dragCapture")
local scrollView = require("src/ui/components/scrollView")

local windows = {}

function windows.getHost()
    return ui.Interfaces:GetComponent(id.Component.TOPLEVEL_V2__PLUGIN_BUILD_LAYER_TOP)
end

function windows.isAttached(window)
    return window and window.isAttached()
end

function windows.isVisible(window)
    return windows.isAttached(window) and window.surface.visibleGlobal
end

function windows.show(window)
    if not windows.isAttached(window) then return false end
    window:show()
    return true
end

-- A view shares its owner's screen layer for thumb capture and stops scrolling
-- while a child dialog owns the frame's input.
function windows.addScrollView(window, parent, options)
    options.isBlocked = function()
        return windows.isAttached(window.dialog) and window.dialog.isOpen
    end
    options.interceptInput = true
    options.raiseCaptureOnDrag = true
    local view = scrollView.new(parent, options, window.surface, window.isAttached)
    table.insert(window.scrollViews, view)
    return view
end

local function updateScrollViews(window)
    for index = #window.scrollViews, 1, -1 do
        local view = window.scrollViews[index]
        if view.isAttached() then
            view:updateInput()
        else
            view:destroy()
            table.remove(window.scrollViews, index)
        end
    end
end

function windows.update(window)
    if window.isOpen then window:update() end
    updateScrollViews(window)
    if window.dialog and window.dialog.isOpen and window.dialog.isAttached() then
        local dialog, frame = window.dialog, window.frame
        local blocker = dialog.underlay
        if blocker.x ~= frame.x or blocker.y ~= frame.y then blocker:SetPos(frame.x, frame.y) end
        if blocker.width ~= frame.width or blocker.height ~= frame.height then
            blocker:SetSize(frame.width, frame.height)
        end
        dialog:update()
    end
end

function windows.cancelDrag(window)
    if not window then return end
    dragCapture.cancel(window.moveGrip)
    dragCapture.cancel(window.resizeGrip)
    for _, view in ipairs(window.scrollViews) do dragCapture.cancel(view.grip) end
end

function windows.destroy(window)
    if not window then return end
    windows.destroy(window.dialog)
    if window.owner and window.owner.dialog == window then window.owner.dialog = nil end
    for _, view in ipairs(window.scrollViews) do view:destroy() end
    window:destroy()
end

-- A tool close hides its frame so it can retain its geometry and views.
-- A child dialog blocks only its owner's frame. Keep it mounted only when
-- the tool needs to restore its geometry the next time the dialog is opened.
function windows.create(options, onClose)
    local owner = options.owner
    local host = windows.getHost()
    if owner then
        if not windows.isVisible(owner) then return end
        if windows.show(owner.dialog) then return owner.dialog end
        windows.destroy(owner.dialog)
        windows.cancelDrag(owner)
        host = owner.surface
    end

    -- Preserve the original viewer content size under the wider stone frame.
    local previousEdge, previousHeader = 3, 26
    local extraWidth = 2 * (modal.borderWidth - previousEdge)
    local extraHeight = modal.headerHeight - previousHeader + modal.borderWidth - previousEdge
    local style = options.style or "stone"
    local window = modal.new(host, {
        title = options.title,
        style = style,
        backgroundSpriteId = style == "stone" and id.Sprite.RS3_CHILD_CONTENT_TILE or nil,
        width = options.width + extraWidth,
        height = options.height + extraHeight,
        minWidth = options.minWidth and options.minWidth + extraWidth,
        minHeight = options.minHeight and options.minHeight + extraHeight,
        resizable = options.minWidth ~= nil,
        raiseHost = owner and function() owner.surface:MoveToFront() end,
        mountUnderlay = owner and function(surface)
            local blocker = ui.Layer.new(surface)
            blocker.clickthrough = false
            -- Consume mouse input over the owner while leaving the other tools usable.
            blocker:Subscribe(ui.Hook.ONCLICK, function() return false end)
            blocker:Subscribe(ui.Hook.ONSCROLLWHEEL, function() return false end)
            return blocker
        end,
        onClose = function(closed)
            windows.cancelDrag(closed)
            if owner then
                if not closed.retainOnClose then windows.destroy(closed) end
            else
                local dialog = closed.dialog
                if dialog and dialog.retainOnClose then
                    dialog:hide()
                else
                    windows.destroy(dialog)
                end
                updateScrollViews(closed)
            end
            if onClose then onClose() end
        end,
    })
    if not window then return end

    local edge, header = modal.borderWidth, modal.headerHeight
    local content = ui.Layer.new(window.frame)
    content:SetPos(edge, header)
    content:SetSize(-2 * edge, -header - edge, 1, 1)
    window.content, window.scrollViews = content, {}
    if owner then
        owner.dialog, window.owner = window, owner
        window.retainOnClose = options.retainOnClose
        windows.show(owner)
    end
    window:show()
    if owner then windows.update(owner) end
    return window
end

return windows
