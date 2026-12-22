local spawnReservations = {}

local dealershipVehicles = {}
for model, vehicle in pairs(Config.dealership.vehicles) do
    dealershipVehicles[model] = vehicle
end

local catalogData = LoadResourceFile('addon_vehicles', 'vehicle_catalog.json')
assert(catalogData, 'addon_vehicles/vehicle_catalog.json is missing')
local addonVehicles = json.decode(catalogData)
assert(type(addonVehicles) == 'table', 'addon_vehicles/vehicle_catalog.json is invalid')

for i = 1, #addonVehicles do
    local vehicle = addonVehicles[i]
    assert(type(vehicle.model) == 'string' and vehicle.model:match('^[%w_]+$'), 'Invalid addon vehicle model')
    assert(type(vehicle.label) == 'string' and vehicle.label ~= '', 'Invalid addon vehicle label')

    if not dealershipVehicles[vehicle.model] then
        dealershipVehicles[vehicle.model] = {
            label = vehicle.label,
            price = Config.dealership.addonVehiclePrice,
        }
    end
end

local function getPlayer(source)
    return exports['my_core']:GetPlayer(source)
end

local function decodeJson(value)
    if type(value) == 'table' then
        return value
    end

    if type(value) == 'string' and value ~= '' then
        return json.decode(value)
    end

    return nil
end

local function isNear(source, coords, radius)
    local ped = GetPlayerPed(source)
    return ped ~= 0 and #(GetEntityCoords(ped) - coords) <= radius
end

local function trim(value)
    return value:match('^%s*(.-)%s*$')
end

local function clamp(value, minimum, maximum, fallback)
    value = tonumber(value)
    if not value or value ~= value or value == math.huge or value == -math.huge then
        return fallback
    end

    return math.max(minimum, math.min(value, maximum))
end

local function isNearGarage(source, garageIndex)
    if type(garageIndex) ~= 'number' or garageIndex ~= math.floor(garageIndex) then
        return false
    end

    local garage = Config.garages[garageIndex]
    return garage and isNear(source, garage.coords, garage.radius + 3.0)
end

local function isNearDealership(source)
    return isNear(source, Config.dealership.coords, Config.dealership.radius + 3.0)
end

lib.callback.register('my_garages:server:getDealershipVehicles', function(source)
    if not getPlayer(source) or not isNearDealership(source) then
        return { success = false, message = 'Nie znajdujesz się przy salonie.' }
    end

    local vehicles = {}
    for model, vehicle in pairs(dealershipVehicles) do
        vehicles[#vehicles + 1] = {
            model = model,
            label = vehicle.label,
            price = vehicle.price,
        }
    end

    table.sort(vehicles, function(a, b)
        return a.label < b.label
    end)

    return { success = true, vehicles = vehicles }
end)

local function generatePlate()
    for _ = 1, 20 do
        local plate = ('MG%05d'):format(math.random(0, 99999))
        local exists = MySQL.scalar.await(
            'SELECT 1 FROM player_vehicles WHERE plate = ? LIMIT 1',
            { plate }
        )

        if not exists then
            return plate
        end
    end
end

local function getOwnedVehicle(source, vehicleId)
    local player = getPlayer(source)
    if not player then
        return nil
    end

    return MySQL.single.await(
        'SELECT id, char_id, plate, vehicle, mods, fuel, engine, body, stored FROM player_vehicles WHERE id = ? AND char_id = ? LIMIT 1',
        { vehicleId, player.id }
    )
end

lib.callback.register('my_garages:server:getVehicles', function(source, garageIndex)
    if not getPlayer(source) or not isNearGarage(source, garageIndex) then
        return { success = false, message = 'Nie znajdujesz się przy garażu.' }
    end

    local player = getPlayer(source)
    local vehicles = MySQL.query.await(
        'SELECT id, plate, vehicle, fuel, engine, body, stored FROM player_vehicles WHERE char_id = ? ORDER BY id ASC',
        { player.id }
    )

    for i = 1, #vehicles do
        vehicles[i].stored = vehicles[i].stored == 1 or vehicles[i].stored == true
    end

    return { success = true, vehicles = vehicles }
end)

lib.callback.register('my_garages:server:spawnVehicle', function(source, garageIndex, vehicleId)
    if not isNearGarage(source, garageIndex)
        or type(vehicleId) ~= 'number'
        or vehicleId ~= math.floor(vehicleId) then
        return { success = false, message = 'Nie można pobrać tego pojazdu.' }
    end

    local vehicle = getOwnedVehicle(source, vehicleId)
    if not vehicle or vehicle.stored ~= 1 and vehicle.stored ~= true then
        return { success = false, message = 'Pojazd jest już poza garażem lub nie należy do Ciebie.' }
    end

    local updated = MySQL.update.await(
        'UPDATE player_vehicles SET stored = 0 WHERE id = ? AND char_id = ? AND stored = 1',
        { vehicle.id, vehicle.char_id }
    )
    if updated ~= 1 then
        return { success = false, message = 'Pojazd nie jest już dostępny w garażu.' }
    end

    vehicle.mods = decodeJson(vehicle.mods)
    vehicle.stored = false
    spawnReservations[vehicle.id] = source

    return {
        success = true,
        vehicle = vehicle,
        spawn = Config.garages[garageIndex].spawn,
    }
end)

