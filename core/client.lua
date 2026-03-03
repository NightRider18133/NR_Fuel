local isFueling = false
local holdingNozzle = false
local nozzleVehicle = nil
local nozzleProp = nil
local fuelRope = nil
local targetPump = nil
local pendingFuelAmount = nil
local awaitingReturn = false
local fuelingCompleted = false
local StartFuelingProcess

function GetFuel(vehicle)
    if not DoesEntityExist(vehicle) then return 0 end
    return Entity(vehicle).state.fuel or GetVehicleFuelLevel(vehicle) or 65.0
end

function SetFuel(vehicle, fuel)
    if not DoesEntityExist(vehicle) then return end
    fuel = math.min(fuel, Config.MaxFuel)
    fuel = math.max(fuel, 0)
    Entity(vehicle).state.fuel = fuel
    SetVehicleFuelLevel(vehicle, fuel)
end

local vehiclesFueled = {}

CreateThread(function()
    while true do
        Wait(2000)
        local ped = PlayerPedId()
        local vehicle = GetVehiclePedIsIn(ped, false)
        if vehicle ~= 0 and GetPedInVehicleSeat(vehicle, -1) == ped then
            if not vehiclesFueled[vehicle] then
                local currentFuel = Entity(vehicle).state.fuel
                if not currentFuel or currentFuel == 0 then
                    local randomFuel = math.random(25, 75)
                    SetFuel(vehicle, randomFuel)
                end
                vehiclesFueled[vehicle] = true
            end
        end
    end
end)

CreateThread(function()
    while true do
        Wait(60000)
        for veh, _ in pairs(vehiclesFueled) do
            if not DoesEntityExist(veh) then
                vehiclesFueled[veh] = nil
            end
        end
    end
end)

local closestStationBlip = nil
local currentClosestStation = nil

CreateThread(function()
    Wait(5000)
    while true do
        Wait(5000)
        local playerPed = PlayerPedId()
        if not DoesEntityExist(playerPed) then
            Wait(1000)
            goto continue
        end
        local playerCoords = GetEntityCoords(playerPed)
        local closestDistance = math.huge
        local closestStation = nil
        for i, coords in ipairs(Config.GasStations) do
            local distance = #(playerCoords - coords)
            if distance < closestDistance then
                closestDistance = distance
                closestStation = i
            end
        end
        if closestStation ~= currentClosestStation then
            if closestStationBlip and DoesBlipExist(closestStationBlip) then
                RemoveBlip(closestStationBlip)
                closestStationBlip = nil
            end
            if closestStation then
                local coords = Config.GasStations[closestStation]
                closestStationBlip = AddBlipForCoord(coords.x, coords.y, coords.z)
                SetBlipSprite(closestStationBlip, 361)
                SetBlipDisplay(closestStationBlip, 4)
                SetBlipScale(closestStationBlip, 0.7)
                SetBlipColour(closestStationBlip, 6)
                SetBlipAsShortRange(closestStationBlip, true)
                BeginTextCommandSetBlipName("STRING")
                AddTextComponentString("Gas Station")
                EndTextCommandSetBlipName(closestStationBlip)
            end
            currentClosestStation = closestStation
        end
        ::continue::
    end
end)

CreateThread(function()
    Wait(2000)
    for _, model in ipairs(Config.FuelProps) do
        AddTargetModel(model, {
            {
                name = 'fuel_pump',
                icon = 'fas fa-gas-pump',
                label = 'Gas Station',
                canInteract = function(entity, distance, coords, name)
                    return not isFueling
                end,
                onSelect = function(data)
                    OpenFuelMenu(data.entity)
                end
            },
            {
                name = 'return_nozzle',
                icon = 'fas fa-hand-holding',
                label = 'Return Nozzle',
                canInteract = function(entity, distance, coords, name)
                    return holdingNozzle
                end,
                onSelect = function(data)
                    ReturnNozzleToPump()
                end
            }
        })
    end
end)

