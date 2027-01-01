local addonName, addon = ...

local graph, questDB, building, failed
local listeners = {}
local worker = CreateFrame("Frame")

local function database()
    local lib
    if type(GetLibQuestieDB) == "function" then
        local ok, result = pcall(GetLibQuestieDB, 4, addonName)
        if ok then lib = result end
    else
        lib = rawget(_G, "LibQuestieDB")
        if lib and lib.RequireContract and not lib.RequireContract(4) then lib = nil end
    end
    local db = lib and lib.Quest
    if not db then db = rawget(_G, "QuestDB") end
    if db and db.GetAllIds and db.name and db.preQuestSingle and db.preQuestGroup
        and db.childQuests and db.nextQuestInChain then
        return db
    end
end

local function connect(index, from, to)
    if type(from) ~= "number" or type(to) ~= "number" or from <= 0 or to <= 0 or from == to then return end
    index[from] = index[from] or { before = {}, after = {} }
    index[to] = index[to] or { before = {}, after = {} }
    index[from].after[to] = true
    index[to].before[from] = true
end

local function build(db)
    local index = {}
    local ids = db.GetAllIds()
    for i, id in ipairs(ids) do
        index[id] = index[id] or { before = {}, after = {} }
        for _, parent in ipairs(db.preQuestSingle(id) or {}) do connect(index, parent, id) end
        for _, parent in ipairs(db.preQuestGroup(id) or {}) do connect(index, parent, id) end
        for _, child in ipairs(db.childQuests(id) or {}) do connect(index, id, child) end
        connect(index, id, db.nextQuestInChain(id))
        if i % 100 == 0 then coroutine.yield() end
    end
    return index
end

function addon.EnsureChains(callback)
    if graph then callback(); return end
    if not building then
        questDB = database()
        if not questDB then callback("Enable QuestieDB to see quest chains."); return end
        failed = nil
        building = coroutine.create(function() return build(questDB) end)
    end
    listeners[#listeners + 1] = callback
    worker:SetScript("OnUpdate", function(self)
        local ok, result = coroutine.resume(building)
        if not ok or coroutine.status(building) == "dead" then
            if ok then graph = result else failed = "Could not read quest chains from QuestieDB." end
            building = nil
            self:SetScript("OnUpdate", nil)
            local waiting = listeners
            listeners = {}
            for _, done in ipairs(waiting) do done(failed) end
        end
    end)
end

function addon.GetChain(questID)
    if not graph or not graph[questID] then return nil end
    local seen, queue, head = { [questID] = true }, { questID }, 1
    local truncated = false
    while head <= #queue do
        local node = graph[queue[head]]
        head = head + 1
        for _, edges in ipairs({ node.before, node.after }) do
            local ids = {}
            for id in pairs(edges) do ids[#ids + 1] = id end
            table.sort(ids)
            for _, id in ipairs(ids) do
                if not seen[id] then
                    if #queue >= 120 then
                        truncated = true
                    else
                        seen[id] = true
                        queue[#queue + 1] = id
                    end
                end
            end
        end
    end

    local ordered, remaining = {}, {}
    for id in pairs(seen) do remaining[id] = true end
    while next(remaining) do
        local ready = {}
        for id in pairs(remaining) do
            local blocked = false
            for previous in pairs(graph[id].before) do
                if remaining[previous] then blocked = true; break end
            end
            if not blocked then ready[#ready + 1] = id end
        end
        if #ready == 0 then
            for id in pairs(remaining) do ready[#ready + 1] = id end
        end
        table.sort(ready)
        for _, id in ipairs(ready) do
            remaining[id] = nil
            local name = questDB.name(id)
            ordered[#ordered + 1] = { id = id, name = name and name ~= "" and name or ("Quest #" .. id) }
        end
    end
    return ordered, truncated
end
