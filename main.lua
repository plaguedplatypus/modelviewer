local modelViewer = require("src/model/modelViewer")
local fontViewer = require("src/fonts/fontViewer")
local audioBrowser = require("src/audio/ui/browser")
local spriteViewer = require("src/sprite/spriteViewer")
local ribbon = require("src/ui/ribbon")
local colourPicker = require("src/ui/colourPicker")
local dragCapture = require("src/ui/components/dragCapture")
local tooltip = require("src/ui/components/compactTooltip")

local tools = {
    { label = "Model Viewer", open = modelViewer.openWindow, update = modelViewer.update, shutdown = modelViewer.shutdown },
    { label = "Font Viewer", open = fontViewer.openWindow, update = fontViewer.update, shutdown = fontViewer.shutdown },
    { label = "Audio Browser", open = audioBrowser.open, update = audioBrowser.update, shutdown = audioBrowser.shutdown },
    { label = "Sprite Viewer", open = spriteViewer.openWindow, update = spriteViewer.update, shutdown = spriteViewer.shutdown },
}

local function cancelInput()
    dragCapture.cancelActive()
    modelViewer.cancelInput()
    audioBrowser.cancelInput()
    spriteViewer.cancelInput()
    tooltip.hideAll()
end

Event.ContentLayerReady.Subscribe("rsToolkitRibbon", function(event)
    ribbon.mount(event.component, tools)
end)
Event.Logic.Subscribe("rsToolkitUi", function()
    dragCapture.update()
    tooltip.update()
    for _, tool in ipairs(tools) do tool.update() end
    colourPicker.update()
end)
Event.WindowFocusChanged.Subscribe("rsToolkitFocus", function(event)
    if not event.hasFocus then cancelInput() end
end)
Event.GameStateChanged.Subscribe("rsToolkitGameState", function(event)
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
    Event.ContentLayerReady.Unsubscribe("rsToolkitRibbon")
    Event.Logic.Unsubscribe("rsToolkitUi")
    Event.WindowFocusChanged.Unsubscribe("rsToolkitFocus")
    Event.GameStateChanged.Unsubscribe("rsToolkitGameState")
    cancelInput()
    colourPicker.closeAll()
    for _, tool in ipairs(tools) do tool.shutdown() end
    ribbon.release()
end
