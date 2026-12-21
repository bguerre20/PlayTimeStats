local _, addon = ...

local H = 3600

local function BuildDaily(pattern)
    local daily = {}
    local now = time()
    for i = 1, 7 do
        local offset = 7 - i
        local key = addon.GetDateKey(now - (offset * 86400))
        local entry = pattern[i]
        daily[key] = {
            active = math.floor(entry[1] * H),
            idle = math.floor(entry[2] * H),
        }
    end
    return daily
end

function addon.GetTestFixtures()
    local now = time()
    return {
        ["Tharok-Azeroth"] = {
            name = "Tharok",
            realm = "Azeroth",
            classFile = "WARRIOR",
            className = "Warrior",
            level = 60,
            totalPlayed = 412 * H + 1800,
            levelPlayed = 198 * H + 900,
            lastPlayedSync = now - 30,
            lastSeen = now - 30,
            tracked = {
                active = 148 * H,
                idle = 26 * H,
                combat = 86 * H,
                raid = 68 * H,
                dungeon = 44 * H,
                grouped = 122 * H,
                solo = 52 * H,
                rested = 31 * H,
                travel = 29 * H,
                crafting = 11 * H,
                auction = 6 * H,
                dead = 9 * H,
            },
            daily = BuildDaily({
                { 2.1, 0.4 }, { 1.4, 0.3 }, { 3.8, 0.5 }, { 0.9, 0.2 },
                { 2.6, 0.6 }, { 4.5, 0.7 }, { 3.2, 0.4 },
            }),
        },
        ["Lyraelle-Azeroth"] = {
            name = "Lyraelle",
            realm = "Azeroth",
            classFile = "MAGE",
            className = "Mage",
            level = 60,
            totalPlayed = 286 * H + 2400,
            levelPlayed = 124 * H,
            lastPlayedSync = now - 7200,
            lastSeen = now - 7200,
            tracked = {
                active = 104 * H,
                idle = 34 * H,
                combat = 52 * H,
                raid = 32 * H,
                dungeon = 38 * H,
                grouped = 78 * H,
                solo = 60 * H,
                rested = 46 * H,
                travel = 24 * H,
                crafting = 28 * H,
                auction = 19 * H,
                dead = 4 * H,
            },
            daily = BuildDaily({
                { 1.8, 0.7 }, { 2.4, 0.5 }, { 0.6, 0.2 }, { 3.1, 0.8 },
                { 1.2, 0.4 }, { 2.0, 0.6 }, { 1.5, 0.3 },
            }),
        },
        ["Seraphina-Azeroth"] = {
            name = "Seraphina",
            realm = "Azeroth",
            classFile = "PRIEST",
            className = "Priest",
            level = 60,
            totalPlayed = 224 * H,
            levelPlayed = 102 * H,
            lastPlayedSync = now - 86400,
            lastSeen = now - 86400,
            tracked = {
                active = 92 * H,
                idle = 15 * H,
                combat = 61 * H,
                raid = 54 * H,
                dungeon = 26 * H,
                grouped = 88 * H,
                solo = 19 * H,
                rested = 18 * H,
                travel = 14 * H,
                crafting = 18 * H,
                auction = 5 * H,
                dead = 6 * H,
            },
            daily = BuildDaily({
                { 0.5, 0.1 }, { 3.2, 0.4 }, { 0.0, 0.0 }, { 2.8, 0.3 },
                { 0.4, 0.1 }, { 3.5, 0.5 }, { 1.1, 0.2 },
            }),
        },
        ["Vexen-Azeroth"] = {
            name = "Vexen",
            realm = "Azeroth",
            classFile = "ROGUE",
            className = "Rogue",
            level = 58,
            totalPlayed = 138 * H + 1200,
            levelPlayed = 12 * H + 600,
            lastPlayedSync = now - (3 * 86400),
            lastSeen = now - (3 * 86400),
            tracked = {
                active = 64 * H,
                idle = 12 * H,
                combat = 38 * H,
                raid = 0,
                dungeon = 28 * H,
                grouped = 31 * H,
                solo = 45 * H,
                rested = 14 * H,
                travel = 25 * H,
                crafting = 9 * H,
                auction = 8 * H,
                dead = 5 * H,
            },
            daily = BuildDaily({
                { 2.2, 0.3 }, { 1.9, 0.2 }, { 1.1, 0.3 }, { 0.8, 0.1 },
                { 0.0, 0.0 }, { 0.0, 0.0 }, { 0.0, 0.0 },
            }),
        },
        ["Kaelisk-Azeroth"] = {
            name = "Kaelisk",
            realm = "Azeroth",
            classFile = "SHAMAN",
            className = "Shaman",
            level = 47,
            totalPlayed = 84 * H + 600,
            levelPlayed = 6 * H + 1800,
            lastPlayedSync = now - (2 * 86400),
            lastSeen = now - (2 * 86400),
            tracked = {
                active = 58 * H,
                idle = 8 * H,
                combat = 33 * H,
                raid = 0,
                dungeon = 19 * H,
                grouped = 24 * H,
                solo = 42 * H,
                rested = 10 * H,
                travel = 23 * H,
                crafting = 12 * H,
                auction = 4 * H,
                dead = 3 * H,
            },
            daily = BuildDaily({
                { 1.1, 0.2 }, { 0.8, 0.1 }, { 1.6, 0.2 }, { 2.0, 0.3 },
                { 1.7, 0.2 }, { 0.0, 0.0 }, { 0.0, 0.0 },
            }),
        },
        ["Marrow-Azeroth"] = {
            name = "Marrow",
            realm = "Azeroth",
            classFile = "HUNTER",
            className = "Hunter",
            level = 34,
            totalPlayed = 42 * H + 900,
            levelPlayed = 3 * H + 1200,
            lastPlayedSync = now - (5 * 86400),
            lastSeen = now - (5 * 86400),
            tracked = {
                active = 31 * H,
                idle = 6 * H,
                combat = 19 * H,
                raid = 0,
                dungeon = 7 * H,
                grouped = 9 * H,
                solo = 28 * H,
                rested = 7 * H,
                travel = 16 * H,
                crafting = 8 * H,
                auction = 2 * H,
                dead = 2 * H,
            },
            daily = BuildDaily({
                { 0.9, 0.2 }, { 1.5, 0.3 }, { 0.0, 0.0 }, { 0.0, 0.0 },
                { 0.0, 0.0 }, { 0.0, 0.0 }, { 0.0, 0.0 },
            }),
        },
    }
end
