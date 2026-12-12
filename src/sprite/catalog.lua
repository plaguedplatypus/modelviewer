-- Indexes every sprite name exposed by the active client and resolves cache dimensions by name.
local sizesByName
local catalog = {}

-- The client exposes sprite names and IDs. Match whole name tokens so, for
-- example, Bank includes BANK_BUTTONS but skips names containing RIVERBANK.
local function named(...)
    local tokens = { ... }
    for index, token in ipairs(tokens) do tokens[index] = "_" .. token .. "_" end
    return function(entry)
        local name = "_" .. entry.searchName .. "_"
        for _, token in ipairs(tokens) do
            if name:find(token, 1, true) then return true end
        end
        return false
    end
end

catalog.filters = {
    { label = "All sprites" },
    { label = "Abilities", includes = named("ABILITY", "ABILITIES") },
    { label = "Arrows", includes = named("ARROW", "ARROWS", "DIRECTION", "ROTATE") },
    { label = "Bank", includes = named("BANK", "BANKING") },
    { label = "Buttons", includes = named("BUTTON", "BUTTONS", "BTN") },
    { label = "Progress Bars", includes = named("HEADBAR", "PROGRESS") },
    { label = "Icons", includes = named("ICON", "ICONS") },
    { label = "Inventory", includes = named("INVENTORY", "INV") },
    { label = "Leagues", includes = named("LEAGUE", "LEAGUES") },
    { label = "Maps and Minimap", includes = named("MAP", "WORLDMAP", "MINIMAP") },
    { label = "Panels", includes = named("PANEL", "PANELS", "FRAME", "FRAMES", "WINDOW", "WINDOWS", "HEADER", "TILE") },
    { label = "Quests", includes = named("QUEST", "QUESTS") },
    { label = "Skills", includes = named("SKILL", "SKILLS", "SKILLING") },
    { label = "Treasure Hunter", includes = named("TH", "TREASURE_HUNTER") },
    { label = "Mobile", includes = named("MOBILE") },
    { label = "Numbered variants", includes = function(entry) return entry.searchName:find("_%d+$") end },
    { label = "Unknown size", includes = function(entry) return entry.size == nil end },
}

-- JS5 group names are hashed in lower case. The client exposes a comma
-- before a numbered sprite suffix as an underscore in the Lua name.
local function cachedSize(name)
    local hash = 0
    for index = 1, #name do hash = (31 * hash + name:byte(index)) & 0xFFFFFFFF end
    return sizesByName[hash]
end

local function findSize(name)
    local lowerName = name:lower()
    local exactSize = cachedSize(lowerName)
    local numberedName = lowerName:gsub("_(%d+)$", ",%1")
    if lowerName == numberedName then return exactSize end
    local numberedSize = cachedSize(numberedName)
    if exactSize and numberedSize then return nil end
    return exactSize or numberedSize
end

function catalog.load()
    local entries, seen = {}, {}
    local ids = id.Sprite
    if not ids then return entries end
    sizesByName = sizesByName or require("src/sprite/spriteDimensions").sizesByName or {}
    for key, value in pairs(ids) do
        local numericKey = type(key) == "number"
        local rawId = numericKey and key or value
        local name = numericKey and value or key
        local spriteId = type(rawId) == "number" and math.tointeger(rawId)
        if spriteId and spriteId >= 0 and type(name) == "string" and not seen[name] then
            seen[name] = true
            entries[#entries + 1] = {
                id = spriteId, name = name, searchName = name:upper(), size = findSize(name),
            }
        end
    end
    table.sort(entries, function(a, b)
        if a.id ~= b.id then return a.id < b.id end
        return a.name < b.name
    end)
    return entries
end

function catalog.find(entries, query, includes)
    local term = query:match("^%s*(.-)%s*$")
    if term == "" and not includes then return entries end
    local spriteId = math.tointeger(term)
    term = term:upper():gsub("%s+", "_")
    local matches = {}
    for _, entry in ipairs(entries) do
        local matchesQuery = (spriteId and entry.id == spriteId)
            or (not spriteId and entry.searchName:find(term, 1, true))
        if matchesQuery and (not includes or includes(entry)) then matches[#matches + 1] = entry end
    end
    return matches
end

return catalog