CreateThread(function()
    Wait(2000)
    AddGlobalVehicleTarget({
        {
            name = 'refuel_with_jerrycan',
            icon = 'fas fa-gas-pump',
            label = 'Refuel with Jerry Can',
            canInteract = function(entity, distance, coords, name)
                local ped = PlayerPedId()
                local weapon = GetSelectedPedWeapon(ped)
                return weapon == GetHashKey('WEAPON_PETROLCAN') and not isFueling
            end,
            onSelect = function(data)
                RefuelWithJerryCan(data.entity)
            end
        },
        {
            name = 'insert_nozzle',
            icon = 'fas fa-gas-pump',
            label = 'Insert Nozzle',
            canInteract = function(entity, distance, coords, name)
                return holdingNozzle and not awaitingReturn and entity == nozzleVehicle
            end,
            onSelect = function(data)
                InsertNozzleAndFuel(data.entity)
            end
        },
        {
            name = 'remove_nozzle',
            icon = 'fas fa-hand-holding',
            label = 'Remove Nozzle',
            canInteract = function(entity, distance, coords, name)
                return awaitingReturn and not holdingNozzle and entity == nozzleVehicle
            end,
            onSelect = function(data)
                RemoveNozzleFromVehicle(data.entity)
            end
        }
    })
end)

function GetJerryCanData()
    return InvSearchItem('WEAPON_PETROLCAN')
end

function OpenFuelMenu(pumpEntity)
    local vehicle = GetVehiclePedIsIn(PlayerPedId(), true)
    local jerryCanCost = math.ceil(Config.JerryCanCapacity * Config.FuelPrice)

    targetPump = pumpEntity

    -- Only count the vehicle if it's actually near the pump
    if vehicle ~= 0 then
        local vehCoords = GetEntityCoords(vehicle)
        local pumpCoords = GetEntityCoords(pumpEntity)
        if #(vehCoords - pumpCoords) > Config.MaxNozzleDistance then
            vehicle = 0
        end
    end

    if vehicle == 0 then
        local menuOptions = {
            {
                title = 'Buy Jerry Can (Cash)',
                description = 'Cost: $' .. jerryCanCost .. ' (Includes ' .. Config.JerryCanCapacity .. 'L fuel)',
                icon = 'gas-pump',
                onSelect = function()
                    TriggerServerEvent('ox_fuel:purchaseJerryCan', 'cash')
                end
            },
            {
                title = 'Buy Jerry Can (Bank)',
                description = 'Cost: $' .. jerryCanCost .. ' (Includes ' .. Config.JerryCanCapacity .. 'L fuel)',
                icon = 'gas-pump',
                onSelect = function()
                    TriggerServerEvent('ox_fuel:purchaseJerryCan', 'bank')
                end
            }
        }

        lib.registerContext({
            id = 'fuel_menu',
            title = 'Gas Station',
            options = menuOptions
        })
        lib.showContext('fuel_menu')
        return
    end

    local currentFuelLevel = GetFuel(vehicle)
    local fuelNeeded = Config.MaxFuel - currentFuelLevel
    local totalCost = math.ceil(fuelNeeded * Config.FuelPrice)

    nozzleVehicle = vehicle

    lib.callback('ox_fuel:checkFreeFuel', false, function(hasFreeFuel)
        if hasFreeFuel and fuelNeeded > 0 then
            lib.notify({ title = 'Free Fuel', description = 'Courtesy of the state', type = 'success' })
            CreateThread(function() StartFuelingProcess(fuelNeeded) end)
        else
            local menuOptions = {}

            menuOptions[#menuOptions + 1] = {
                title = 'Pay with Cash',
                description = fuelNeeded > 0 and ('Cost: $' .. totalCost .. ' (' .. math.ceil(fuelNeeded) .. 'L)') or 'Vehicle is full',
                icon = 'dollar-sign',
                onSelect = function()
                    if fuelNeeded <= 0 then
                        lib.notify({ title = 'Fuel', description = 'Your vehicle is already full', type = 'info' })
                        return
                    end
                    lib.callback('ox_fuel:purchaseFuel', false, function(success, amount)
                        if success then
                            CreateThread(function() StartFuelingProcess(amount) end)
                        end
                    end, 'cash', fuelNeeded)
                end
            }
            menuOptions[#menuOptions + 1] = {
                title = 'Pay with Bank',
                description = fuelNeeded > 0 and ('Cost: $' .. totalCost .. ' (' .. math.ceil(fuelNeeded) .. 'L)') or 'Vehicle is full',
                icon = 'credit-card',
                onSelect = function()
                    if fuelNeeded <= 0 then
                        lib.notify({ title = 'Fuel', description = 'Your vehicle is already full', type = 'info' })
                        return
                    end
                    lib.callback('ox_fuel:purchaseFuel', false, function(success, amount)
                        if success then
                            CreateThread(function() StartFuelingProcess(amount) end)
                        end
                    end, 'bank', fuelNeeded)
                end
            }

            menuOptions[#menuOptions + 1] = {
                title = 'Buy Jerry Can (Cash)',
                description = 'Cost: $' .. jerryCanCost .. ' (Includes ' .. Config.JerryCanCapacity .. 'L fuel)',
                icon = 'gas-pump',
                onSelect = function()
                    TriggerServerEvent('ox_fuel:purchaseJerryCan', 'cash')
                end
            }
            menuOptions[#menuOptions + 1] = {
                title = 'Buy Jerry Can (Bank)',
                description = 'Cost: $' .. jerryCanCost .. ' (Includes ' .. Config.JerryCanCapacity .. 'L fuel)',
                icon = 'gas-pump',
                onSelect = function()
                    TriggerServerEvent('ox_fuel:purchaseJerryCan', 'bank')
                end
            }

            lib.registerContext({
                id = 'fuel_menu',
                title = 'Gas Station',
                options = menuOptions
            })
            lib.showContext('fuel_menu')
        end
    end)
