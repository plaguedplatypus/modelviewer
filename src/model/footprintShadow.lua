-- Generates static ground shadows from placement dimensions and a fixed light direction.
local footprintShadow = {}
local sides = 16
local groundLift = 18
local groundDecor = HeightOffsetType and HeightOffsetType.GROUND_DECOR
local lightX, lightZ = 0.6, 0.8
local points, rgba, npcRGBA, triangles = { { x = 0, z = 0 } }, { 0xA0 }, { 0xBE }, {}
local rings = {
    { radius = 0.28, alpha = 124, npcAlpha = 170 },
    { radius = 0.55, alpha = 90, npcAlpha = 144 },
    { radius = 0.79, alpha = 42, npcAlpha = 62 },
    { radius = 1, alpha = 0, npcAlpha = 0 },
}

for ringIndex, ring in ipairs(rings) do
    local first = #points
    for index = 0, sides - 1 do
        local angle = index * 2 * math.pi / sides
        points[#points + 1] = { x = math.cos(angle) * ring.radius, z = math.sin(angle) * ring.radius }
        rgba[#rgba + 1] = ring.alpha
        npcRGBA[#npcRGBA + 1] = ring.npcAlpha

        -- ShapeData indices start at zero. Each new ring joins the previous one.
        local a, b = first + index, first + (index + 1) % sides
        if ringIndex == 1 then
            table.move({ 0, a, b }, 1, 3, #triangles + 1, triangles)
        else
            local innerA, innerB = a - sides, b - sides
            table.move({ innerA, a, b, innerA, b, innerB }, 1, 6, #triangles + 1, triangles)
        end
    end
end

-- Dimensions and offsets are in fine units. Raw model IDs and Objs have no
-- footprint in the API, so give those placements a small starting estimate.
function footprintShadow.estimate(npc, loc)
    if loc then
        local scale, offset, post = loc.modelScale, loc.modelOffset, loc.modelPostOffset
        return {
            radiusX = math.max(1, loc.width) * 220,
            radiusZ = math.max(1, loc.length) * 220,
            offsetX = offset.x * scale.x + post.x,
            offsetZ = offset.z * scale.z + post.z,
        }
    end
    if npc then
        local tiles = math.max(1, npc.gridSize)
        local height = npc.overlayHeight > 0 and npc.overlayHeight or 512 * tiles
        local radiusX = math.max(56 * tiles, math.min(220 * tiles, height * 0.20))
        local radiusZ = radiusX * 0.8
        local centreX, centreZ = 0, 0
        -- Picking bounds describe a box around some NPCs. They give a better
        -- estimate for unusual shapes than a circular tile footprint alone.
        local bounds = npc.customBounding
        if bounds then
            if bounds.maxX > bounds.minX then
                radiusX = (bounds.maxX - bounds.minX) / 2
                centreX = (bounds.maxX + bounds.minX) / 2
            end
            if bounds.maxZ > bounds.minZ then
                radiusZ = (bounds.maxZ - bounds.minZ) / 2
                centreZ = (bounds.maxZ + bounds.minZ) / 2
            end
            if bounds.maxY > bounds.minY then height = bounds.maxY - bounds.minY end
        end
        return { radiusX = radiusX, radiusZ = radiusZ, centreX = centreX, centreZ = centreZ,
            castLength = height * 0.62 }
    end
    return { radiusX = 112, radiusZ = 90, offsetX = 0, offsetZ = 0 }
end

function footprintShadow.draw(coord, origin, yaw, footprint, cached)
    if not cached or math.cos(yaw - cached.yaw) < 0.99995 then
        local cosYaw, sinYaw = math.cos(yaw), math.sin(yaw)
        local localX, localZ = footprint.centreX or 0, footprint.centreZ or 0
        local centreX = origin.x + (footprint.offsetX or 0) + cosYaw * localX + sinYaw * localZ
        local centreZ = origin.z + (footprint.offsetZ or 0) - sinYaw * localX + cosYaw * localZ
        local castLength = footprint.castLength or 0
        local alongX = cosYaw * lightX - sinYaw * lightZ
        local alongZ = sinYaw * lightX + cosYaw * lightZ
        local positions = {}
        for i, point in ipairs(points) do
            local dx, dz = point.x * footprint.radiusX, point.z * footprint.radiusZ
            -- Stretch the down-light half while keeping the darkest point beneath the NPC.
            local cast = math.max(0, point.x * alongX + point.z * alongZ) * castLength
            local x = centreX + cosYaw * dx + sinYaw * dz + lightX * cast
            local z = centreZ - sinYaw * dx + cosYaw * dz + lightZ * cast
            local y, found = World.GetGroundHeight(coord.level, math.floor(x + 0.5), math.floor(z + 0.5), groundDecor)
            if not found then return nil end
            positions[i] = Vector3.new(x, y + groundLift, z)
        end
        local shape = ShapeData.new()
        shape.positions = positions
        shape.tris = triangles
        shape.rgba = footprint.castLength and npcRGBA or rgba
        cached = { yaw = yaw, shape = shape }
    end
    ShapeList.Draw{ shapeData = cached.shape, ignoreDepth = false }
    return cached
end

return footprintShadow
