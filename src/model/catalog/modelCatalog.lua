-- Owns model and item catalog naming rules and filter group matching.
local modelCatalog = {}

-- Only these asset configs expose an in-game name. Reuse a config when the
-- caller has already loaded it for the preview.
function modelCatalog.displayName(kind, assetId, asset)
    if kind ~= "NPC" and kind ~= "Loc" and kind ~= "Obj" then return nil end
    asset = asset or config[kind].FromID(assetId)
    local name = asset and asset.name
    if type(name) == "string" and name:find("%S") and name:lower() ~= "null" then
        return name
    end
end
local function matchesPrefix(name, prefixes)
    if prefixes then
        for _, prefix in ipairs(prefixes) do
            if name:sub(1, #prefix) == prefix then return true end
        end
    end
    return false
end

local function matchesGroup(name, group)
    if matchesPrefix(name, group.prefixes) then return true end
    if group.suffixes then
        for _, suffix in ipairs(group.suffixes) do
            if name:sub(-#suffix) == suffix then return true end
        end
    end
    if group.contains then
        for _, part in ipairs(group.contains) do
            if name:find(part, 1, true) then return true end
        end
    end
    if group.tokens then
        local delimitedName = "_" .. name .. "_"
        for _, token in ipairs(group.tokens) do
            if delimitedName:find("_" .. token .. "_", 1, true) then return true end
        end
    end
    return false
end

-- Unchecked groups take precedence. When Other is unchecked, only names
-- matching one of the remaining checked groups can pass.
function modelCatalog.catalogFilter(hiddenGroups, requiredGroups)
    if #hiddenGroups == 0 and not requiredGroups then return nil end
    if requiredGroups and #requiredGroups == 0 then return function() return false end end
    return function(name)
        for _, group in ipairs(hiddenGroups) do
            if matchesGroup(name, group) then return false end
        end
        if not requiredGroups then return true end
        for _, group in ipairs(requiredGroups) do
            if matchesGroup(name, group) then return true end
        end
        return false
    end
end

-- Item variants used internally by the client duplicate the browsable Obj.
local ignoredObjPrefixes = { "CERT_", "BOUGHT_", "MARKETPLACE_STORE_", "LENT_", "MACRO_" }

function modelCatalog.includeObjName(name)
    return not matchesPrefix(name, ignoredObjPrefixes)
end

return modelCatalog
