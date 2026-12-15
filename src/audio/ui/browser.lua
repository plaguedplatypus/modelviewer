-- Opens the Sounds and Favorites pages with a shared preview player.
local playback = require("src/audio/playback")
local preferences = require("src/audio/preferences")
local catalog = require("src/audio/catalog")
local uiParts = require("src/ui/components/controls")
local results = require("src/audio/ui/results")
local player = require("src/audio/ui/player")
local windows = require("src/ui/windows/toolWindow")
local tooltip = require("src/ui/components/compactTooltip")

local browser = {}
local window, settings, tip
local activePage
local pages = {}
local clickSubscription = "rsLibraryAudioClick"
local doubleClickTicks = 20 -- 400 ms at 50 logic ticks per second.
local pendingClick

local function clearPendingClick()
    if not pendingClick then return end
    pendingClick = nil
    Event.Logic.Unsubscribe(clickSubscription)
end

local function doubleClicked(entry)
    local repeated = pendingClick and pendingClick == entry
    clearPendingClick()
    if repeated then return true end
    pendingClick = entry
    -- Only watch the short interval after a first click.
    local ticks = 0
    Event.Logic.Subscribe(clickSubscription, function()
        ticks = ticks + 1
        if ticks >= doubleClickTicks then clearPendingClick() end
    end)
    return false
end

local function openSettings()
    if not window or not window.isAttached() or window.surface.hidden then return end
    tip:hide()
    if windows.show(window.dialog) then return end
    local dialog = windows.create({
        title = "Audio Browser Settings", style = "stone", width = 400, height = 190,
        owner = window, retainOnClose = true,
    })
    if not dialog then return end
    local content = dialog.content
    local options = {
        { "stopOnTabChange", "Stop playback when switching tabs" },
        { "stopOnClose", "Stop playback when closing browser" },
        { "rememberSelection", "Remember last selected resource" },
        { "rememberSearch", "Remember search filters" },
    }
    for index, option in ipairs(options) do
        local key, caption = option[1], option[2]
        local y = 10 + (index - 1) * 34
        uiParts.label(content, caption, 10, y + 3, content.width - 83)
        uiParts.positionedButton(content, settings[key] and "On" or "Off", content.width - 68, y, 58, function(button)
            settings[key] = not settings[key]
            button.label = settings[key] and "On" or "Off"
            preferences.save(settings)
        end, 28)
    end
end