lib.callback.register('my_garages:server:confirmSpawn', function(source, vehicleId, netId, plate)
    if type(vehicleId) ~= 'number' or vehicleId ~= math.floor(vehicleId)
        or type(netId) ~= 'number' or netId ~= math.floor(netId)
        or type(plate) ~= 'string'
        or spawnReservations[vehicleId] ~= source then
        return { success = false, message = 'Rezerwacja pojazdu wygasła.' }
    end

    local entity = NetworkGetEntityFromNetworkId(netId)
    if entity == 0 or GetEntityType(entity) ~= 2 then
        return { success = false, message = 'Nie udało się potwierdzić pojazdu.' }
    end

    local vehicle = getOwnedVehicle(source, vehicleId)
    if not vehicle or vehicle.plate ~= plate or trim(GetVehicleNumberPlateText(entity)) ~= vehicle.plate then
        return { success = false, message = 'Nie udało się potwierdzić własności pojazdu.' }
    end

    spawnReservations[vehicleId] = nil
    return { success = true }
end)

lib.callback.register('my_garages:server:cancelSpawn', function(source, vehicleId)
    if type(vehicleId) ~= 'number' or vehicleId ~= math.floor(vehicleId)
        or spawnReservations[vehicleId] ~= source then
        return false
    end

    local player = getPlayer(source)
    if not player then
        return false
    end

    MySQL.update.await(
        'UPDATE player_vehicles SET stored = 1 WHERE id = ? AND char_id = ? AND stored = 0',
        { vehicleId, player.id }
    )
    spawnReservations[vehicleId] = nil
    return true
end)

lib.callback.register('my_garages:server:storeVehicle', function(source, garageIndex, netId, properties)
    if not isNearGarage(source, garageIndex)
        or type(netId) ~= 'number'
        or netId ~= math.floor(netId)
        or type(properties) ~= 'table' then
        return { success = false, message = 'Nie można schować pojazdu w tym miejscu.' }
    end

    local player = getPlayer(source)
    local ped = GetPlayerPed(source)
    local vehicle = NetworkGetEntityFromNetworkId(netId)
    if not player or ped == 0 or vehicle == 0 or GetEntityType(vehicle) ~= 2
        or GetVehiclePedIsIn(ped, false) ~= vehicle
        or GetPedInVehicleSeat(vehicle, -1) ~= ped then
        return { success = false, message = 'Usiądź za kierownicą własnego pojazdu.' }
    end

    local plate = trim(GetVehicleNumberPlateText(vehicle))
    local ownedVehicle = MySQL.single.await(
        'SELECT id FROM player_vehicles WHERE char_id = ? AND plate = ? AND stored = 0 LIMIT 1',
        { player.id, plate }
    )
    if not ownedVehicle then
        return { success = false, message = 'Ten pojazd nie należy do Twojej postaci.' }
    end

    local encodedProperties = json.encode(properties)
    if #encodedProperties > 100000 then
        return { success = false, message = 'Dane pojazdu są nieprawidłowe.' }
    end

    local fuel = clamp(properties.fuelLevel, 0.0, 100.0, 100.0)
    local engine = clamp(properties.engineHealth, 0.0, 1000.0, GetVehicleEngineHealth(vehicle))
    local body = clamp(properties.bodyHealth, 0.0, 1000.0, GetVehicleBodyHealth(vehicle))

    local updated = MySQL.update.await(
        'UPDATE player_vehicles SET mods = ?, fuel = ?, engine = ?, body = ?, stored = 1 WHERE id = ? AND char_id = ? AND stored = 0',
        { encodedProperties, fuel, engine, body, ownedVehicle.id, player.id }
    )
    if updated ~= 1 then
        return { success = false, message = 'Nie udało się zapisać pojazdu.' }
    end

    DeleteEntity(vehicle)
    return { success = true }
end)

lib.callback.register('my_garages:server:purchaseVehicle', function(source, model)
    local player = getPlayer(source)
    local vehicleConfig = dealershipVehicles[model]
    if not player or not vehicleConfig or not isNearDealership(source) then
        return { success = false, message = 'Nie możesz kupić tego pojazdu tutaj.' }
    end

    if player.cash < vehicleConfig.price then
        return { success = false, message = 'Nie masz wystarczającej ilości gotówki.' }
    end

    local plate = generatePlate()
    if not plate then
        return { success = false, message = 'Nie udało się wygenerować rejestracji. Spróbuj ponownie.' }
    end

    local vehicleId = MySQL.insert.await(
        'INSERT INTO player_vehicles (char_id, plate, vehicle, fuel, engine, body, stored) VALUES (?, ?, ?, 100, 1000, 1000, 1)',
        { player.id, plate, model }
    )

    if not exports['my_core']:RemoveMoney(source, 'cash', vehicleConfig.price) then
        MySQL.update.await('DELETE FROM player_vehicles WHERE id = ?', { vehicleId })
        return { success = false, message = 'Nie udało się pobrać pieniędzy za pojazd.' }
    end

    return {
        success = true,
        label = vehicleConfig.label,
        plate = plate,
    }
end)

AddEventHandler('playerDropped', function()
    local source = source

    for vehicleId, owner in pairs(spawnReservations) do
        if owner == source then
            MySQL.update.await(
                'UPDATE player_vehicles SET stored = 1 WHERE id = ? AND stored = 0',
                { vehicleId }
            )
            spawnReservations[vehicleId] = nil
        end
    end
end)
