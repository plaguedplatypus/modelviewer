-- Builds the viewer's searchable catalog from the active client's player emotes.
local playerEmotes = {}

-- Older emote definitions often omit the body Seq. These pairs were matched
-- against the BETA cache's Struct and Seq names. Keys are Struct IDs.
local fallbackSeqs = {
    -- Standard emotes, with the 2013 body animations where available.
    [1783] = 21981, [1789] = 21982, [1790] = 21984, [1791] = 21992,
    [1792] = 21983, [1793] = 21985, [1794] = 866, [1795] = 21988,
    [1796] = 21979, [1797] = 21980, [1798] = 21989, [1804] = 21987,
    [1805] = 21997, [1806] = 1128, [1817] = 1131, [1818] = 1130,
    [1819] = 1129, [1820] = 21995, [1821] = 21994, [1822] = 2106,
    [1823] = 2107, [1824] = 2108, [1825] = 21990, [1826] = 22000,
    [1827] = 21991, [1828] = 21993, [1829] = 21986,

    -- Unlockable emotes and theatre animations.
    [1830] = 2127, [1831] = 2128, [1832] = 2836, [1833] = 3543,
    [1834] = 3544, [1835] = 7272, [1836] = 4280, [1837] = 4275, [1838] = 4276,
    [1839] = 4278, [1840] = 6111, [1841] = 7563, [1842] = 21998,
    [1843] = 8770, [1844] = 9990, [1846] = 11044, [1847] = 10994,
    [1848] = 11542, [1851] = 28679, [1852] = 15104, [1854] = 15357,
    [2650] = 2566, [2651] = 2303, [2652] = 2312, [2653] = 2327,
    [2654] = 2416, [2655] = 2563, [2656] = 2417, [2657] = 2254,
    [2658] = 2252, [2659] = 2347, [2660] = 2238, [2661] = 2360,
    [2662] = 12926, [2663] = 12928, [2664] = 12929, [2665] = 12932,
    [2666] = 12934, [2667] = 12931, [2692] = 12544, [2697] = 12489,
    [2699] = 12487, [2700] = 12488, [2701] = 12500, [2702] = 12504,
    [2703] = 12505, [2704] = 12509, [2705] = 12691, [2706] = 12687,
    [2707] = 12688, [2708] = 12468, [2709] = 12469,

    -- Later unlocks, promotions, and events.
    [2749] = 13693, [2812] = 15419, [2935] = 15535, [2936] = 15520,
    [2937] = 15532, [2938] = 15529, [2939] = 15524, [2941] = 15526,
    [2942] = 15530, [2943] = 15604, [3671] = 38178, [3672] = 38181,
    [5559] = 18823, [7265] = 23248, [9780] = 16373, [9781] = 16376,
    [9782] = 16382, [9783] = 16380, [9925] = 18824, [10516] = 16913,
    [11187] = 17079, [11188] = 17103, [11189] = 17076, [11191] = 17077,
    [11192] = 17080, [11408] = 17186, [11409] = 17189, [11410] = 17211,
    [13875] = 17801, [13876] = 17799, [14966] = 20009, [19211] = 19720, [19212] = 19718,
    [19334] = 19979, [19431] = 20120, [19432] = 20123, [19437] = 20124,
    [19541] = 20073, [19542] = 20057, [19543] = 20058, [19544] = 20059,
    [19545] = 20079, [19546] = 20061, [19547] = 20063, [19548] = 20064,
    [19549] = 20065, [19550] = 20067, [19551] = 20074, [19552] = 20075,
    [19553] = 20076, [19554] = 20070, [19555] = 20078, [19556] = 20077,
    [19557] = 20071, [21071] = 20676, [21072] = 20676, [21073] = 20676,
    [21074] = 20677, [21075] = 20677, [21076] = 20677,
    [22600] = 21184, [22601] = 21175, [24033] = 21829, [24283] = 24507,
    [25670] = 22345, [25671] = 22350, [25672] = 22349, [25673] = 22276,
    [25674] = 22276, [25675] = 22276, [25739] = 22508, [28034] = 23279,
    [28035] = 23301, [28036] = 23301,
    [28421] = 23857, [28733] = 24492, [29165] = 24712, [29196] = 24853,
    [29404] = 25009, [29405] = 25008, [29406] = 25010, [29407] = 25006,
    [29766] = 25323, [30752] = 26224, [32684] = 27864, [32685] = 27865,
    [32686] = 19733, [32687] = 27854, [32781] = 29887, [32782] = 27965, [33162] = 28329,
    [33203] = 28396, [35022] = 29857, [35227] = 29881, [35228] = 29882,
    [35229] = 29883, [35230] = 29884, [35272] = 30039, [38652] = 31168,
    [38763] = 31184, [1288] = 30336, [1289] = 30354, [1290] = 30356,
    [1291] = 30358, [1292] = 30360, [42642] = 32468,
}

-- Key rows by the playable Seq and label them with the in-game emote names.
-- The config name remains searchable and is shown in Model information.
function playerEmotes.load(seqNames)
    local catalog = { count = 0, maxId = 0, source = "Player emotes", labels = {} }
    local emoteConfigs = config.Enum.EMOTES2_STRUCTS
    local nameParam = config.Param.EMOTES2_NAME
    if not emoteConfigs or not nameParam then return catalog end

    local seqParams = {}
    for _, name in ipairs({ "EMOTES2_PLAYER_ANIM", "EMOTES2_SEQ", "MTXMGT_PREVIEW_ANIM" }) do
        local param = config.Param[name]
        if param then seqParams[#seqParams + 1] = param end
    end

    local seen = {}
    local function add(emote)
        if not emote or seen[emote.id] then return end
        seen[emote.id] = true
        local name = emote:GetParamValue(nameParam)
        if type(name) ~= "string" or name == "" then return end

        local seq
        -- Use a body animation from the definition when one is available.
        for _, param in ipairs(seqParams) do
            local seqId = emote:GetParamValue(param)
            if type(seqId) == "number" and seqId >= 0 then seq = config.Seq.FromID(seqId) end
            if seq then break end
        end
        if not seq and fallbackSeqs[emote.id] then seq = config.Seq.FromID(fallbackSeqs[emote.id]) end
        if not seq then return end

        local seqId = seq.id
        if not catalog[seqId] then
            local seqName = seqNames[seqId] or seq.configName
            if not seqName or seqName == "" then seqName = "Unnamed Seq" end
            catalog[seqId] = seqName:upper():gsub("%s+", "_")
            catalog.labels[seqId] = name
            catalog.count = catalog.count + 1
            catalog.maxId = math.max(catalog.maxId, seqId)
        elseif catalog.labels[seqId] ~= name then
            catalog.labels[seqId] = catalog.labels[seqId] .. " / " .. name
        end
        catalog[seqId] = catalog[seqId] .. " " .. name:upper():gsub("%s+", "_")
    end

    for _, entry in ipairs(emoteConfigs.values) do add(entry[2]) end
    -- The Bow action can use Curtsy, which has its own definition.
    add(config.Struct.EMOTES2_CURTSY)
    return catalog
end

return playerEmotes
