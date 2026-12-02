-- Tests for vanta-garbagejob's server, run with stock Lua 5.4 against fake natives and a fake Vanta Core.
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
V.__sub = function(a, b) return setmetatable({ x = a.x - b.x, y = a.y - b.y, z = a.z - b.z }, V) end
V.__add = function(a, b) return setmetatable({ x = a.x + b.x, y = a.y + b.y, z = a.z + b.z }, V) end
V.__len = function(v) return math.sqrt(v.x * v.x + v.y * v.y + v.z * v.z) end
function vector3(x, y, z) return setmetatable({ x = x, y = y, z = z }, V) end
function vector4(x, y, z, w) return setmetatable({ x = x, y = y, z = z, w = w }, V) end
function joaat(s) local h = 0 for i = 1, #s do h = (h * 31 + s:lower():byte(i)) % 4294967296 end return h end
local now = 0
function GetGameTimer() return now end
function CreateThread() end
function SetTimeout(_, fn) fn() end
function GetConvar(_, d) return d end
function GetCurrentResourceName() return 'vanta-garbagejob' end
local rolls = {}
math.random = function(a, b)
    if a and b then return table.remove(rolls, 1) or a end -- ranges: the minimum unless told otherwise
    return 0.0
end

local ents, nextEnt = {}, 500
function DoesEntityExist(e) return ents[e] ~= nil end
function GetEntityCoords(e) return ents[e].coords end
function DeleteEntity(e) ents[e] = nil end
function GetAllVehicles() local l = {} for id, e in pairs(ents) do if e.type == 2 then l[#l + 1] = id end end return l end
function SetVehicleNumberPlateText(e, p) ents[e].plate = p end
function NetworkGetNetworkIdFromEntity(e) return e + 10000 end

local online = {}
function GetPlayerPed(id) id = tonumber(id) return online[id] and (1000 + id) or 0 end

local sent, events = {}, {}
function TriggerClientEvent(name, target, ...) sent[#sent + 1] = { name = name, target = target, args = { ... } } end
local net, handlers = {}, {}
function RegisterNetEvent(name, fn) net[name] = fn end
function AddEventHandler(name, fn) handlers[name] = fn end
local started = { ['vanta-inventory'] = true, ['vanta-vehiclekeys'] = true }
function GetResourceState(name) return started[name] and 'started' or 'missing' end

-- ── fake core, inventory and keys ──
local players, callbacks, commands, notes = {}, {}, {}, {}
local items, keyring = {}, {}
local inventory = {
    AddItem = function(_, src, name, n) items[src][name] = (items[src][name] or 0) + n return true end,
}
local vehiclekeys = {
    GiveKeys = function(_, src, plate) keyring[src] = keyring[src] or {} keyring[src][plate] = true end,
    RemoveKeys = function(_, src, plate) if keyring[src] then keyring[src][plate] = nil end end,
}
local Core = {
    Functions = {}, Commands = {}, Config = { Integrations = { Inventory = 'vanta-inventory' } },
    Shared = { Items = setmetatable({}, { __index = function(_, k) return { name = k } end }) },
}
function Core.Functions.GetPlayer(id) return players[id] end
function Core.Functions.Notify(id, text, kind) notes[#notes + 1] = { id = id, text = text, kind = kind } end
function Core.Functions.CreateCallback(name, fn) callbacks[name] = fn end
local spawnFails = false
function Core.Functions.SpawnVehicle(src, model, coords)
    if spawnFails then return 0 end
    nextEnt = nextEnt + 1
    ents[nextEnt] = { type = 2, model = model, coords = vector3(coords.x, coords.y, coords.z), owner = src }
    return nextEnt
end
function Core.Commands.Add(name, _, _, _, fn, perm) commands[name] = { fn = fn, perm = perm } end
exports = setmetatable({}, {
    __call = function(_, name, fn) _G['export_' .. name] = fn end,
    __index = function(_, name)
        if name == 'vanta-core' then return { GetCoreObject = function() return Core end } end
        if name == 'vanta-inventory' then return inventory end
        if name == 'vanta-vehiclekeys' then return vehiclekeys end
    end,
})

local function join(id, pos, job, bank)
    online[id] = true
    local p = { PlayerData = { source = id, citizenid = 'C' .. id, job = job or { name = 'garbage', onduty = true }, money = { bank = bank or 1000 } }, Functions = {} }
    function p.Functions.RemoveMoney(kind, n)
        if p.PlayerData.money[kind] < n then return false end
        p.PlayerData.money[kind] = p.PlayerData.money[kind] - n
        return true
    end
    function p.Functions.AddMoney(kind, n) p.PlayerData.money[kind] = p.PlayerData.money[kind] + n return true end
    players[id] = p
    ents[1000 + id] = { type = 1, coords = pos }
    items[id] = {}
    return p
end

local function call(src, name, ...)
    local r = 'no answer'
    callbacks['vanta-garbagejob:server:' .. name](src, function(v) r = v end, ...)
    return r
end
local function from(src, name, ...) _G.source = src net[name](...) _G.source = nil end
local function at(id, pos) ents[1000 + id].coords = pos end
local function lastNote(id) for i = #notes, 1, -1 do if notes[i].id == id then return notes[i].text end end end

loadFile('../vanta-core/shared/locale.lua')
loadFile('locales/en.lua')
loadFile('config.lua')
loadFile('server/main.lua')
local G = GarbageJob

local pedPos = vector3(Config.Peds[1].coords.x, Config.Peds[1].coords.y, Config.Peds[1].coords.z)
local function binPos(run) local c = Config.Locations['trashcan'][run.stops[run.current].bin].coords return vector3(c.x, c.y, c.z) end

local A = join(1, pedPos)
local civ = join(2, pedPos, { name = 'unemployed', onduty = true })
local offduty = join(3, pedPos, { name = 'garbage', onduty = false })
local broke = join(4, pedPos, nil, 10)

-- ── the old holes: no job check, client-sent position, free deposit ──
check('only the garbage job can start a route (qb had no job check)', call(2, 'StartRoute') == nil and G.Run(2) == nil)
check('and only on duty', call(3, 'StartRoute') == nil and G.Run(3) == nil)
check('the deposit is taken on the server (qb trusted a separate client event)', call(4, 'StartRoute') == nil and broke.PlayerData.money.bank == 10 and G.Run(4) == nil)
at(1, vector3(500, 500, 0))
check('routes start only at the depot', call(1, 'StartRoute') == nil)
at(1, pedPos)
now = now + 5000

-- ── starting a route ──
local info = call(1, 'StartRoute')
local run = G.Run(1)
check('a route starts at the depot', type(info) == 'table' and run ~= nil)
check('the deposit is paid', A.PlayerData.money.bank == 1000 - Config.TruckPrice)
check('the server spawned the truck', run and ents[run.veh] and ents[run.veh].model == Config.Vehicle)
check('and gave the keys from the server', keyring[1] and keyring[1][run.plate])
check('the server picked the stops', #run.stops >= Config.MinStops and #run.stops <= Config.MaxStops and info.total == #run.stops)
local seen, dup = {}, false
for _, s in ipairs(run.stops) do if seen[s.bin] then dup = true end seen[s.bin] = true end
check('no bin twice in a route', not dup)
now = now + 5000
check('no second route while one is running', call(1, 'StartRoute') == nil and lastNote(1) == Lang:t('error.on_route'))

-- ── grabbing and throwing bags ──
local truck = ents[run.veh]
check('no bag from the depot (qb took the position from the client)', call(1, 'GrabBag') == nil)
at(1, binPos(run))
check('the drive to the first stop can\'t be instant', call(1, 'GrabBag') == nil and lastNote(1) == Lang:t('error.too_fast'))
now = now + Config.MinSecondsBetweenStops * 1000
check('the truck must be at the stop', call(1, 'GrabBag') == nil and lastNote(1) == Lang:t('error.truck_far'))
truck.coords = binPos(run) - vector3(0, 3, 0)
at(1, pedPos)
check('the player must really be at the bin (qb took the position from the client)', call(1, 'GrabBag') == nil and lastNote(1) == Lang:t('error.too_far'))
at(1, binPos(run))
local d = call(1, 'GrabBag')
check('grabbing a bag takes server time', d == Config.GrabTime[1])
check('one bag at a time', call(1, 'GrabBag') == nil)
check('throwing it in before it\'s picked up loses the bag', call(1, 'ThrowBag') == false and run.holding == nil and run.bags == 0)
d = call(1, 'GrabBag')
now = now + d
at(1, binPos(run) + vector3(0, 20, 0))
check('too far from the truck: keep the bag and try again', call(1, 'ThrowBag') == nil and run.holding ~= nil)
at(1, binPos(run) - vector3(0, 4, 0))
local r = call(1, 'ThrowBag')
check('a bag goes in the truck', type(r) == 'table' and run.bags == 1)
check('and is paid from config (server roll)', run.earned == Config.BagLowerWorth)
check('the bag count is the server\'s', r.left == run.stops[1].bags - 1)
check('a bag can\'t be thrown twice', call(1, 'ThrowBag') == false and run.bags == 1)

local function finishStop()
    local stop = run.stops[run.current]
    local result
    while stop.left > 0 do
        at(1, binPos(run))
        local t = call(1, 'GrabBag')
        if not t then return nil end
        now = now + t
        at(1, binPos(run) - vector3(0, 4, 0))
        result = call(1, 'ThrowBag')
    end
    return result
end

rolls = {}
local first = run.current
r = finishStop()
check('finishing a stop moves to the next one', r and r.stop == run.stops[2].bin and run.current == first + 1)
check('the cryptostick roll is the server\'s (one per finished stop at most)', (items[1].cryptostick or 0) <= 1)
-- move to the next stop: the truck has to come too
check('the next stop is refused without driving there', call(1, 'GrabBag') == nil)
now = now + Config.MinSecondsBetweenStops * 1000
truck.coords = binPos(run) - vector3(0, 3, 0)
for _ = run.current, #run.stops do
    now = now + Config.MinSecondsBetweenStops * 1000
    truck.coords = binPos(run) - vector3(0, 3, 0)
    r = finishStop()
end
check('the last stop finishes the route', r and r.finished == true and run.finished)
local total = 0
for _, s in ipairs(run.stops) do total = total + s.bags end
check('every bag of every stop was paid, the last stop too (qb skipped it)', run.bags == total and run.earned == total * Config.BagLowerWorth)

-- ── paycheck ──
at(1, vector3(0, 0, 0))
call(1, 'Paycheck')
check('paid only at the depot', G.Run(1) ~= nil)
at(1, pedPos)
local before = A.PlayerData.money.bank
local earned = run.earned
truck.coords = vector3(Config.Locations['main'].coords.x, Config.Locations['main'].coords.y, Config.Locations['main'].coords.z)
now = now + 5000
check('the paycheck', call(1, 'Paycheck') == true)
check('pays the bags and refunds the deposit for a returned truck', A.PlayerData.money.bank == before + earned + Config.TruckPrice)
check('the truck is removed and the keys taken back', ents[run.veh] == nil and not keyring[1][run.plate])
now = now + 5000
check('no second paycheck', call(1, 'Paycheck') == false and A.PlayerData.money.bank == before + earned + Config.TruckPrice)

-- ── a truck that never comes back ──
now = now + 5000
info = call(1, 'StartRoute')
run = G.Run(1)
before = A.PlayerData.money.bank
ents[run.veh].coords = vector3(2000, 0, 0)
now = now + 5000
call(1, 'Paycheck')
check('no deposit back for a truck left elsewhere', A.PlayerData.money.bank == before and lastNote(1) ~= nil)

-- ── limits ──
for _ = 1, Config.MaxRoutesPerHour do
    now = now + 5000
    if call(1, 'StartRoute') then
        now = now + 5000
        call(1, 'Paycheck')
    end
end
check('routes per hour are limited', G.Run(1) == nil and lastNote(1) == Lang:t('error.route_limit'))
now = now + 3600 * 1000
check('and allowed again an hour later', call(1, 'StartRoute') ~= nil)

-- ── failed spawn refunds ──
local B = join(5, pedPos)
spawnFails = true
check('a truck that fails to spawn refunds the deposit', call(5, 'StartRoute') == nil and B.PlayerData.money.bank == 1000)
spawnFails = false

-- ── all spots taken ──
local C = join(6, pedPos)
for i, spot in ipairs(Config.Locations['vehicle'].coords) do ents[900 + i] = { type = 2, coords = vector3(spot.x, spot.y, spot.z) } end
check('no truck when every spot is taken (and no deposit)', call(6, 'StartRoute') == nil and C.PlayerData.money.bank == 1000)

-- ── leaving ──
run = G.Run(1)
local veh = run.veh
_G.source = 1
handlers['playerDropped']()
_G.source = nil
check('leaving removes the truck and the route', ents[veh] == nil and G.Run(1) == nil)

-- ── admin command ──
check('/cleargarbroutes is admin only', commands.cleargarbroutes.perm == 'admin')
for i = 1, #Config.Locations['vehicle'].coords do ents[900 + i] = nil end
now = now + 5000
call(6, 'StartRoute')
veh = G.Run(6).veh
commands.cleargarbroutes.fn(0, { '6' })
check('/cleargarbroutes clears a route and its truck', G.Run(6) == nil and ents[veh] == nil)

-- ── every text key exists ──
for _, file in ipairs({ 'server/main.lua', 'client/main.lua', 'lib/client.lua' }) do
    local f = assert(io.open(file, 'rb'))
    local src = f:read('a')
    f:close()
    for key in src:gmatch("Lang:t%('([%w_%.]+)'") do
        check('English has ' .. key, Lang:t(key) ~= key)
    end
    for key in src:gmatch("notify%(src, '([%w_%.]+)'") do
        check('English has ' .. key, Lang:t(key) ~= key)
    end
end

realPrint(('%d passed, %d failed'):format(passes, failures))
os.exit(failures == 0 and 0 or 1)