end

function SpawnNozzle(ped, pumpEntity)
    local model = Config.NozzleProp
    RequestModel(model)
    while not HasModelLoaded(model) do Wait(10) end

    nozzleProp = CreateObject(model, 1.0, 1.0, 1.0, true, true, false)
    local leftHand = GetPedBoneIndex(ped, 18905)
    AttachEntityToEntity(nozzleProp, ped, leftHand,
        0.13, 0.04, 0.01,
        -42.0, -115.0, -63.42,
        false, true, false, true, 0, true)

    RopeLoadTextures()
    while not RopeAreTexturesLoaded() do
        Wait(0)
        RopeLoadTextures()
    end

    local pumpCoords = GetEntityCoords(pumpEntity)

    fuelRope = AddRope(
        pumpCoords.x, pumpCoords.y, pumpCoords.z + 2.0,
        0.0, 0.0, 0.0,
        3.0, Config.RopeType, 8.0, 0.0, 1.0,
        false, false, false, 1.0, true, 0
    )

    ActivatePhysics(fuelRope)
    Wait(100)

    local nozzlePos = GetOffsetFromEntityInWorldCoords(nozzleProp, 0.0, -0.033, -0.195)
    AttachEntitiesToRope(fuelRope, pumpEntity, nozzleProp,
        pumpCoords.x, pumpCoords.y, pumpCoords.z + 2.1,
        nozzlePos.x, nozzlePos.y, nozzlePos.z,
        Config.RopeMaxLength,
        false, false, nil, nil)

    SetModelAsNoLongerNeeded(model)
end

function AttachNozzleToVehicle(vehicle)
    if not nozzleProp or not DoesEntityExist(nozzleProp) then return end

    DetachEntity(nozzleProp, true, true)

    local boneIndex = GetEntityBoneIndexByName(vehicle, 'petrolcap')
    if boneIndex == -1 then
        boneIndex = GetEntityBoneIndexByName(vehicle, 'petroltank')
    end
    if boneIndex == -1 then
        boneIndex = GetEntityBoneIndexByName(vehicle, 'petroltank_l')
    end
    if boneIndex == -1 then
        boneIndex = GetEntityBoneIndexByName(vehicle, 'petroltank_r')
    end

    if boneIndex ~= -1 then
        AttachEntityToEntity(nozzleProp, vehicle, boneIndex,
            0.0, 0.0, 0.0,
            -35.0, 0.0, 180.0,
            false, true, false, true, 0, true)
    else
        AttachEntityToEntity(nozzleProp, vehicle, 0,
            -0.9, -1.2, 0.4,
            -35.0, 0.0, 270.0,
            false, true, false, true, 0, true)
    end
end

function AttachNozzleToHand(ped)
    if not nozzleProp or not DoesEntityExist(nozzleProp) then return end

    DetachEntity(nozzleProp, true, true)

    local leftHand = GetPedBoneIndex(ped, 18905)
    AttachEntityToEntity(nozzleProp, ped, leftHand,
        0.13, 0.04, 0.01,
        -42.0, -115.0, -63.42,
        false, true, false, true, 0, true)
end

function CleanupNozzle()
    if nozzleProp then
        DeleteObject(nozzleProp)
    end
    nozzleProp = nil

    if fuelRope then
        RopeUnloadTextures()
        DeleteRope(fuelRope)
    end
    fuelRope = nil

    holdingNozzle = false
    awaitingReturn = false
    fuelingCompleted = false
    nozzleVehicle = nil
    targetPump = nil
    pendingFuelAmount = nil

    lib.hideTextUI()
    ClearPedTasks(PlayerPedId())