local function buildWindow(parent)
    local width = math.max(460, math.min(700, parent.width))
    local height = math.max(455, math.min(645, parent.height))
    window = windows.create({
        title = "Audio Browser", style = "stone", width = width, height = height,
    }, function()
        clearPendingClick()
        activePage.setVisible(false)
        tip:hide()
        if settings.stopOnClose then playback.stop() end
        preferences.save(settings)
    end)

    if not window then return end
    local owner = window
    tip = tooltip.new(owner.surface, owner.isAttached, { dismissWhenTargetUnavailable = true })
    local content = window.content
    local inset, footerHeight = 10, 141
    local contentWidth = content.width - 2 * inset
    local footer = ui.Layer.new(content)
    footer:SetPos(inset, -footerHeight - inset, 0, 1)
    footer:SetSize(contentWidth, footerHeight)

    local entries, byReference
    local preview, renderPlayer

    local function getEntries(tab)
        if not entries then
            entries, byReference = catalog.load()
        end
        if entries and tab == "Favorites" then
            return catalog.favorites(byReference, settings.favorites)
        end
        return entries
    end

    local function adjacent(delta)
        return activePage.adjacent(delta, preview and preview.entry)
    end

    local function refresh()
        if window ~= owner or not owner.isAttached() or owner.surface.hidden or not activePage then return end
        activePage.refresh(preview and preview.active and preview or nil)
        renderPlayer(activePage.selection(), preview, adjacent(-1) ~= nil, adjacent(1) ~= nil)
    end

    local function start(entry)
        if not entry then return end
        playback.play(entry, settings, function(resource, status, detail)
            local active = status == "Playing" or status == "Paused" or status == "Loading"
            preview = { entry = resource, status = status, detail = detail, active = active }
            refresh()
        end)
    end

    local function playSelected()
        start(activePage.selection())
    end

    renderPlayer = player.new(footer, contentWidth, settings, tip, {
        playSelected = playSelected,
        playPause = function()
            if preview and preview.active then playback.togglePause() else playSelected() end
        end,
        restart = function()
            if preview then start(preview.entry) else playSelected() end
        end,
        step = function(delta)
            local entry = adjacent(delta)
            if not entry then return end
            activePage.select(entry)
            start(entry)
        end,
        toggleFavorite = function()
            local entry = activePage.selection()
            if not entry then return end
            local saved = settings.favorites
            if saved[entry.fullName] then
                saved[entry.fullName] = nil
            else
                saved[entry.fullName] = true
            end
            preferences.save(settings)
            local favorites = pages.Favorites
            if favorites then
                favorites.invalidate()
                if activePage == favorites then return favorites.load() end
            end
            refresh()
        end,
    })

    local function onRowClick(entry, changed)
        local repeated = doubleClicked(entry)
        local active = preview and preview.active
        if changed and not active then preview = nil end
        if repeated or (settings.autoPlay and changed) then
            -- A second click should not restart playback that auto-play just started.
            if not (active and preview.entry == entry) then
                return start(entry)
            end
        end
        refresh()
    end

    local tabs = {}
    local function activate(tab)
        if not owner.isAttached() or owner.surface.hidden then return end
        if activePage and activePage == pages[tab] then return end
        clearPendingClick()
        tip:hide()
        if activePage then
            activePage.setVisible(false)
            if settings.stopOnTabChange then
                playback.stop(true)
                preview = nil
            end
        end
        if not pages[tab] then
            local page = ui.Layer.new(content)
            page:SetPos(inset, inset + 34)
            page:SetSize(contentWidth, content.height - footerHeight - 3 * inset - 34)
            pages[tab] = results.new(page, {
                window = owner, width = contentWidth, settings = settings, tip = tip,
                tab = tab,
                getEntries = getEntries, onClick = onRowClick, onChange = refresh,
            })
        end
        activePage = pages[tab]
        activePage.setVisible(true)
        activePage.load()
        for name, button in pairs(tabs) do uiParts.mark(button, name == tab) end
    end

    tabs.Sounds = uiParts.positionedButton(content, "SOUNDS", inset, inset, 100, function() activate("Sounds") end, 28)
    tabs.Favorites = uiParts.positionedButton(content, "FAVORITES", inset + 104, inset, 100,
        function() activate("Favorites") end, 28)
    local settingsX = inset + contentWidth - 78
    local gearId = id.Sprite.RS3_ICON_SETTINGS_30PX_2
    local settingsButton = uiParts.positionedButton(content, gearId and "" or "Settings", settingsX, inset, 78,
        openSettings, 28)
    if gearId then
        local gear = ui.Sprite.new(content)
        gear:SetPos(settingsX + 29, inset + 4)
        gear:SetSize(20, 20)
        gear.spriteID = gearId
        gear.clickthrough = true
    end
    tip:bind(settingsButton, "Audio Browser Settings")
    activate("Sounds")
end

function browser.update()
    if not window then return end
    if windows.isAttached(window) then
        windows.update(window)
    else
        browser.shutdown()
    end
end

function browser.open()
    if windows.show(window) then
        activePage.setVisible(true)
        activePage.load()
        return
    end
    browser.shutdown()
    local parent = windows.getHost()
    if not parent or parent.width <= 0 or parent.height <= 0 then return end
    settings = preferences.load()
    buildWindow(parent)
end

function browser.cancelInput()
    clearPendingClick()
    if tip then tip:hide() end
end

function browser.shutdown()
    clearPendingClick()
    playback.stop(true)
    if settings then preferences.save(settings) end
    if tip then tip:destroy() end
    pages = {}
    windows.destroy(window)
    window, settings, tip, activePage = nil, nil, nil, nil
end

return browser
