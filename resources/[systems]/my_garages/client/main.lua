local targetZones = {}

local function notify(title, description, kind)
    lib.notify({
        title = title,
        description = description,
        type = kind or 'inform',
    })
end

local function spawnVehicle(garageIndex, vehicleId)
    local result = lib.callback.await('my_garages:server:spawnVehicle', false, garageIndex, vehicleId)
    if not result or not result.success then
        notify('Garaż', result and result.message or 'Nie udało się pobrać pojazdu.', 'error')
        return
    end

    local spawn = result.spawn
    if IsAnyVehicleNearPoint(spawn.x, spawn.y, spawn.z, 3.0) then
        lib.callback.await('my_garages:server:cancelSpawn', false, vehicleId)
        notify('Garaż', 'Miejsce wyjazdu jest zajęte.', 'error')
        return
    end

    local model = joaat(result.vehicle.vehicle)
    if not IsModelInCdimage(model) or not IsModelAVehicle(model) then
        lib.callback.await('my_garages:server:cancelSpawn', false, vehicleId)
        notify('Garaż', 'Model pojazdu nie jest dostępny.', 'error')
        return
    end

    lib.requestModel(model)
    local vehicle = CreateVehicle(
        model,
        spawn.x,
        spawn.y,
        spawn.z,
        spawn.w,
        true,
        true
    )
    SetModelAsNoLongerNeeded(model)

    if vehicle == 0 or not DoesEntityExist(vehicle) then
        lib.callback.await('my_garages:server:cancelSpawn', false, vehicleId)
        notify('Garaż', 'Nie udało się utworzyć pojazdu.', 'error')
        return
    end

    SetEntityAsMissionEntity(vehicle, true, true)
    SetVehicleNumberPlateText(vehicle, result.vehicle.plate)

    local properties = result.vehicle.mods
    if type(properties) == 'table' then
        properties.plate = result.vehicle.plate
        lib.setVehicleProperties(vehicle, properties)
    end

    SetVehicleFuelLevel(vehicle, (tonumber(result.vehicle.fuel) or 100.0) + 0.0)
    SetVehicleEngineHealth(vehicle, (tonumber(result.vehicle.engine) or 1000.0) + 0.0)
    SetVehicleBodyHealth(vehicle, (tonumber(result.vehicle.body) or 1000.0) + 0.0)
    SetVehicleOnGroundProperly(vehicle)
    TaskWarpPedIntoVehicle(PlayerPedId(), vehicle, -1)

    local confirmed = lib.callback.await(
        'my_garages:server:confirmSpawn',
        false,
        vehicleId,
        NetworkGetNetworkIdFromEntity(vehicle),
        result.vehicle.plate
    )

    if not confirmed or not confirmed.success then
        DeleteEntity(vehicle)
        lib.callback.await('my_garages:server:cancelSpawn', false, vehicleId)
        notify('Garaż', confirmed and confirmed.message or 'Nie udało się potwierdzić pojazdu.', 'error')
        return
    end

    notify('Garaż', ('Wyciągnięto %s (%s).'):format(result.vehicle.vehicle, result.vehicle.plate), 'success')
end

local function openGarage(garageIndex)
    local result = lib.callback.await('my_garages:server:getVehicles', false, garageIndex)
    if not result or not result.success then
        notify('Garaż', result and result.message or 'Nie udało się pobrać listy pojazdów.', 'error')
        return
    end

    local options = {}
    for _, vehicle in ipairs(result.vehicles) do
        options[#options + 1] = {
            title = ('%s • %s'):format(vehicle.vehicle, vehicle.plate),
            description = vehicle.stored and 'W garażu' or 'Poza garażem',
            icon = 'car',
            disabled = not vehicle.stored,
            onSelect = function()
                spawnVehicle(garageIndex, vehicle.id)
            end,
        }
    end

    if #options == 0 then
        options[1] = {
            title = 'Brak pojazdów w garażu',
            icon = 'car',
            disabled = true,
        }
    end

    local contextId = ('my_garages:list:%s'):format(garageIndex)
    lib.registerContext({
        id = contextId,
        title = Config.garages[garageIndex].label,
        options = options,
    })
    lib.showContext(contextId)
