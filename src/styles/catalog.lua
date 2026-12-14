-- Indexes client styles with documented or likely preview types.
local search = require("src/search")
local catalog = {}
local maxStyleId = 0x7FFFFFFF
catalog.types = {
    { key = "Button", label = "Button", prefix = "BUTTON", names = { "BUTTON_DEFAULT", "BUTTON_CORNERED_NEUTRAL" } },
    { key = "Check", label = "Checkbox", prefix = "CHECKBOX", names = {
        "CHECKBOX_DEFAULT", "CHECKBOX_DEFAULT_LEFT_ALIGNED", "CHECKBOX_DEFAULT_RIGHT_ALIGNED",
    } },
    { key = "InputField", label = "Input Field", prefix = "INPUT", names = { "INPUT_DEFAULT" } },
    { key = "RadioGroup", label = "Radio Group", prefix = "RADIO", names = { "RADIO_DEFAULT" } },
    { key = "List", label = "List / Dropdown", prefix = "DROPDOWN", names = { "DROPDOWN_DEFAULT" } },
    { key = "ComboField", label = "Combo Field", prefix = "COMBO", names = { "COMBO_DEFAULT" } },
    { key = "Slider", label = "Slider", prefix = "SLIDER", names = { "SLIDER_DEFAULT" } },
    { key = "GroupBox", label = "Group Box", prefix = "GROUPBOX", names = { "DEFAULT" } },
    { key = "Carousel", label = "Carousel", prefix = "CAROUSEL", names = { "CAROUSEL_DEFAULT" } },
    { key = "PagedCarousel", label = "Paged Carousel", prefix = "PAGED_CAROUSEL", names = {
        "PAGED_CAROUSEL_DEFAULT", "PAGED_CAROUSEL_FULL", "PAGED_CAROUSEL_SINGLE", "PAGED_CAROUSEL_TRIPLE",
    } },
    { key = "PagedLayer", label = "Paged Layer", prefix = "PAGED_LAYER", names = { "PAGED_LAYER_DEFAULT" } },
    { key = "RadialProgressOverlay", label = "Radial Progress", prefix = "RADIAL", names = {
        "RADIAL_DEFAULT", "RADIAL_CIRCLE", "RADIAL_SQUARE",
    } },
}

local function validId(id)
    return math.type(id) == "integer" and id >= 0 and id <= maxStyleId
end

function catalog.load()
    local ok, names = pcall(search.load, "StyleSheet")
    if not ok then return nil end
    local entries, ordered, documented = {}, {}, {}
    for _, component in ipairs(catalog.types) do
        for _, name in ipairs(component.names) do documented[name] = component end
    end
    for numericId, name in pairs(names) do
        -- Discovery only needs the client ID table.
        if validId(numericId) then
            local component = documented[name]
            local confidence = component and "documented" or nil
            if not component then
                for _, candidate in ipairs(catalog.types) do
                    if name:sub(1, #candidate.prefix + 1) == candidate.prefix .. "_" then
                        component, confidence = candidate, "inferred from name"
                        break
                    end
                end
            end
            if component then
                local entry = {
                    id = numericId, name = name, searchName = name:upper(),
                    component = component, confidence = confidence,
                }
                entries[numericId] = entry
                ordered[#ordered + 1] = entry
            end
        end
    end
    table.sort(ordered, function(a, b) return a.id < b.id end)

    local function matchesType(entry, filter)
        return filter == "all" or entry.component.key == filter
    end

    local function find(query, filter)
        local numericId = math.tointeger(query)
        if numericId then
            local entry = entries[numericId]
            return entry and matchesType(entry, filter) and { entry } or {}
        end
        local term = query:match("^%s*(.-)%s*$"):upper():gsub("%s+", "_")
        local result = {}
        for _, entry in ipairs(ordered) do
            if matchesType(entry, filter) and entry.searchName:find(term, 1, true) then
                result[#result + 1] = entry
            end
        end
        return result
    end

    return { entries = entries, find = find }
end

function catalog.reference(entry)
    if not entry.name then return tostring(entry.id) end
    if entry.name:match("^[A-Z_][A-Z0-9_]*$") then return "id.StyleSheet." .. entry.name end
    return "id.StyleSheet[" .. string.format("%q", entry.name) .. "]"
end

return catalog
