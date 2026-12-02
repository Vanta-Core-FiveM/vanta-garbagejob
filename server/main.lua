-- vanta-garbagejob server. It owns every route: it checks the job and duty, takes the truck deposit,
-- spawns the truck, picks the stops and bag counts, times each bag, checks where the player and the
-- truck are at every bag, and pays from config. Clients only ask ("start", "grab a bag", "throw it in",
-- "pay me"); they never say where they are, how many bags they did or how much they earned.

Core = exports['vanta-core']:GetCoreObject()
AddEventHandler('Vanta:Server:UpdateObject', function() Core = exports['vanta-core']:GetCoreObject() end)

local runs = {}       -- [src] = the route this player is on (see Garbage.Start)
local started = {}    -- [citizenid] = { ms, ... } route starts, for Config.MaxRoutesPerHour
local lastAsk = {}    -- [src] = { [kind] = ms } rate limits

local Garbage = {}
GarbageJob = Garbage -- for the tests

local HOUR = 3600 * 1000

local function now() return GetGameTimer() end

local function notify(src, key, kind, subs)
    Core.Functions.Notify(src, Lang:t(key, subs), kind or 'primary')
end

local function coordsOf(src)
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 then return nil end
    return GetEntityCoords(ped)
end

local function dist(a, b)
    if not a or not b then return math.huge end
    return #(vector3(a.x, a.y, a.z) - vector3(b.x, b.y, b.z))
end

local function rateLimit(src, kind, ms)
    local t = lastAsk[src] or {}
    lastAsk[src] = t
    if t[kind] and now() - t[kind] < ms then return false end
    t[kind] = now()
    return true
end

--- The player, if they have the garbage job (and are on duty when Config.RequireDuty).
local function worker(src)
    local Player = Core.Functions.GetPlayer(src)
    local job = Player and Player.PlayerData.job
    if not job or job.name ~= Config.Jobname then return nil end
    if Config.RequireDuty and not job.onduty then return nil end
    return Player
end

local function nearPed(src)
    local here = coordsOf(src)
    for _, ped in ipairs(Config.Peds) do
        if dist(here, ped.coords) <= Config.PedDistance then return true end
    end
    return false
end

local function inventory()
    local name = Core.Config.Integrations and Core.Config.Integrations.Inventory or 'vanta-inventory'
    if GetResourceState(name) ~= 'started' then return nil end
    return exports[name], name
end

local function keys(fn, src, plate)
    for _, res in ipairs({ 'vanta-vehiclekeys', 'qb-vehiclekeys' }) do
        if GetResourceState(res) == 'started' then
            pcall(function() exports[res][fn](exports[res], src, plate) end)
            return
        end
    end
end

-- ── The truck ──────────────────────────────────────────────────────────────

local function truck(run)
    if run and run.veh and DoesEntityExist(run.veh) then return run.veh end
    return nil
end

local function freeSpot()
    for _, spot in ipairs(Config.Locations['vehicle'].coords) do
        local free = true
        for _, veh in ipairs(GetAllVehicles()) do
            if dist(GetEntityCoords(veh), spot) < 3.0 then free = false break end
        end
        if free then return spot end
    end
    return nil
end

local function removeTruck(src, run)
    local veh = truck(run)
    if veh then DeleteEntity(veh) end
    if run and run.plate and src then keys('RemoveKeys', src, run.plate) end
end

-- ── Routes ─────────────────────────────────────────────────────────────────

