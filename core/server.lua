local customPaymentMethod = nil

exports('setPaymentMethod', function(fn)
    customPaymentMethod = fn
end)

lib.callback.register('ox_fuel:checkFreeFuel', function(source)
    local jobName, onDuty = GetPlayerJob(source)
    if not jobName then return false end

    if onDuty then
        for _, freeJob in ipairs(Config.FreeGasJobs) do
            if jobName == freeJob then
                return true
            end
        end
    end

    return false
end)

local pendingPurchases = {}

local function ProcessPayment(src, paymentType, cost, reason)
    if customPaymentMethod then
        return customPaymentMethod(src, cost)
    end
    return RemoveMoney(src, paymentType, cost, reason)
end

lib.callback.register('ox_fuel:purchaseFuel', function(source, paymentType, fuelAmount)
    local src = source

    if type(paymentType) ~= 'string' or (paymentType ~= 'cash' and paymentType ~= 'bank') then return false, 0 end
    if type(fuelAmount) ~= 'number' or fuelAmount <= 0 or fuelAmount ~= fuelAmount then return false, 0 end

    fuelAmount = math.min(fuelAmount, Config.MaxFuel)
    local cost = math.ceil(fuelAmount * Config.FuelPrice)

    if ProcessPayment(src, paymentType, cost, 'fuel-purchase') then
        pendingPurchases[src] = { paymentType = paymentType, cost = cost }
        lib.notify(src, {
            title = 'Payment Successful',
            description = 'Paid $' .. cost .. ' for ' .. math.ceil(fuelAmount) .. 'L of fuel',
            type = 'success'
        })
        return true, fuelAmount
    else
        lib.notify(src, {
            title = 'Insufficient Funds',
            description = 'You don\'t have enough money',
            type = 'error'
        })
        return false, 0
    end
end)

RegisterNetEvent('ox_fuel:purchaseJerryCan', function(paymentType)
    local src = source

    if type(paymentType) ~= 'string' or (paymentType ~= 'cash' and paymentType ~= 'bank') then return end

    local cost = math.ceil(Config.JerryCanCapacity * Config.FuelPrice)

    if ProcessPayment(src, paymentType, cost, 'jerrycan-purchase') then
        local success = InvAddItem(src, 'WEAPON_PETROLCAN', 1, {fuel = Config.JerryCanCapacity})

        if success then
            lib.notify(src, {
                title = 'Purchase Successful',
                description = string.format('Jerry can purchased with %.1fL of fuel', Config.JerryCanCapacity),
                type = 'success'
            })
        else
            if not customPaymentMethod then
                AddMoney(src, paymentType, cost, 'jerrycan-refund')
            end
            lib.notify(src, {
                title = 'Error',
                description = 'Could not add jerry can to inventory',
                type = 'error'
            })
        end
    else
        lib.notify(src, {
            title = 'Insufficient Funds',
            description = 'You don\'t have enough money',
            type = 'error'
        })
    end
end)

RegisterNetEvent('ox_fuel:updateJerryCan', function(slot, remaining)
    local src = source
    if type(slot) ~= 'number' or type(remaining) ~= 'number' then return end
    if remaining ~= remaining then return end

    remaining = math.max(0, math.min(remaining, Config.JerryCanCapacity))

    local currentFuel = InvGetItemFuel(src, slot)
    if not currentFuel or remaining >= currentFuel then return end

    InvSetMetadata(src, slot, {fuel = remaining})
end)

RegisterNetEvent('ox_fuel:removeEmptyJerryCan', function(slot)
    local src = source
    if type(slot) ~= 'number' then return end

    InvRemoveItem(src, 'WEAPON_PETROLCAN', 1, slot)
end)

RegisterNetEvent('ox_fuel:fuelingDone', function()
    pendingPurchases[source] = nil
end)

RegisterNetEvent('ox_fuel:refundFuel', function()
    local src = source
    local pending = pendingPurchases[src]
    if not pending then return end

    AddMoney(src, pending.paymentType, pending.cost, 'fuel-refund')
    pendingPurchases[src] = nil

    lib.notify(src, {
        title = 'Refund',
        description = 'Refunded $' .. pending.cost,
        type = 'success'
    })
end)

AddEventHandler('playerDropped', function()
    pendingPurchases[source] = nil
end)