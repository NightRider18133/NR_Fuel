-- ========================================
-- config.lua
-- ========================================

Config = {}

Config.FuelPrice = 5 -- Price per liter
Config.RefuelRate = 1.5 -- Liters per second
Config.MaxFuel = 100 -- Maximum fuel capacity
Config.JerryCanCapacity = 8 -- Liters of fuel in a jerry can

-- Nozzle / hose settings
Config.NozzleProp = `prop_cs_fuel_nozle`   -- Prop model for fuel nozzle
Config.RopeType = 3                         -- 3 = RopeMesh (thick hose look)
Config.RopeMaxLength = 7.0                  -- Max rope length from pump to nozzle
Config.MaxNozzleDistance = 10.0             -- Auto-cancel if player walks this far from pump

-- Jobs that get free fuel when on duty
Config.FreeGasJobs = {
    'police',
    'ambulance',
    'fire'
}

Config.GasStations = {
    -- Add gas station locations here (used for blips)
    vector3(49.4187, 2778.793, 58.043),
    vector3(263.894, 2606.463, 44.983),
    vector3(1039.958, 2671.134, 39.550),
    vector3(1207.260, 2660.175, 37.899),
    vector3(2539.685, 2594.192, 37.944),
    vector3(2679.858, 3263.946, 55.240),
    vector3(2005.055, 3773.887, 32.403),
    vector3(1687.156, 4929.392, 42.078),
    vector3(1701.314, 6416.028, 32.763),
    vector3(179.857, 6602.839, 31.868),
    vector3(-94.4619, 6419.594, 31.489),
    vector3(-2554.996, 2334.40, 33.078),
    vector3(-1800.375, 803.661, 138.651),
    vector3(-1437.622, -276.747, 46.207),
    vector3(-2096.243, -320.286, 13.168),
    vector3(-724.619, -935.1631, 19.213),
    vector3(-526.019, -1211.003, 18.184),
    vector3(-70.2148, -1761.792, 29.534),
    vector3(265.648, -1261.309, 29.292),
    vector3(819.653, -1028.846, 26.403),
    vector3(1208.951, -1402.567, 35.224),
    vector3(1181.381, -330.847, 69.316),
    vector3(620.843, 269.100, 103.089),
    vector3(2581.321, 362.039, 108.468),
    vector3(176.631, -1562.025, 29.263),
    vector3(176.631, -1562.025, 29.263),
    vector3(-319.292, -1471.715, 30.549),
    vector3(1782.330, 3328.293, 41.253)
}

-- Fuel pump prop names that can be targeted
Config.FuelProps = {
    `prop_gas_pump_1a`,
    `prop_gas_pump_1b`,
    `prop_gas_pump_1c`,
    `prop_gas_pump_1d`,
    `prop_vintage_pump`,
    `prop_gas_pump_old2`,
    `prop_gas_pump_old3`,
}