end

local function storeCurrentVehicle(garageIndex)
    local vehicle = GetVehiclePedIsIn(PlayerPedId(), false)
    if vehicle == 0 or GetPedInVehicleSeat(vehicle, -1) ~= PlayerPedId() then
        notify('Garaż', 'Musisz siedzieć za kierownicą.', 'error')
        return
    end

    local properties = lib.getVehicleProperties(vehicle)
    local result = lib.callback.await(
        'my_garages:server:storeVehicle',
        false,
        garageIndex,
        NetworkGetNetworkIdFromEntity(vehicle),
        properties
    )

    if not result or not result.success then
        notify('Garaż', result and result.message or 'Nie udało się schować pojazdu.', 'error')
        return
    end

    notify('Garaż', 'Pojazd został schowany.', 'success')
end

local function openDealership()
    local result = lib.callback.await('my_garages:server:getDealershipVehicles', false)
    if not result or not result.success then
        notify('Salon samochodowy', result and result.message or 'Nie udało się pobrać oferty.', 'error')
        return
    end

    local options = {}

    for _, vehicle in ipairs(result.vehicles) do
        options[#options + 1] = {
            title = vehicle.label,
            description = ('$%s • %s'):format(vehicle.price, vehicle.model),
            icon = 'car-side',
            onSelect = function()
                local purchase = lib.callback.await(
                    'my_garages:server:purchaseVehicle',
                    false,
                    vehicle.model
                )
                if not purchase or not purchase.success then
                    notify('Salon samochodowy', purchase and purchase.message or 'Nie udało się kupić pojazdu.', 'error')
                    return
                end

                notify(
                    'Salon samochodowy',
                    ('Kupiono %s. Rejestracja: %s. Pojazd czeka w garażu.'):format(purchase.label, purchase.plate),
                    'success'
                )
            end,
        }
    end

    lib.registerContext({
        id = 'my_garages:dealership',
        title = Config.dealership.label,
        options = options,
    })
    lib.showContext('my_garages:dealership')
end

CreateThread(function()
    for garageIndex, garage in ipairs(Config.garages) do
        lib.zones.sphere({
            coords = garage.coords,
            radius = Config.zoneRadius,
            debug = Config.debug,
            onEnter = function()
                if targetZones[('garage:%s'):format(garageIndex)] then
                    return
                end

                targetZones[('garage:%s'):format(garageIndex)] = exports.ox_target:addSphereZone({
                    coords = garage.coords,
                    radius = Config.targetRadius,
                    debug = Config.debug,
                    options = {
                        {
                            name = ('my_garages_open_%s'):format(garageIndex),
                            icon = 'fa-solid fa-square-parking',
                            label = ('Otwórz garaż: %s'):format(garage.label),
                            onSelect = function()
                                openGarage(garageIndex)
                            end,
                        },
                        {
                            name = ('my_garages_store_%s'):format(garageIndex),
                            icon = 'fa-solid fa-car',
                            label = 'Schowaj pojazd',
                            onSelect = function()
                                storeCurrentVehicle(garageIndex)
                            end,
                        },
                    },
                })
            end,
            onExit = function()
                local key = ('garage:%s'):format(garageIndex)
                local zoneId = targetZones[key]
                if zoneId then
                    exports.ox_target:removeZone(zoneId)
                    targetZones[key] = nil
                end
            end,
        })
    end

    lib.zones.sphere({
        coords = Config.dealership.coords,
        radius = Config.zoneRadius,
        debug = Config.debug,
        onEnter = function()
            if targetZones.dealership then
                return
            end

            targetZones.dealership = exports.ox_target:addSphereZone({
                coords = Config.dealership.coords,
                radius = Config.targetRadius,
                debug = Config.debug,
                options = {
                    {
                        name = 'my_garages_dealership',
                        icon = 'fa-solid fa-car-side',
                        label = 'Przeglądaj samochody',
                        onSelect = openDealership,
                    },
                },
            })
        end,
        onExit = function()
            if targetZones.dealership then
                exports.ox_target:removeZone(targetZones.dealership)
                targetZones.dealership = nil
            end
        end,
    })
end)
