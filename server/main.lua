-- vanta-scrapyard server. It owns the wanted list and every payout. A client only asks to scrap the car it is
-- driving; the server checks the car itself (its model is on the list, it is in the yard, the player is its
-- driver, it isn't a player's own car), times the work, deletes the car and pays materials from config.

Core = exports['vanta-core']:GetCoreObject()
AddEventHandler('Vanta:Server:UpdateObject', function() Core = exports['vanta-core']:GetCoreObject() end)

local wanted = {}      -- list of model names
local pending = {}     -- [src] = { netId, plate, model, startedAt, duration }
local busyCars = {}    -- [netId] = src
local lastScrap = {}   -- [src] = ms of the last car scrapped
local lastAsk = {}     -- [src] = ms
local lastList = {}    -- [src] = ms

local SY = {}
Scrapyard = SY -- for the tests

local function now() return GetGameTimer() end
local function inventory() return exports[Core.Config.Integrations and Core.Config.Integrations.Inventory or 'vanta-inventory'] end

local function notify(src, key, kind, subs)
    Core.Functions.Notify(src, Lang:t(key, subs), kind or 'primary')
end

local function trim(s) return (tostring(s or ''):gsub('^%s+', ''):gsub('%s+$', '')) end

-- ── The wanted list ────────────────────────────────────────────────────────

