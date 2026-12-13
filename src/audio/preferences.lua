-- Stores browser preferences and optional per-tab selections and searches.
local preferences = {}
local defaults = {
    autoPlay = true,
    stopOnTabChange = true,
    stopOnClose = true,
    rememberSelection = true,
    rememberSearch = false,
    loop = false,
}
local key = "rsLibraryAudioPreferences"

function preferences.load()
    local saved = PersistentDB:GetStructuredData(key)
    if type(saved) ~= "table" then saved = {} end
    local settings = { selection = {}, query = {}, favorites = {} }
    for name, default in pairs(defaults) do
        local value = saved[name]
        settings[name] = default
        if type(value) == type(default) then settings[name] = value end
    end
    local savedSelection = type(saved.selection) == "table" and saved.selection or {}
    local savedQuery = type(saved.query) == "table" and saved.query or {}
    for _, tab in ipairs({ "Sounds", "Favorites" }) do
        if settings.rememberSelection then
            local selection = savedSelection[tab]
            if type(selection) == "string" then settings.selection[tab] = selection end
        end
        if settings.rememberSearch then
            local query = savedQuery[tab]
            if type(query) == "string" then settings.query[tab] = query:sub(1, 200) end
        end
    end
    local savedSounds = saved.favorites
    if type(savedSounds) == "table" then
        for name, enabled in pairs(savedSounds) do
            if type(name) == "string" and enabled == true then settings.favorites[name] = true end
        end
    end
    return settings
end

function preferences.save(settings)
    local saved = { favorites = settings.favorites }
    for name in pairs(defaults) do saved[name] = settings[name] end
    if settings.rememberSelection then saved.selection = settings.selection end
    if settings.rememberSearch then saved.query = settings.query end
    PersistentDB:SetStructuredData(key, saved)
end

return preferences
