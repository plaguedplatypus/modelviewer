local modelViewer = require("src/model/modelViewer")
local fontViewer = require("src/fonts/fontViewer")
local audioBrowser = require("src/audio/ui/browser")
local spriteViewer = require("src/sprite/spriteViewer")
local styleViewer = require("src/styles/styleViewer")
local ribbon = require("src/ui/ribbon")
local colourPicker = require("src/ui/colourPicker")
local dragCapture = require("src/ui/components/dragCapture")
local tooltip = require("src/ui/components/compactTooltip")

-- Reject queued pointer hooks when a viewer is hidden or detached between Logic ticks.
dragCapture.checkTargetOnInput = true

local tools = {
    { label = "Model Viewer", open = modelViewer.openWindow, update = modelViewer.update, shutdown = modelViewer.shutdown },
    { label = "Font Viewer", open = fontViewer.openWindow, update = fontViewer.update, shutdown = fontViewer.shutdown },
    { label = "Audio Browser", open = audioBrowser.open, update = audioBrowser.update, shutdown = audioBrowser.shutdown },
    { label = "Sprite Viewer", open = spriteViewer.openWindow, update = spriteViewer.update, shutdown = spriteViewer.shutdown },
    { label = "StyleSheet Viewer", open = styleViewer.openWindow, update = styleViewer.update, shutdown = styleViewer.shutdown },
}

local function cancelInput()
    dragCapture.cancelActive()
    modelViewer.cancelInput()
    audioBrowser.cancelInput()
    spriteViewer.cancelInput()
    tooltip.hideAll()
end

Event.ContentLayerReady.Subscribe("rsLibraryRibbon", function(event)
    ribbon.mount(event.component, tools)
end)
Event.Logic.Subscribe("rsLibraryUi", function()
    dragCapture.update()
    tooltip.update()
    for _, tool in ipairs(tools) do tool.update() end
    colourPicker.update()
end)
Event.WindowFocusChanged.Subscribe("rsLibraryFocus", function(event)
    if not event.hasFocus then cancelInput() end
end)
Event.GameStateChanged.Subscribe("rsLibraryGameState", function(event)
    local leavingGame = event.oldState == GameState.GAME and event.newState ~= GameState.GAME
    if leavingGame then
        cancelInput()
        colourPicker.closeAll()
        modelViewer.cancelPlacement()
    end
    if event.newState == GameState.LOBBY or event.newState == GameState.LOGINSCREEN then
        modelViewer.logout()
        audioBrowser.shutdown()
    end
end)

function PluginShutdown()
    Event.ContentLayerReady.Unsubscribe("rsLibraryRibbon")
    Event.Logic.Unsubscribe("rsLibraryUi")
    Event.WindowFocusChanged.Unsubscribe("rsLibraryFocus")
    Event.GameStateChanged.Unsubscribe("rsLibraryGameState")
    cancelInput()
    colourPicker.closeAll()
    for _, tool in ipairs(tools) do tool.shutdown() end
    ribbon.release()
end