end

function InsertNozzleAndFuel(vehicle)
    lib.hideTextUI()
    holdingNozzle = false

    local bootBone = GetEntityBoneIndexByName(vehicle, 'boot')
    if bootBone ~= -1 then
        local bonePos = GetWorldPositionOfEntityBone(vehicle, bootBone)
        TaskTurnPedToFaceCoord(PlayerPedId(), bonePos.x, bonePos.y, bonePos.z, 500)
        Wait(500)
    end

    AttachNozzleToVehicle(vehicle)

    local currentFuelLevel = GetFuel(vehicle)
    local fuelAmount = pendingFuelAmount or (Config.MaxFuel - currentFuelLevel)
    local targetFuel = math.min(currentFuelLevel + fuelAmount, Config.MaxFuel)
    local fuelTime = (fuelAmount / Config.RefuelRate) * 1000

    local success = lib.progressBar({
        duration = fuelTime,
        label = 'Refueling vehicle...',
        useWhileDead = false,
        canCancel = true,
        disable = {
            car = true,
            combat = true
        }
    })

    if success then
        SetFuel(vehicle, targetFuel)
        fuelingCompleted = true
        TriggerServerEvent('ox_fuel:fuelingDone')
        lib.notify({ title = 'Success', description = 'Vehicle refueled successfully!', type = 'success' })
        awaitingReturn = true
    else
        lib.notify({ title = 'Cancelled', description = 'Refueling cancelled', type = 'error' })
        TriggerServerEvent('ox_fuel:refundFuel')
        CleanupNozzle()
        isFueling = false
    end
end

function RemoveNozzleFromVehicle(vehicle)
    lib.hideTextUI()
    AttachNozzleToHand(PlayerPedId())
    holdingNozzle = true
end

function ReturnNozzleToPump()
    lib.hideTextUI()
    if not fuelingCompleted then
        TriggerServerEvent('ox_fuel:refundFuel')
    end
    CleanupNozzle()
    isFueling = false
end

StartFuelingProcess = function(fuelAmount)
    local vehicle = GetVehiclePedIsIn(PlayerPedId(), true)
    if vehicle == 0 then return end
    if not targetPump or not DoesEntityExist(targetPump) then
        lib.notify({ title = 'Error', description = 'Could not find fuel pump', type = 'error' })
        return
    end

    isFueling = true
    nozzleVehicle = vehicle
    pendingFuelAmount = fuelAmount

    local ped = PlayerPedId()
    TaskLeaveVehicle(ped, vehicle, 0)

    local timeout = 50
    while GetVehiclePedIsIn(ped, false) ~= 0 and timeout > 0 do
        Wait(100)
        timeout = timeout - 1
    end
    Wait(500)

    ped = PlayerPedId()
    SpawnNozzle(ped, targetPump)
    holdingNozzle = true

    CreateThread(function()
        while nozzleProp and DoesEntityExist(nozzleProp) do
            Wait(500)
            if not targetPump or not DoesEntityExist(targetPump) then
                break
            end
            local pCoords = GetEntityCoords(PlayerPedId())
            local pumpCoords = GetEntityCoords(targetPump)
            if #(pCoords - pumpCoords) > Config.MaxNozzleDistance then
                lib.notify({ title = 'Too Far', description = 'You walked too far from the pump', type = 'error' })
                CleanupNozzle()
                isFueling = false
                break
            end
        end
    end)
end

