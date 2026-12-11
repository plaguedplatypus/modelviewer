-- Estimates a preview pivot and fit distance from the size data available for each asset.
local categories = require("src/model/catalog/catalogCategories")
local modelCatalog = require("src/model/catalog/modelCatalog")

local framing = {}
local tileSize = 512
local isHouseFurniture = modelCatalog.catalogFilter({}, { categories.houseFurniture })

-- The pivot is in scaled model units, before the Loc's config translation.
-- Half-extents are absent when the API offers no usable size estimate.
local function box(width, height, length)
    return {
        x = 0, y = height / 2, z = 0,
        halfWidth = width / 2, halfHeight = height / 2, halfLength = length / 2,
    }
end

local function pickingBox(asset)
    local bounds = asset.customBounding
    if not bounds then return end
    local width, height, length = bounds.maxX - bounds.minX, bounds.maxY - bounds.minY, bounds.maxZ - bounds.minZ
    local total = width + height + length
    if not (width >= 0 and height >= 0 and length >= 0 and total > 0 and total < math.huge) then return end
    local result = box(width, height, length)
    result.x = bounds.minX + result.halfWidth
    result.y = bounds.minY + result.halfHeight
    result.z = bounds.minZ + result.halfLength
    result.autoFit = true
    return result
end

function framing.estimate(tab, asset, npcHeight)
    if tab == "npc" and asset then
        local span = math.max(1, asset.gridSize) * tileSize
        return pickingBox(asset) or box(span, npcHeight, span)
    end
    if tab == "loc" and asset then
        local scale, offset, post = asset.modelScale, asset.modelOffset, asset.modelPostOffset
        local offsetX = offset.x * scale.x + post.x
        local offsetY = offset.y * scale.y + post.y
        local offsetZ = offset.z * scale.z + post.z
        local result = pickingBox(asset)
        if result then
            -- Picking coordinates are relative to the Loc origin. Remove the
            -- config translation before rotating the pivot of the preview parts.
            result.x = result.x - offsetX
            result.y = result.y - offsetY
            result.z = result.z - offsetZ
        else
            local width = math.max(1, asset.width) * tileSize
            local length = math.max(1, asset.length) * tileSize
            -- A wide footprint does not imply an equally tall model.
            local height = math.max(700, math.min(1400, math.max(width, length) * 1.25))
            result = box(width, height, length)
        end
        result.offsetX, result.offsetY, result.offsetZ = offsetX, offsetY, offsetZ
        result.autoFit = true
        return result
    end
    if tab == "obj" and asset and asset.configName and isHouseFurniture(asset.configName) then
        -- Scene furniture is usually larger and stands above the item origin.
        -- Obj configs do not expose dimensions, so frame a typical furnishing.
        local result = box(2 * tileSize, 1400, 2 * tileSize)
        result.autoFit = true
        return result
    end
    return { x = 0, y = tab == "obj" and 0 or 350, z = 0 }
end

-- Model Viewer applies yaw first, then pitch around the screen's horizontal axis.
function framing.rotatePivot(frame, yaw, pitch)
    local sinYaw, cosYaw = math.sin(yaw), math.cos(yaw)
    local sinPitch, cosPitch = math.sin(pitch), math.cos(pitch)
    local x = frame.x * cosYaw + frame.z * sinYaw
    local z = frame.z * cosYaw - frame.x * sinYaw
    return x, frame.y * cosPitch - z * sinPitch, frame.y * sinPitch + z * cosPitch
end

function framing.fitDistance(frame, yaw, pitch, aspect, tanHalfFov)
    local sinYaw, cosYaw = math.abs(math.sin(yaw)), math.abs(math.cos(yaw))
    local sinPitch, cosPitch = math.abs(math.sin(pitch)), math.abs(math.cos(pitch))
    local across = cosYaw * frame.halfWidth + sinYaw * frame.halfLength
    local along = sinYaw * frame.halfWidth + cosYaw * frame.halfLength
    local vertical = cosPitch * frame.halfHeight + sinPitch * along
    local depth = cosPitch * along + sinPitch * frame.halfHeight
    local padding = 1.2
    return depth + padding * math.max(vertical / tanHalfFov, across / (tanHalfFov * aspect))
end

return framing
