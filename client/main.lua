-- The garbage job on the client: the depot ped and menu, blips, carrying bags and the prompts.
-- Everything that matters (the route, the bag counts, the truck, the pay) is decided by the server;
-- this file only asks and shows the answer.

local PlayerJob = {}
local route = nil       -- { stop, bags, number, total } from the server
local finished = false  -- the route is done: drive back to the depot
local truck = nil       -- the truck the server spawned for us
local hasBag, busy = false, false
local bagObject = nil
local depotBlip, stopBlip, backBlip = nil, nil, nil
local peds = {}

local function isGarbage()
    return PlayerJob and PlayerJob.name == Config.Jobname and (not Config.RequireDuty or PlayerJob.onduty)
end

-- ── Blips ──────────────────────────────────────────────────────────────────

local function removeBlip(blip) if blip and DoesBlipExist(blip) then RemoveBlip(blip) end end

local function refreshDepotBlip()
    removeBlip(depotBlip)
    depotBlip = nil
    if PlayerJob and PlayerJob.name == Config.Jobname then
        depotBlip = Util.Blip(Config.Locations['main'].coords, 318, 39, Config.Locations['main'].label, false, true)
    end
end

local function clearRoute()
    removeBlip(stopBlip)
    removeBlip(backBlip)
    stopBlip, backBlip = nil, nil
    if Config.UseTarget then
        exports['vanta-target']:RemoveZone('vanta_garbagebin')
        if truck and DoesEntityExist(truck) then exports['vanta-target']:RemoveTargetEntity(truck) end
    end
end

-- ── Carrying a bag ─────────────────────────────────────────────────────────

local function dropBag()
    if bagObject and DoesEntityExist(bagObject) then
        DetachEntity(bagObject, true, false)
        DeleteObject(bagObject)
    end
    bagObject = nil
    hasBag = false
    StopAnimTask(PlayerPedId(), 'missfbi4prepp1', '_bag_walk_garbage_man', 1.0)
end

local function carryBag()
    local ped = PlayerPedId()
    local model = Util.LoadModel('prop_cs_rub_binbag_01')
    if model then
        bagObject = CreateObject(model, 0.0, 0.0, 0.0, true, true, true)
        AttachEntityToEntity(bagObject, ped, GetPedBoneIndex(ped, 57005), 0.12, 0.0, -0.05, 220.0, 120.0, 0.0, true, true, false, true, 1, true)
        SetModelAsNoLongerNeeded(model)
    end
    hasBag = true
    CreateThread(function() -- keep the walk-with-bag animation playing
        while hasBag do
            if not IsEntityPlayingAnim(ped, 'missfbi4prepp1', '_bag_walk_garbage_man', 3) and Util.LoadAnimDict('missfbi4prepp1') then
                TaskPlayAnim(ped, 'missfbi4prepp1', '_bag_walk_garbage_man', 6.0, -6.0, -1, 49, 0, false, false, false)
            end
            Wait(1000)
        end
    end)
end

-- ── The route ──────────────────────────────────────────────────────────────

local grabBag, throwBag

local function showStop(info)
    route = { stop = info.stop, bags = info.bags, number = info.number, total = info.total }
    finished = false
    clearRoute()
    local bin = Config.Locations['trashcan'][route.stop]
    stopBlip = Util.Blip(bin.coords, 1, 27, bin.name, true)
    if Config.UseTarget then
        exports['vanta-target']:AddCircleZone('vanta_garbagebin', vector3(bin.coords.x, bin.coords.y, bin.coords.z), 2.0, { name = 'vanta_garbagebin', useZ = true }, {
            options = { { label = Lang:t('target.grab_garbage'), icon = 'fa-solid fa-trash', action = function() CreateThread(grabBag) end, canInteract = function() return not hasBag and not busy end } },
            distance = 2.0,
        })
        if truck then
            exports['vanta-target']:AddTargetEntity(truck, {
                options = { { label = Lang:t('target.dispose_garbage'), icon = 'fa-solid fa-truck', action = function() CreateThread(throwBag) end, canInteract = function() return hasBag and not busy end } },
                distance = 3.0,
            })
        end
    end
end