--- Picks a new list: Config.VehicleCount different models.
function SY.NewList()
    local pool = {}
    for _, name in ipairs(Config.Vehicles) do
        local dupe = false
        for _, p in ipairs(pool) do if p == name then dupe = true break end end
        if not dupe then pool[#pool + 1] = name end
    end
    wanted = {}
    for _ = 1, math.min(Config.VehicleCount, #pool) do
        wanted[#wanted + 1] = table.remove(pool, math.random(1, #pool))
    end
end

function SY.Wanted() return wanted end

--- The list index of this model (a hash), or nil
function SY.WantedIndex(model)
    for i, name in ipairs(wanted) do
        if joaat(name) == model then return i end
    end
end

CreateThread(function()
    while true do
        SY.NewList()
        Wait(Config.ListRefreshMinutes * 60000)
    end
end)

-- ── Checks ─────────────────────────────────────────────────────────────────

--- Is this point inside the box (heading in degrees; width on the box's X, length on its Y)?
function SY.InBox(p, box)
    if math.abs(p.z - box.coords.z) > 3.0 then return false end
    local dx, dy = p.x - box.coords.x, p.y - box.coords.y
    local h = math.rad(box.heading or 0.0)
    local c, s = math.cos(h), math.sin(h)
    local x, y = dx * c + dy * s, -dx * s + dy * c
    return math.abs(x) <= box.width / 2 + 1.0 and math.abs(y) <= box.length / 2 + 1.0 -- a metre of slack
end

local function inYard(coords)
    for _, loc in pairs(Config.Locations) do
        if SY.InBox(coords, loc.deliver) then return true end
    end
    return false
end

--- Is this plate a player's car?
function SY.Owned(plate)
    local raw, clean = tostring(plate or ''), trim(plate)
    return MySQL.scalar.await('SELECT 1 FROM player_vehicles WHERE plate = ? OR plate = ? LIMIT 1', { raw, clean }) ~= nil
end

--- The car the player is driving, with its net id, plate and model, or nil and the reason.
local function drivenCar(src)
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 then return nil end
    local veh = GetVehiclePedIsIn(ped, false)
    if not veh or veh == 0 or not DoesEntityExist(veh) then return nil, 'error.not_in_vehicle' end
    if GetPedInVehicleSeat(veh, -1) ~= ped then return nil, 'error.not_driver' end
    return veh, NetworkGetNetworkIdFromEntity(veh), GetVehicleNumberPlateText(veh), GetEntityModel(veh)
end

-- ── Scrapping ──────────────────────────────────────────────────────────────

--- Starts scrapping the car the player drives. Returns the duration (ms), or nil.
function SY.Start(src)
    if not Core.Functions.GetPlayer(src) or pending[src] then return nil end
    if lastAsk[src] and now() - lastAsk[src] < 1000 then return nil end
    lastAsk[src] = now()
    local veh, netId, plate, model = drivenCar(src)
    if not veh then return netId and notify(src, netId, 'error') or nil end
    if not inYard(GetEntityCoords(veh)) then return nil end
    if lastScrap[src] and now() - lastScrap[src] < Config.ScrapCooldown * 1000 then return notify(src, 'error.too_soon', 'error') end
    if not SY.WantedIndex(model) then return notify(src, 'error.cannot_scrap', 'error') end
    if busyCars[netId] and busyCars[netId] ~= src then return nil end
    if not Config.AllowOwned and SY.Owned(plate) then return notify(src, 'error.smash_own', 'error') end
    local duration = math.random(Config.ScrapTime[1], Config.ScrapTime[2])
    pending[src] = { netId = netId, plate = plate, model = model, startedAt = now(), duration = duration }
    busyCars[netId] = src
    return duration
end

local function pay(src)
    local inv = inventory()
    local rolls = math.random(Config.Rewards.Rolls[1], Config.Rewards.Rolls[2])
    for _ = 1, rolls do
        local item = Config.Rewards.Items[math.random(1, #Config.Rewards.Items)]
        local amount = math.random(Config.Rewards.Amount[1], Config.Rewards.Amount[2])
        local ok, added = pcall(function() return inv:AddItem(src, item, amount, false, nil, 'vanta-scrapyard') end)
        if ok and added and Core.Shared.Items[item] then TriggerClientEvent('vanta-inventory:client:ItemBox', src, Core.Shared.Items[item], 'add') end
    end
    local bonus = Config.Rewards.Bonus
    if bonus and math.random() * 100 < bonus.chance then
        local ok, added = pcall(function() return inv:AddItem(src, bonus.item, math.random(bonus.amount[1], bonus.amount[2]), false, nil, 'vanta-scrapyard') end)
        if ok and added and Core.Shared.Items[bonus.item] then TriggerClientEvent('vanta-inventory:client:ItemBox', src, Core.Shared.Items[bonus.item], 'add') end
    end
end

--- Finishes: only after the time, for the same car, still in the yard and still wanted. The car is deleted here.
function SY.Finish(src)
    local p = pending[src]
    pending[src] = nil
    if not p then return false end
    busyCars[p.netId] = nil
    if now() - p.startedAt < p.duration - 300 then return false end
    local veh = NetworkGetEntityFromNetworkId(p.netId)
    if not veh or veh == 0 or not DoesEntityExist(veh) then return false end
    if GetVehicleNumberPlateText(veh) ~= p.plate or GetEntityModel(veh) ~= p.model then return false end
    if not inYard(GetEntityCoords(veh)) then return false end
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 or #(GetEntityCoords(ped) - GetEntityCoords(veh)) > 6.0 then return false end
    local index = SY.WantedIndex(p.model)
    if not index then return notify(src, 'error.cannot_scrap', 'error') end
    table.remove(wanted, index)
    DeleteEntity(veh)
    lastScrap[src] = now()
    pay(src)
    notify(src, 'success.scrapped', 'success')
    return true
end

function SY.Cancel(src)
    local p = pending[src]
    pending[src] = nil
    if p then busyCars[p.netId] = nil end
end

Core.Functions.CreateCallback('vanta-scrapyard:server:Start', function(source, cb) cb(SY.Start(source)) end)
RegisterNetEvent('vanta-scrapyard:server:Finish', function() SY.Finish(source) end)
RegisterNetEvent('vanta-scrapyard:server:Cancel', function() SY.Cancel(source) end)

-- ── The list board ─────────────────────────────────────────────────────────

local function labelOf(name)
    local v = Core.Shared.Vehicles and Core.Shared.Vehicles[name]
    if v and v.name then return trim((v.brand or '') .. ' ' .. v.name) end
    return name
end

--- The wanted list as labels, for a player standing at a board (nil elsewhere).
function SY.List(src)
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 then return nil end
    local here = GetEntityCoords(ped)
    local at = false
    for _, loc in pairs(Config.Locations) do
        if #(here - loc.list.coords) <= math.max(loc.list.length, loc.list.width) / 2 + 3.0 then at = true end
    end
    if not at then return nil end
    local list = {}
    for i, name in ipairs(wanted) do list[i] = labelOf(name) end
    return list
end

Core.Functions.CreateCallback('vanta-scrapyard:server:List', function(source, cb)
    local list = SY.List(source)
    cb(list)
    if not list or not Config.SendText or GetResourceState('vanta-phone') ~= 'started' then return end
    if lastList[source] and now() - lastList[source] < 60000 then return end -- one text a minute
    lastList[source] = now()
    local P = Core.Functions.GetPlayer(source)
    local phone = P and P.PlayerData.charinfo and P.PlayerData.charinfo.phone
    if phone then
        pcall(function() exports['vanta-phone']:SendText(Lang:t('email.sender'), phone, Lang:t('email.message') .. table.concat(list, ', ')) end)
    end
end)

AddEventHandler('playerDropped', function()
    local src = source
    SY.Cancel(src)
    lastAsk[src], lastScrap[src], lastList[src] = nil, nil, nil
end)