function RefuelWithJerryCan(vehicle)
    if not DoesEntityExist(vehicle) then return end

    local ped = PlayerPedId()
    local weapon = GetHashKey('WEAPON_PETROLCAN')

    if GetSelectedPedWeapon(ped) ~= weapon then
        lib.notify({ title = 'Error', description = 'You need to be holding a jerry can', type = 'error' })
        return
    end

    local jerryData = GetJerryCanData()

    if not jerryData or jerryData.fuel <= 0 then
        lib.notify({ title = 'Empty Jerry Can', description = 'Your jerry can is empty', type = 'error' })
        return
    end

    local jerryCanFuel = jerryData.fuel
    local jerrySlot = jerryData.slot
    local currentFuelLevel = GetFuel(vehicle)
    local maxFuelToAdd = Config.MaxFuel - currentFuelLevel

    if maxFuelToAdd <= 0 then
        lib.notify({ title = 'Fuel', description = 'Vehicle is already full', type = 'info' })
        return
    end

    local fuelToAdd = math.min(jerryCanFuel, maxFuelToAdd)
    local fuelTimeSeconds = fuelToAdd / Config.RefuelRate
    local fuelTime = fuelTimeSeconds * 1000

    lib.notify({
        title = 'Starting Refuel',
        description = string.format('Adding %.1fL of fuel (~%d seconds)', fuelToAdd, math.ceil(fuelTimeSeconds)),
        type = 'info',
        duration = 3000
    })

    Wait(500)
    isFueling = true

    local animDict = "timetable@gardener@filling_can"
    local animName = "gar_ig_5_filling_can"

    RequestAnimDict(animDict)
    while not HasAnimDictLoaded(animDict) do
        Wait(10)
    end

    local success = lib.progressBar({
        duration = fuelTime,
        label = string.format('Refueling with jerry can (%.1fL)', fuelToAdd),
        useWhileDead = false,
        canCancel = true,
        disable = {
            car = true,
            move = true,
            combat = true
        },
        anim = {
            dict = animDict,
            clip = animName,
            flag = 49
        }
    })

    ClearPedTasks(ped)

    if success then
        SetFuel(vehicle, currentFuelLevel + fuelToAdd)
        local remaining = jerryCanFuel - fuelToAdd
        if remaining <= 0 then
            TriggerServerEvent('ox_fuel:removeEmptyJerryCan', jerrySlot)
            lib.notify({
                title = 'Jerry Can Empty',
                description = 'Your jerry can is now empty and has been discarded',
                type = 'warning',
                duration = 5000
            })
        else
            TriggerServerEvent('ox_fuel:updateJerryCan', jerrySlot, remaining)
            lib.notify({
                title = 'Refuel Complete',
                description = string.format('Added %.1fL to vehicle\nJerry can: %.1fL remaining', fuelToAdd, remaining),
                type = 'success',
                duration = 5000
            })
        end
    else
        lib.notify({
            title = 'Refuel Cancelled',
            description = 'You stopped refueling the vehicle',
            type = 'error',
            duration = 4000
        })
    end

    isFueling = false
end

CreateThread(function()
    while true do
        Wait(1000)
        local ped = PlayerPedId()
        local vehicle = GetVehiclePedIsIn(ped, false)
        if vehicle ~= 0 and GetPedInVehicleSeat(vehicle, -1) == ped then
            local fuel = GetFuel(vehicle)
            if fuel and fuel > 0 then
                local speed = GetEntitySpeed(vehicle)
                local rpm = GetVehicleCurrentRpm(vehicle)
                local consumption = (speed * 0.0002) + (rpm * 0.001)
                SetFuel(vehicle, fuel - consumption)
                if fuel <= 0 then
                    SetVehicleEngineOn(vehicle, false, true, true)
                    lib.notify({ title = 'Out of Fuel', description = 'Your vehicle has run out of fuel!', type = 'error' })
                end
            end
        end
    end
end)

exports('GetFuel', GetFuel)
exports('SetFuel', SetFuel)

local customMoneyCheck = nil

exports('setMoneyCheck', function(fn)
    customMoneyCheck = fn
end)

function GetMoney()
    if customMoneyCheck then
        return customMoneyCheck()
    end
    if GetResourceState('ox_inventory') == 'started' then
        return exports.ox_inventory:GetItemCount('money')
    end
    return 0
end

RegisterCommand('checkfuel', function()
    local ped = PlayerPedId()
    local vehicle = GetVehiclePedIsIn(ped, false)
    if vehicle ~= 0 then
        local fuel = GetFuel(vehicle)
        lib.notify({ title = 'Fuel Level', description = string.format('%.1f%%', fuel), type = 'info' })
    else
        lib.notify({ title = 'Error', description = 'You must be in a vehicle', type = 'error' })
    end
end, false)

RegisterCommand('checkjerrycan', function()
    local jerryData = GetJerryCanData()
    if not jerryData then
        lib.notify({ title = 'Error', description = 'You don\'t have a jerry can', type = 'error' })
        return
    end
    lib.notify({
        title = 'Jerry Can',
        description = string.format('%.1fL remaining', jerryData.fuel),
        type = 'info',
        duration = 5000
    })
end, false)