local function headBack()
    clearRoute()
    finished = true
    backBlip = Util.Blip(Config.Locations['main'].coords, 1, 3, Config.Locations['vehicle'].label, true)
    if truck and DoesEntityExist(truck) then SetVehicleDoorShut(truck, 5, false) end
end

local function endRoute()
    clearRoute()
    dropBag()
    route, finished, truck = nil, false, nil
end

grabBag = function()
    if hasBag or busy or not route or finished then return end
    busy = true
    local duration = Core.Functions.TriggerCallback('vanta-garbagejob:server:GrabBag')
    if not duration then busy = false return end
    Util.Progress({
        name = 'bag_pickup',
        label = Lang:t('info.picking_bag'),
        duration = duration,
        disableMovement = true,
        disableCarMovement = true,
        anim = { dict = 'anim@amb@clubhouse@tutorial@bkr_tut_ig3@', clip = 'machinic_loop_mechandplayer', flags = 16 },
    }, function()
        busy = false
        carryBag()
    end, function()
        busy = false
        TriggerServerEvent('vanta-garbagejob:server:DropBag')
        Util.Notify(Lang:t('error.cancled'), 'error')
    end)
end

throwBag = function()
    if not hasBag or busy or not truck then return end
    busy = true
    local ped = PlayerPedId()
    if Util.LoadAnimDict('missfbi4prepp1') then
        StopAnimTask(ped, 'missfbi4prepp1', '_bag_walk_garbage_man', 1.0)
        TaskPlayAnim(ped, 'missfbi4prepp1', '_bag_throw_garbage_man', 8.0, 8.0, 1100, 48, 0.0, false, false, false)
    end
    SetEntityHeading(ped, GetEntityHeading(truck))
    Wait(1250)
    local result = Core.Functions.TriggerCallback('vanta-garbagejob:server:ThrowBag')
    busy = false
    if result == nil then return end -- too far from the truck: keep the bag and try again
    dropBag()
    if not result then return end
    if result.finished then
        Util.Notify(Lang:t('info.done_working'))
        headBack()
    elseif result.stop then
        Util.Notify(Lang:t('info.all_bags'))
        SetVehicleDoorShut(truck, 5, false)
        showStop(result)
    else
        route.bags = result.left
        Util.Notify(result.left > 1 and Lang:t('info.bags_left', { value = result.left }) or Lang:t('info.bags_still', { value = result.left }))
    end
end

local function requestRoute()
    local info = Core.Functions.TriggerCallback('vanta-garbagejob:server:StartRoute')
    if not info then return end
    local veh = Util.NetVehicle(info.netId)
    if veh and veh ~= truck then
        truck = veh
        SetVehicleEngineOn(veh, false, true, true)
        SetVehicleFixed(veh)
        Util.Fuel(veh)
    end
    showStop(info)
    Util.Notify(Lang:t('info.started'))
end

local function collectPaycheck()
    if Core.Functions.TriggerCallback('vanta-garbagejob:server:Paycheck') then endRoute() end
end

