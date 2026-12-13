-- Reads the client's audio IDs and builds searchable display labels.
local catalog = {}

local function searchText(value)
    return (value:lower():gsub("[_%s]+", " "):match("^%s*(.-)%s*$"))
end

local function readableName(name)
    return (name:gsub("_+", " "):lower():gsub("%f[%a]%a", string.upper))
end

local function byName(a, b)
    if a.labelSearch ~= b.labelSearch then return a.labelSearch < b.labelSearch end
    if a.resourceId ~= b.resourceId then return a.resourceId < b.resourceId end
    return a.fullName < b.fullName
end

-- Each entry retains the resource ID and its complete name for playback and copying.
-- Return nil if the client has no catalog ready for sounds.
function catalog.load()
    local ok, ids = pcall(function() return id.Sound end)
    if not ok then
        print("RS Library Audio Browser could not read id.Sound: " .. tostring(ids))
        return nil
    end
    if not ids then return nil end

    local entries, byReference = {}, {}
    for key, value in pairs(ids) do
        local name, resourceId = key, value
        if type(key) == "number" then name, resourceId = value, key end
        if type(name) == "string" and type(resourceId) == "number" and resourceId >= 0 then
            local fullName = "id.Sound." .. name
            local label = readableName(name)
            local entry = {
                resourceId = resourceId,
                fullName = fullName,
                label = label,
                labelSearch = searchText(label),
                nameSearch = searchText(fullName),
            }
            entries[#entries + 1] = entry
            byReference[fullName] = entry
        end
    end
    if #entries == 0 then return nil end
    table.sort(entries, byName)
    return entries, byReference
end

function catalog.favorites(byReference, saved)
    local favorites = {}
    for name in pairs(saved) do
        local entry = byReference[name]
        if entry then favorites[#favorites + 1] = entry end
    end
    table.sort(favorites, byName)
    return favorites
end

-- Filtering and Favorites preserve catalog order, so navigation can find a
-- row without allocating a reverse index for every search.
function catalog.indexOf(entries, entry)
    if not entry then return nil end
    local first, last = 1, #entries
    while first <= last do
        local middle = (first + last) // 2
        local candidate = entries[middle]
        if candidate == entry then return middle end
        if byName(candidate, entry) then
            first = middle + 1
        else
            last = middle - 1
        end
    end
    return nil
end

-- Each tab reuses its own result buffer. An empty query returns the source directly.
function catalog.find(entries, query, buffer, previousTerm)
    local term = searchText(query)
    if term == "" then return entries, term end
    local resourceId = tonumber(term)
    -- Only text searches narrow as the user types. Numeric IDs match exactly.
    if previousTerm and previousTerm ~= "" and not resourceId and not tonumber(previousTerm)
        and term:sub(1, #previousTerm) == previousTerm then
        entries = buffer
    end
    local count = 0
    for _, entry in ipairs(entries) do
        if resourceId == entry.resourceId or (not resourceId and (
            entry.labelSearch:find(term, 1, true) or entry.nameSearch:find(term, 1, true)
        )) then
            count = count + 1
            buffer[count] = entry
        end
    end
    for index = #buffer, count + 1, -1 do buffer[index] = nil end
    return buffer, term
end

return catalog