local function pickStops()
    local bins = {}
    for i = 1, #Config.Locations['trashcan'] do bins[i] = i end
    for i = 1, #bins - 1 do -- shuffle, so a route never visits the same bin twice
        local j = math.random(i, #bins)
        bins[i], bins[j] = bins[j], bins[i]
    end
    local count = math.random(Config.MinStops, math.max(Config.MinStops, Config.MaxStops))
    count = math.min(count, #bins)
    local stops = {}
    for i = 1, count do
        local bags = math.random(Config.MinBagsPerStop, Config.MaxBagsPerStop)
        stops[i] = { bin = bins[i], bags = bags, left = bags }
    end
    return stops
end

local function routesThisHour(cid)
    local list, fresh = started[cid] or {}, {}
    for _, at in ipairs(list) do
        if now() - at < HOUR then fresh[#fresh + 1] = at end
    end
    started[cid] = fresh
    return #fresh
end

--- What the client needs to show the current stop.
local function stopInfo(run)
    local stop = run.stops[run.current]
    return { stop = stop.bin, bags = stop.left, number = run.current, total = #run.stops }
end

local function newRoute(run)
    run.stops = pickStops()
    run.current = 1
    run.stopStartedAt = now()
    run.holding = nil
    run.finished = false
end

--- Starts a route at the depot, or a new one in the same truck after finishing one.
--- Returns { netId, plate, stop, bags, number, total } or nil.
function Garbage.Start(src)
    local Player = worker(src)
    if not Player then return notify(src, 'error.job', 'error') end
    if not nearPed(src) or not rateLimit(src, 'start', 3000) then return nil end
    local cid = Player.PlayerData.citizenid
    local run = runs[src]
    if run and not run.finished then return notify(src, 'error.on_route', 'error') end
    if run and not truck(run) then return notify(src, 'error.collect_first', 'error') end
    if routesThisHour(cid) >= Config.MaxRoutesPerHour then return notify(src, 'error.route_limit', 'error') end

    if run then -- keep going in the same truck: no new deposit
        newRoute(run)
    else
        local spot = freeSpot()
        if not spot then return notify(src, 'error.all_occupied', 'error') end
        if not Player.Functions.RemoveMoney('bank', Config.TruckPrice, 'garbage-deposit') then
            return notify(src, 'error.not_enough', 'error', { value = Config.TruckPrice })
        end
        local veh = Core.Functions.SpawnVehicle(src, Config.Vehicle, spot, false)
        if not veh or veh == 0 or not DoesEntityExist(veh) then
            Player.Functions.AddMoney('bank', Config.TruckPrice, 'garbage-deposit-refund')
            return notify(src, 'error.no_truck', 'error')
        end
        local plate = Config.PlatePrefix .. tostring(math.random(1000, 9999))
        SetVehicleNumberPlateText(veh, plate)
        keys('GiveKeys', src, plate) -- keys come from the server, right after the spawn
        run = { cid = cid, veh = veh, plate = plate, netId = NetworkGetNetworkIdFromEntity(veh), deposit = Config.TruckPrice, earned = 0, bags = 0 }
        runs[src] = run
        newRoute(run)
        notify(src, 'info.deposit_paid', 'primary', { value = Config.TruckPrice })
    end
    started[cid] = started[cid] or {}
    table.insert(started[cid], now())

    local info = stopInfo(run)
    info.netId, info.plate = run.netId, run.plate
    return info
end

--- Picks a bag up at the current bin. Returns how long it takes (ms), or nil.
function Garbage.Grab(src)
    local run = runs[src]
    if not run or run.finished or run.holding or not worker(src) then return nil end
    local stop = run.stops[run.current]
    if stop.left <= 0 then return nil end
    local bin = Config.Locations['trashcan'][stop.bin].coords
    if dist(coordsOf(src), bin) > Config.BinDistance + 1.0 then return notify(src, 'error.too_far', 'error') end
    -- the first bag at a stop: the drive from the last stop can't have been instant
    if stop.left == stop.bags and now() - run.stopStartedAt < Config.MinSecondsBetweenStops * 1000 then
        return notify(src, 'error.too_fast', 'error')
    end
    local veh = truck(run)
    if not veh then return notify(src, 'error.no_truck', 'error') end
    if dist(GetEntityCoords(veh), bin) > Config.TruckAtStopDistance then return notify(src, 'error.truck_far', 'error') end
    local duration = math.random(Config.GrabTime[1], Config.GrabTime[2])
    run.holding = { at = now(), duration = duration }
    return duration
end

--- Throws the bag into the truck. Returns the new state of the route; nil to try again (too far away),
--- or false when the bag is lost (no bag, thrown before it was picked up, or no truck).
function Garbage.Throw(src)
    local run = runs[src]
    local holding = run and run.holding
    if not holding or not worker(src) then return false end
    if now() - holding.at < holding.duration - 300 then -- the client skipped the pick-up time
        run.holding = nil
        return false
    end
    local stop = run.stops[run.current]
    local bin = Config.Locations['trashcan'][stop.bin].coords
    local veh = truck(run)
    if not veh then
        run.holding = nil
        notify(src, 'error.no_truck', 'error')
        return false
    end
    if dist(coordsOf(src), GetEntityCoords(veh)) > Config.TruckDistance then return notify(src, 'error.too_far_truck', 'error') end
    if dist(GetEntityCoords(veh), bin) > Config.TruckAtStopDistance then return notify(src, 'error.truck_far', 'error') end

    run.holding = nil
    stop.left = stop.left - 1
    run.bags = run.bags + 1
    run.earned = run.earned + math.random(Config.BagLowerWorth, Config.BagUpperWorth)
    if stop.left > 0 then return { left = stop.left } end

    -- the stop is done
    if Config.GiveCryptoStick and math.random(1, 100) <= Config.CryptoStickChance then
        local inv, name = inventory()
        if inv and inv:AddItem(src, 'cryptostick', 1, false, false, 'vanta-garbagejob:stop') then
            TriggerClientEvent(name .. ':client:ItemBox', src, Core.Shared.Items['cryptostick'], 'add')
            notify(src, 'info.found_crypto')
        end
    end
    if run.current >= #run.stops then
        run.finished = true
        return { left = 0, finished = true }
    end
    run.current = run.current + 1
    run.stopStartedAt = now()
    local info = stopInfo(run)
    info.left = 0
    return info
end

--- Pays the route at the garbage man: the bags, plus the deposit if the route is done and the truck is back.
function Garbage.Paycheck(src)
    if not nearPed(src) or not rateLimit(src, 'pay', 2000) then return false end
    local run = runs[src]
    if not run then notify(src, 'error.never_clocked_on', 'error') return false end
    local Player = Core.Functions.GetPlayer(src)
    if not Player then return false end
    local veh = truck(run)
    local returned = veh and dist(GetEntityCoords(veh), Config.Locations['main'].coords) <= Config.ReturnDistance
    local deposit = 0
    if returned and run.finished then
        deposit = run.deposit
    elseif not returned then
        notify(src, 'error.truck_not_back', 'error')
    else
        local done = run.current - 1
        notify(src, 'error.early_finish', 'error', { completed = done, total = #run.stops })
    end
    removeTruck(src, run)
    runs[src] = nil
    local total = run.earned + deposit
    if total > 0 then Player.Functions.AddMoney('bank', total, 'garbage-payslip') end
    local depositText = deposit > 0 and Lang:t('info.payout_deposit', { value = deposit }) or ''
    notify(src, 'success.pay_slip', 'success', { total = total, deposit = depositText })
    return true
end

function Garbage.Run(src) return runs[src] end

Core.Functions.CreateCallback('vanta-garbagejob:server:StartRoute', function(source, cb)
    cb(Garbage.Start(source))
end)

Core.Functions.CreateCallback('vanta-garbagejob:server:GrabBag', function(source, cb)
    cb(Garbage.Grab(source))
end)

Core.Functions.CreateCallback('vanta-garbagejob:server:ThrowBag', function(source, cb)
    cb(Garbage.Throw(source))
end)

RegisterNetEvent('vanta-garbagejob:server:DropBag', function()
    local run = runs[source]
    if run then run.holding = nil end
end)

Core.Functions.CreateCallback('vanta-garbagejob:server:Paycheck', function(source, cb)
    cb(Garbage.Paycheck(source))
end)

-- The menu asks whether a route is running (to show "request route" or not)
Core.Functions.CreateCallback('vanta-garbagejob:server:Status', function(source, cb)
    local run = runs[source]
    cb(run and { finished = run.finished, netId = run.netId } or nil)
end)

-- ── Cleanup ────────────────────────────────────────────────────────────────

AddEventHandler('playerDropped', function()
    local src = source
    removeTruck(nil, runs[src]) -- the deposit and anything earned are lost with the truck
    runs[src], lastAsk[src] = nil, nil
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    for _, run in pairs(runs) do removeTruck(nil, run) end
end)

Core.Commands.Add('cleargarbroutes', Lang:t('command.clear_routes'), { { name = 'id', help = Lang:t('command.id_help') } }, true, function(source, args)
    local target = tonumber(args[1])
    local run = target and runs[target]
    if run then
        removeTruck(target, run)
        runs[target] = nil
    end
    if source > 0 then notify(source, 'success.clear_routes', 'success', { value = run and 1 or 0 }) end
end, 'admin')
