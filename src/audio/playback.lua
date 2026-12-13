-- Owns the single active preview and reports its observed playback state.
local playback = {}
local subscription = "rsLibraryAudioPlayback"
local startTimeoutTicks = 250 -- Five seconds at the client's 50 Hz logic rate.
local current

local function report(preview, status, detail)
    if preview.status == status then return end
    preview.status = status
    preview.onStatus(preview.entry, status, detail)
end

local function release()
    current = nil
    Event.Logic.Unsubscribe(subscription)
end

function playback.stop(silent)
    local preview = current
    if not preview then return end
    release()
    -- The ID-based API is safe if the instance expired since the last logic tick.
    if audio.Stop then
        audio.Stop(preview.instanceId)
    else
        pcall(function() preview.sound:Stop() end)
    end
    if not silent then report(preview, "Stopped") end
end

local function start(preview)
    local params = audio.SoundPlaybackParams.new()
    -- SCRIPT previews can be stopped. Their volume follows Sound Effects.
    params.type = audio.SoundType.SCRIPT
    params.audioBus = audio.AudioBus.SFX
    params.emitterShape = audio.EmitterShape.NONE
    local ok, sound = pcall(audio.Play, preview.entry.resourceId, params)
    if not ok or not sound then
        report(preview, "Playback failed", "The client could not start this resource.")
        return false
    end
    preview.sound = sound
    preview.instanceId = sound.id
    preview.observedPlaying = sound.isPlaying
    preview.waitingTicks = 0
    report(preview, preview.observedPlaying and "Playing" or "Loading")
    return true
end

local function update()
    local preview = current
    local ok, playing, paused = pcall(function()
        return preview.sound.isPlaying, preview.sound.isPaused
    end)
    if ok and paused then
        report(preview, "Paused")
    elseif ok and playing then
        preview.observedPlaying = true
        report(preview, "Playing")
    elseif preview.observedPlaying then
        if preview.settings.loop and start(preview) then return end
        release()
        if not preview.settings.loop then report(preview, "Finished") end
    elseif not ok or preview.waitingTicks >= startTimeoutTicks then
        playback.stop(true)
        report(preview, "Playback failed", "The preview did not start.")
    else
        preview.waitingTicks = preview.waitingTicks + 1
    end
end

function playback.play(entry, settings, onStatus)
    playback.stop(true)
    local preview = { entry = entry, settings = settings, onStatus = onStatus }
    if start(preview) then
        current = preview
        Event.Logic.Subscribe(subscription, update)
    end
end

function playback.togglePause()
    if not current then return end
    local sound = current.sound
    -- The client may expire a short effect between the last update and this click.
    pcall(function()
        if sound.isPaused then
            sound:Resume()
        elseif sound.isPlaying then
            sound:Pause()
        end
    end)
    update()
end

return playback