local function openMenu()
    if not (PlayerJob and PlayerJob.name == Config.Jobname) then return Util.Notify(Lang:t('error.job'), 'error') end
    local status = Core.Functions.TriggerCallback('vanta-garbagejob:server:Status')
    local items, actions = {}, {}
    if not status or status.finished then
        items[#items + 1] = { label = Lang:t('menu.route'), sub = status and Lang:t('menu.request_route') or Lang:t('menu.request_route_deposit', { value = Config.TruckPrice }) }
        actions[#items] = requestRoute
    end
    items[#items + 1] = { label = Lang:t('menu.collect'), sub = Lang:t('menu.return_collect') }
    actions[#items] = collectPaycheck
    Util.OpenMenu(Lang:t('menu.header'), items, function(index)
        if actions[index] then actions[index]() end
    end)
end

-- ── The depot ped ──────────────────────────────────────────────────────────

local nearPed = false

local function spawnPeds()
    if #peds > 0 then return end
    for i, current in ipairs(Config.Peds) do
        local model = Util.LoadModel(current.model)
        if model then
            local ped = CreatePed(0, model, current.coords.x, current.coords.y, current.coords.z, current.coords.w, false, false)
            FreezeEntityPosition(ped, true)
            SetEntityInvincible(ped, true)
            SetBlockingOfNonTemporaryEvents(ped, true)
            SetModelAsNoLongerNeeded(model)
            peds[i] = ped
            if Config.UseTarget then
                exports['vanta-target']:AddTargetEntity(ped, {
                    options = { { label = Lang:t('target.talk'), icon = 'fa-solid fa-recycle', action = function() CreateThread(openMenu) end, job = Config.Jobname } },
                    distance = 2.0,
                })
            else
                local o = current.zoneOptions or { length = 3.0, width = 3.0 }
                Zones.AddBox(current.coords, o.length, o.width, { heading = current.coords.w, minZ = current.coords.z - 2, maxZ = current.coords.z + 2 }, function()
                    if PlayerJob and PlayerJob.name == Config.Jobname then
                        nearPed = true
                        exports['vanta-core']:DrawText(Lang:t('info.talk'), 'left')
                    end
                end, function()
                    if nearPed then exports['vanta-core']:HideText() end
                    nearPed = false
                end)
            end
        end
    end
end

local function deletePeds()
    for _, ped in pairs(peds) do if DoesEntityExist(ped) then DeletePed(ped) end end
    peds = {}
end

-- ── [E] prompts (when not using target) and the truck's back door ──────────

CreateThread(function()
    local shown = nil
    while true do
        local sleep = 500
        local text = nil
        if nearPed then
            sleep = 0
            if IsControlJustReleased(0, 38) then CreateThread(openMenu) end
        end
        if route and not finished and isGarbage() then
            local pos = GetEntityCoords(PlayerPedId())
            local bin = Config.Locations['trashcan'][route.stop].coords
            local toBin = #(pos - vector3(bin.x, bin.y, bin.z))
            if truck and DoesEntityExist(truck) then
                -- open the back of the truck while working a stop
                local open = toBin < 20.0
                if open ~= (GetVehicleDoorAngleRatio(truck, 5) > 0.1) then
                    if open then SetVehicleDoorOpen(truck, 5, false, false) else SetVehicleDoorShut(truck, 5, false) end
                end
            end
            if toBin < 25.0 then sleep = 0 end
            if not Config.UseTarget and not busy then
                if not hasBag and toBin < Config.BinDistance then
                    text = Lang:t('info.grab_garbage')
                    if IsControlJustPressed(0, 38) then CreateThread(grabBag) end
                elseif hasBag and truck and DoesEntityExist(truck) then
                    local back = GetOffsetFromEntityInWorldCoords(truck, 0.0, -4.5, 0.0)
                    if #(pos - back) < 2.0 then
                        text = Lang:t('info.dispose_garbage')
                        if IsControlJustPressed(0, 38) then CreateThread(throwBag) end
                    end
                end
            end
        end
        if text ~= shown and not nearPed then
            if text then exports['vanta-core']:DrawText(text, 'left') else exports['vanta-core']:HideText() end
            shown = text
        end
        Wait(sleep)
    end
end)

-- ── Player and job ─────────────────────────────────────────────────────────

local function refreshJob()
    local data = Core.Functions.GetPlayerData() or {}
    PlayerJob = data.job or {}
    refreshDepotBlip()
end

RegisterNetEvent('Vanta:Client:OnPlayerLoaded', function()
    SetTimeout(1000, function()
        refreshJob()
        spawnPeds()
    end)
end)

RegisterNetEvent('Vanta:Client:OnPlayerUnload', function()
    endRoute()
    PlayerJob = {}
    refreshDepotBlip()
end)

RegisterNetEvent('Vanta:Client:OnJobUpdate', function(job)
    PlayerJob = job or {}
    refreshDepotBlip()
end)

RegisterNetEvent('Vanta:Client:SetDuty', function(duty)
    if PlayerJob then PlayerJob.onduty = duty == true end
end)

RegisterNetEvent('vanta-garbagejob:client:SetWaypointHome', function()
    SetNewWaypoint(Config.Locations['main'].coords.x, Config.Locations['main'].coords.y)
end)

AddEventHandler('onClientResourceStart', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    if Config.UseTarget then while GetResourceState('vanta-target') ~= 'started' do Wait(100) end end -- target points need it running
    if LocalPlayer.state.isLoggedIn then refreshJob() end
    spawnPeds()
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    dropBag()
    deletePeds()
    exports['vanta-core']:HideText()
end)
