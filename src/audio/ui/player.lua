-- Renders the shared preview controls and the separately selected API reference.
local playback = require("src/audio/playback")
local uiParts = require("src/ui/components/controls")

local player = {}

function player.new(parent, width, settings, tip, actions)
    uiParts.fill(parent, 0x26221BFF, 0, 0, width, 85)
    local name = uiParts.label(parent, "", 8, 3, width - 136, uiParts.gold)
    local stateText = uiParts.label(parent, "", 8, 25, width - 16)
    local playSelected = uiParts.positionedButton(parent, "Play selected", width - 125, 4, 117, actions.playSelected, 28)
    local startX = (width - 422) // 2
    local previous = uiParts.positionedButton(parent, "Previous", startX, 51, 76, function() actions.step(-1) end, 28)
    local restart = uiParts.positionedButton(parent, "Restart", startX + 80, 51, 62, actions.restart, 28)
    local play = uiParts.positionedButton(parent, "Play", startX + 146, 51, 64, actions.playPause, 28)
    local stop = uiParts.positionedButton(parent, "Stop", startX + 214, 51, 50, function() playback.stop() end, 28)
    local nextSound = uiParts.positionedButton(parent, "Next", startX + 268, 51, 76, function() actions.step(1) end, 28)
    local loop = uiParts.toggle(parent, "Loop", startX + 348, 51, 74, settings.loop, function(active)
        settings.loop = active
    end)
    tip:bind(loop, "Repeat the active preview.")

    uiParts.label(parent, "Selected API reference", 0, 88, width - 160)
    local copyHint = uiParts.label(parent, "Ctrl+A, Ctrl+C", width - 160, 88, 160)
    copyHint.alignHorizontal = ui.AlignMode.BOTTOMRIGHT
    local setReference = uiParts.copyField(parent, {
        x = 0, y = 111, width = width - 140,
        placeholder = "Select a resource",
    })
    local favorite = uiParts.positionedButton(parent, "Add favorite", width - 134, 112, 134, actions.toggleFavorite, 28)

    return function(selection, preview, hasPrevious, hasNext)
        local entry = preview and preview.entry or selection
        local status = preview and preview.status or "Ready"
        local active = preview ~= nil and preview.active

        name.content = entry and entry.label or "Preview"
        if entry then
            stateText.content = string.format("%s  |  Sound  |  %d", status, entry.resourceId)
            if preview and preview.detail then stateText.content = stateText.content .. "  |  " .. preview.detail end
        else
            stateText.content = "Select a resource to preview."
        end
        play.label = status == "Playing" and "Pause" or (status == "Paused" and "Resume" or "Play")
        play.enabled = status ~= "Loading" and (active or selection ~= nil)
        playSelected.hidden = not (active and selection and selection ~= entry)
        restart.enabled = entry ~= nil
        stop.enabled = active
        previous.enabled, nextSound.enabled = hasPrevious, hasNext

        copyHint.hidden = selection == nil
        setReference(selection and selection.fullName)
        favorite.enabled = selection ~= nil
        local saved = selection and settings.favorites[selection.fullName]
        favorite.label = saved and "Remove favorite" or "Add favorite"
    end
end

return player
