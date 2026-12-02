-- Tests for vanta-scrapyard's server, run with stock Lua 5.4 against fake natives and a fake Vanta Core.
-- Usage (from the repo root): lua tools/test_server.lua
local failures, passes = 0, 0
local realPrint = print
local function check(name, cond, detail)
    if cond then passes = passes + 1 else
        failures = failures + 1
        realPrint('FAIL ' .. name .. (detail ~= nil and (': ' .. tostring(detail)) or ''))
    end
end
print = function() end

local function loadFile(path)
    local f = assert(io.open(path, 'rb'))
    local src = f:read('a'):gsub('`([^`\n]*)`', "joaat('%1')"):gsub('([%w_%.%[%]\'"]+)%s*([%+%-%*/])=%s*', '%1 = %1 %2 ')
    f:close()
    assert(load(src, '@' .. path, 't', _G))()
end

-- ── natives ──
local V = {}
V.__index = V
V.__sub = function(a, b) return setmetatable({ x = a.x - b.x, y = a.y - b.y, z = a.z - b.z }, V) end
V.__add = function(a, b) return setmetatable({ x = a.x + b.x, y = a.y + b.y, z = a.z + b.z }, V) end
V.__len = function(v) return math.sqrt(v.x * v.x + v.y * v.y + v.z * v.z) end
function vector3(x, y, z) return setmetatable({ x = x, y = y, z = z }, V) end
function joaat(s) local h = 0 for i = 1, #s do h = (h * 31 + s:lower():byte(i)) % 4294967296 end return h end
local now = 100000
function GetGameTimer() return now end
local threads = {}
function CreateThread(fn) threads[#threads + 1] = fn end
function Wait() error('wait') end -- the list thread runs one pass, then stops here
function GetConvar(_, d) return d end
local rolls = {}
local realRandom = math.random
math.random = function(a, b)
    local r = table.remove(rolls, 1)
    if a and b then return r or a end
    return r or 0.5
end

local ents = {}
function DoesEntityExist(e) return ents[e] ~= nil end
function GetEntityCoords(e) return ents[e].coords end
function GetEntityModel(e) return ents[e].model end
function GetVehicleNumberPlateText(e) return ents[e].plate end
function GetPedInVehicleSeat(v, seat) return ents[v].seats[seat] or 0 end
function GetVehiclePedIsIn(ped) for id, e in pairs(ents) do if e.seats then for _, p in pairs(e.seats) do if p == ped then return id end end end end return 0 end
function NetworkGetNetworkIdFromEntity(e) return e end
function NetworkGetEntityFromNetworkId(n) return ents[n] and n or 0 end
function DeleteEntity(e) ents[e] = nil end
function GetPlayerPed(id) id = tonumber(id) return ents[1000 + id] and (1000 + id) or 0 end
local resources = { ['vanta-phone'] = 'started' }
function GetResourceState(name) return resources[name] or 'missing' end
function TriggerClientEvent() end
local net, handlers = {}, {}
function RegisterNetEvent(name, fn) net[name] = fn end
function AddEventHandler(name, fn) handlers[name] = fn end

local owned = { ['OWNED 1'] = true, OWNED2 = true }
local queries = 0
MySQL = { scalar = { await = function(_, p) queries = queries + 1 return (owned[p[1]] or owned[p[2]]) and 1 or nil end } }

-- ── fake core and inventory ──
local players, callbacks, notes, given, texts = {}, {}, {}, {}, {}
local inventory = { AddItem = function(_, src, item, amount) given[#given + 1] = { src = src, item = item, amount = amount } return true end }
local Core = {
    Functions = {}, Config = { Integrations = { Inventory = 'vanta-inventory' } },
    Shared = { Items = setmetatable({}, { __index = function(_, k) return { name = k } end }),
        Vehicles = { panto = { brand = 'Benefactor', name = 'Panto' } } },
}
function Core.Functions.GetPlayer(id) return players[id] end
function Core.Functions.Notify(id, text, kind) notes[#notes + 1] = { id = id, text = text, kind = kind } end
function Core.Functions.CreateCallback(name, fn) callbacks[name] = fn end
exports = setmetatable({}, {
    __index = function(_, name)
        if name == 'vanta-core' then return { GetCoreObject = function() return Core end } end
        if name == 'vanta-inventory' then return inventory end
        if name == 'vanta-phone' then return { SendText = function(_, from, to, text) texts[#texts + 1] = { from = from, to = to, text = text } end } end
    end,
})

local yard = Config and nil
local function join(id, pos)
    ents[1000 + id] = { coords = pos }
    players[id] = { PlayerData = { citizenid = 'C' .. id, charinfo = { phone = '555' .. id } } }
end
local function car(id, model, plate, pos, driver)
    ents[id] = { model = joaat(model), plate = plate, coords = pos, seats = { [-1] = driver and (1000 + driver) or nil } }
    if driver then ents[1000 + driver].coords = pos end
    return ents[id]
end
local function lastNote(id) for i = #notes, 1, -1 do if notes[i].id == id then return notes[i] end end end
local function start(src) local r callbacks['vanta-scrapyard:server:Start'](src, function(v) r = v end) return r end
local function from(src, name, ...) _G.source = src net[name](...) _G.source = nil end
local function paid(src) local n = 0 for _, g in ipairs(given) do if g.src == src then n = n + 1 end end return n end

loadFile('../vanta-core/shared/locale.lua')
loadFile('locales/en.lua')
loadFile('config.lua')
loadFile('server/main.lua')
local SY = Scrapyard
pcall(threads[1]) -- the first list
yard = Config.Locations[1].deliver.coords

-- ── the wanted list ──
local list = SY.Wanted()
check('the server picks the wanted list', #list == Config.VehicleCount)
local seen, dupes = {}, false
for _, n in ipairs(list) do if seen[n] then dupes = true end seen[n] = true end
check('without duplicates (qb\'s list had holes and could repeat)', not dupes)
-- put known models on the list for the tests
SY.NewList()
local l = SY.Wanted()
for i = #l, 1, -1 do table.remove(l, i) end
l[1], l[2], l[3] = 'sultan', 'panto', 'zion'

join(1, yard)
join(2, yard + vector3(1, 0, 0))
join(3, vector3(0, 0, 0))

-- ── the old holes ──
from(1, 'vanta-scrapyard:server:Finish')
check('a finish without a start pays nothing (qb paid for a list index the client named)', #given == 0)
local mine = car(10, 'sultan', 'OWNED 1', yard, 1)
check('a player\'s own car can\'t be scrapped (qb only asked the server whether a plate the client sent was owned)', start(1) == nil and lastNote(1).text == Lang:t('error.smash_own'))
ents[10] = nil
now = now + 2000
local far = car(11, 'sultan', 'NPC 1', vector3(0, 0, 0), 3)
check('a car outside the yard is refused', start(3) == nil)
now = now + 2000
local wrong = car(12, 'adder', 'NPC 2', yard, 1)
check('a model that isn\'t wanted is refused', start(1) == nil and lastNote(1).text == Lang:t('error.cannot_scrap'))
ents[12] = nil
now = now + 2000
local npc = car(13, 'sultan', 'NPC 3', yard, nil)
ents[13].seats[0] = 1001
ents[1001].coords = yard
check('a passenger can\'t scrap it', start(1) == nil and lastNote(1).text == Lang:t('error.not_driver'))
ents[13].seats[0] = nil
now = now + 2000
check('on foot: nothing to scrap', start(1) == nil and lastNote(1).text == Lang:t('error.not_in_vehicle'))

-- ── scrapping ──
ents[13].seats[-1] = 1001
now = now + 2000
local d = start(1)
check('the server picks the time', d == Config.ScrapTime[1])
check('the owner check runs on the server', queries >= 2)
now = now + 5000
from(1, 'vanta-scrapyard:server:Finish')
check('finishing early pays nothing and keeps the car', #given == 0 and ents[13] ~= nil)
now = now + 2000
start(1)
now = now + Config.ScrapTime[1]
ents[13].plate = 'SWAPPED'
from(1, 'vanta-scrapyard:server:Finish')
check('a different car at the end pays nothing', #given == 0)
ents[13].plate = 'NPC 3'
now = now + 2000
start(1)
now = now + Config.ScrapTime[1]
ents[13].coords = vector3(0, 0, 0)
ents[1001].coords = vector3(0, 0, 0)
from(1, 'vanta-scrapyard:server:Finish')
check('a car driven out of the yard pays nothing', #given == 0)
ents[13].coords = yard
ents[1001].coords = yard
now = now + 2000
start(1)
now = now + Config.ScrapTime[1]
rolls = { 3, 2, 30, 5, 40, 1, 25, 0.01, 15 } -- 3 rolls (item, amount) x3, the bonus chance and amount
from(1, 'vanta-scrapyard:server:Finish')
check('the car is deleted by the server', ents[13] == nil)
check('materials from config (3 rolls + the bonus)', paid(1) == 4 and given[1].item == Config.Rewards.Items[2] and given[1].amount == 30 and given[4].item == 'rubber' and given[4].amount == 15)
check('the model comes off the list', SY.WantedIndex(joaat('sultan')) == nil and #SY.Wanted() == 2)
now = now + 2000
car(14, 'panto', 'NPC 4', yard, 1)
check('one car a minute per player', start(1) == nil and lastNote(1).text == Lang:t('error.too_soon'))
now = now + Config.ScrapCooldown * 1000
local before = #given
car(15, 'sultan', 'NPC 5', yard + vector3(1, 0, 0), 2)
check('a model already scrapped from the list is refused', start(2) == nil)
ents[15] = nil
now = now + 2000
d = start(1)
check('the next car is fine after the cooldown', d ~= nil)
now = now + 1000
ents[1002].coords = yard
ents[14].seats[0] = 1002
check('someone else can\'t scrap a car being scrapped', (function() ents[14].seats[-1], ents[14].seats[0] = 1002, 1001 local r = start(2) ents[14].seats[-1], ents[14].seats[0] = 1001, nil return r == nil end)())
SY.Cancel(1)
now = now + 2000
check('cancelling frees it', start(1) ~= nil)
_G.source = 1 handlers.playerDropped() _G.source = nil
check('leaving drops the job', #given == before)

Config.AllowOwned = true
now = now + 2000
car(16, 'zion', 'OWNED2', yard + vector3(0, 1, 0), 2)
check('with Config.AllowOwned, owned cars are fine', start(2) ~= nil)
Config.AllowOwned = false

-- ── the list board ──
local got
callbacks['vanta-scrapyard:server:List'](3, function(v) got = v end)
check('the list is only given at the board', got == nil)
ents[1003].coords = Config.Locations[1].list.coords
callbacks['vanta-scrapyard:server:List'](3, function(v) got = v end)
check('with readable names', got and got[1] == 'Benefactor Panto' and got[2] == 'zion')
check('and texted through vanta-phone', texts[1] and texts[1].to == '5553')
callbacks['vanta-scrapyard:server:List'](3, function(v) got = v end)
check('one text a minute', #texts == 1)

-- ── every text key exists ──
for _, file in ipairs({ 'server/main.lua', 'client/main.lua' }) do
    local f = assert(io.open(file, 'rb'))
    local src = f:read('a')
    f:close()
    for key in src:gmatch("Lang:t%('([%w_%.]+)'") do
        if key:sub(-1) ~= '.' then check('English has ' .. key, Lang:t(key) ~= key) end
    end
    for key in src:gmatch("'(error%.[%w_]+)'") do check('English has ' .. key, Lang:t(key) ~= key) end
end

realPrint(('%d passed, %d failed'):format(passes, failures))
os.exit(failures == 0 and 0 or 1)
