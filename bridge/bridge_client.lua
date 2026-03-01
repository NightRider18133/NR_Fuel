local Target = nil

if GetResourceState('ox_target') == 'started' then
    Target = 'ox'
elseif GetResourceState('qb-target') == 'started' then
    Target = 'qb'
end

if Target then
    print('^2[nr_fuel] Target system detected: ' .. Target .. '^0')
else
    print('^1[nr_fuel] No supported target system detected!^0')
end

local Inventory = nil
local QBCore_Client = nil

if GetResourceState('ox_inventory') == 'started' then
    Inventory = 'ox'
elseif GetResourceState('qb-inventory') == 'started' then
    Inventory = 'qb'
    if GetResourceState('qb-core') == 'started' then
        QBCore_Client = exports['qb-core']:GetCoreObject()
    elseif GetResourceState('qbx_core') == 'started' then
        QBCore_Client = exports.qbx_core
    end
end

if Inventory then
    print('^2[nr_fuel] Inventory detected: ' .. Inventory .. '^0')
else
    print('^1[nr_fuel] No supported inventory detected!^0')
end

function InvSearchItem(itemName)
    if Inventory == 'ox' then
        local items = exports.ox_inventory:Search('slots', itemName)
        if not items or #items == 0 then return nil end
        local item = items[1]
        return {
            fuel = item.metadata and item.metadata.fuel or 0,
            slot = item.slot
        }
    elseif Inventory == 'qb' and QBCore_Client then
        local playerData = QBCore_Client.Functions.GetPlayerData()
        if not playerData or not playerData.items then return nil end
        for slot, item in pairs(playerData.items) do
            if item and item.name and item.name:lower() == itemName:lower() then
                return {
                    fuel = item.info and item.info.fuel or 0,
                    slot = item.slot or slot
                }
            end
        end
    end
    return nil
end

function AddTargetModel(model, options)
    if Target == 'ox' then
        exports.ox_target:addModel(model, options)
    elseif Target == 'qb' then
        local qbOptions = {}
        for _, opt in ipairs(options) do
            qbOptions[#qbOptions + 1] = {
                icon = opt.icon,
                label = opt.label,
                canInteract = opt.canInteract,
                action = function(entity)
                    opt.onSelect({entity = entity})
                end
            }
        end
        exports['qb-target']:AddTargetModel(model, {
            options = qbOptions,
            distance = 2.5
        })
    end
end

function AddGlobalVehicleTarget(options)
    if Target == 'ox' then
        exports.ox_target:addGlobalVehicle(options)
    elseif Target == 'qb' then
        local qbOptions = {}
        for _, opt in ipairs(options) do
            qbOptions[#qbOptions + 1] = {
                icon = opt.icon,
                label = opt.label,
                canInteract = opt.canInteract,
                action = function(entity)
                    opt.onSelect({entity = entity})
                end
            }
        end
        exports['qb-target']:AddGlobalVehicle({
            options = qbOptions,
            distance = 2.5
        })
    end
end