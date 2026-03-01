local Framework = nil
local ESX = nil
local QBCore = nil

CreateThread(function()
    if GetResourceState('qbx_core') == 'started' then
        Framework = 'qbx'
    elseif GetResourceState('qb-core') == 'started' then
        Framework = 'qb'
        QBCore = exports['qb-core']:GetCoreObject()
    elseif GetResourceState('es_extended') == 'started' then
        Framework = 'esx'
        ESX = exports['es_extended']:getSharedObject()
    end

    if Framework then
        print('^2[nr_fuel] Framework detected: ' .. Framework .. '^0')
    else
        print('^1[nr_fuel] No supported framework detected!^0')
    end
end)

local Inventory = nil

CreateThread(function()
    if GetResourceState('ox_inventory') == 'started' then
        Inventory = 'ox'
    elseif GetResourceState('qb-inventory') == 'started' then
        Inventory = 'qb'
    end

    if Inventory then
        print('^2[nr_fuel] Inventory detected: ' .. Inventory .. '^0')
    else
        print('^1[nr_fuel] No supported inventory detected!^0')
    end
end)

local function GetQBPlayer(src)
    if Framework == 'qbx' then
        return exports.qbx_core:GetPlayer(src)
    elseif Framework == 'qb' then
        return QBCore.Functions.GetPlayer(src)
    end
    return nil
end

function InvAddItem(src, item, amount, metadata)
    if Inventory == 'ox' then
        return exports.ox_inventory:AddItem(src, item, amount, metadata)
    elseif Inventory == 'qb' then
        local player = GetQBPlayer(src)
        if not player then return false end
        return player.Functions.AddItem(item, amount, nil, metadata)
    end
    return false
end

function InvRemoveItem(src, item, amount, slot)
    if Inventory == 'ox' then
        return exports.ox_inventory:RemoveItem(src, item, amount, nil, slot)
    elseif Inventory == 'qb' then
        local player = GetQBPlayer(src)
        if not player then return false end
        return player.Functions.RemoveItem(item, amount, slot)
    end
    return false
end

function InvGetItemFuel(src, slot)
    if Inventory == 'ox' then
        local item = exports.ox_inventory:GetSlot(src, slot)
        if item and item.metadata then
            return item.metadata.fuel
        end
        return nil
    elseif Inventory == 'qb' then
        local player = GetQBPlayer(src)
        if not player then return nil end
        local item = player.Functions.GetItemBySlot(slot)
        if item and item.info then
            return item.info.fuel
        end
        return nil
    end
    return nil
end

function InvSetMetadata(src, slot, metadata)
    if Inventory == 'ox' then
        exports.ox_inventory:SetMetadata(src, slot, metadata)
    elseif Inventory == 'qb' then
        local player = GetQBPlayer(src)
        if not player then return end
        local item = player.Functions.GetItemBySlot(slot)
        if item then
            player.Functions.RemoveItem(item.name, 1, slot)
            player.Functions.AddItem(item.name, 1, slot, metadata)
        end
    end
end

function GetPlayerJob(src)
    if Framework == 'qbx' then
        local player = exports.qbx_core:GetPlayer(src)
        if not player then return nil, false end
        local job = player.PlayerData.job
        return job.name, job.onduty

    elseif Framework == 'qb' then
        local player = QBCore.Functions.GetPlayer(src)
        if not player then return nil, false end
        local job = player.PlayerData.job
        return job.name, job.onduty

    elseif Framework == 'esx' then
        local player = ESX.GetPlayerFromId(src)
        if not player then return nil, false end
        local job = player.getJob()
        return job.name, true
    end

    return nil, false
end

function RemoveMoney(src, moneyType, amount, reason)
    if Framework == 'qbx' then
        local player = exports.qbx_core:GetPlayer(src)
        if not player then return false end
        return player.Functions.RemoveMoney(moneyType, amount, reason)

    elseif Framework == 'qb' then
        local player = QBCore.Functions.GetPlayer(src)
        if not player then return false end
        return player.Functions.RemoveMoney(moneyType, amount, reason)

    elseif Framework == 'esx' then
        local player = ESX.GetPlayerFromId(src)
        if not player then return false end

        if moneyType == 'cash' then
            if player.getMoney() >= amount then
                player.removeMoney(amount)
                return true
            end
        elseif moneyType == 'bank' then
            local bank = player.getAccount('bank')
            if bank and bank.money >= amount then
                player.removeAccountMoney('bank', amount)
                return true
            end
        end
        return false
    end

    return false
end

function AddMoney(src, moneyType, amount, reason)
    if Framework == 'qbx' then
        local player = exports.qbx_core:GetPlayer(src)
        if not player then return false end
        return player.Functions.AddMoney(moneyType, amount, reason)

    elseif Framework == 'qb' then
        local player = QBCore.Functions.GetPlayer(src)
        if not player then return false end
        return player.Functions.AddMoney(moneyType, amount, reason)

    elseif Framework == 'esx' then
        local player = ESX.GetPlayerFromId(src)
        if not player then return false end

        if moneyType == 'cash' then
            player.addMoney(amount)
        elseif moneyType == 'bank' then
            player.addAccountMoney('bank', amount)
        end
        return true
    end

    return false
end