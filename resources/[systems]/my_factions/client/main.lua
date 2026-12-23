RegisterCommand('myfaction', function()
    local result = lib.callback.await('my_factions:server:getMembership', false)
    if not result or not result.success then
        lib.notify({
            title = 'Frakcja',
            description = 'Nie udało się pobrać danych postaci.',
            type = 'error',
        })
        return
    end

    local membership = result.membership
    if not membership then
        lib.notify({
            title = 'Frakcja',
            description = 'Nie należysz do żadnej frakcji.',
            type = 'inform',
        })
        return
    end

    lib.notify({
        title = membership.label,
        description = ('Stopień: %s (%s)'):format(membership.rankLabel, membership.rank),
        type = 'inform',
    })
end, false)

RegisterNetEvent('my_factions:client:update', function(membership)
    if source ~= 65535 then
        return
    end

    LocalPlayer.state:set('my_factions:membership', membership, false)

    if membership then
        lib.notify({
            title = 'Frakcja',
            description = ('Przypisano: %s — %s.'):format(membership.label, membership.rankLabel),
            type = 'success',
        })
    else
        lib.notify({
            title = 'Frakcja',
            description = 'Usunięto przynależność do frakcji.',
            type = 'inform',
        })
    end
end)

local function hasLocalAccess(role)
    local membership = LocalPlayer.state['my_factions:membership']
    return type(membership) == 'table' and membership.name == role
end

local function notifyFacility(description, kind)
    lib.notify({
        title = 'Służba',
        description = description,
        type = kind or 'inform',
    })
end

local function openWardrobe()
    exports['illenium-appearance']:startPlayerCustomization(function(appearance)
        if not appearance then
            return
        end

        local result = lib.callback.await('my_bridge:server:saveAppearance', false, appearance)
        if not result or not result.success then
            notifyFacility(result and result.message or 'Nie udało się zapisać ubioru.', 'error')
            return
        end

        notifyFacility('Ubiór służbowy został zapisany.', 'success')
    end, {
        components = true,
        props = true,
        enableExit = true,
    })
end

local function spawnPoliceVehicle()
    local options = {}
    for model, label in pairs(Config.facilities.vehicles) do
        options[#options + 1] = {
            title = label,
            description = model,
            icon = 'car',
            onSelect = function()
                local result = lib.callback.await(
                    'my_factions:server:spawnPoliceVehicle',
                    false,
                    model
                )
                if not result or not result.success then
                    notifyFacility(result and result.message or 'Nie można pobrać radiowozu.', 'error')
                    return
                end

                local spawn = result.spawn
                if IsAnyVehicleNearPoint(spawn.x, spawn.y, spawn.z, 3.0) then
                    notifyFacility('Miejsce wyjazdu jest zajęte.', 'error')
                    return
                end

                local hash = joaat(result.model)
                if not IsModelInCdimage(hash) or not IsModelAVehicle(hash) then
                    notifyFacility('Model pojazdu jest niedostępny.', 'error')
                    return
                end

                lib.requestModel(hash)
                local vehicle = CreateVehicle(
                    hash,
                    spawn.x,
                    spawn.y,
                    spawn.z,
                    spawn.w,
                    true,
                    true
                )
                SetModelAsNoLongerNeeded(hash)

                if vehicle == 0 or not DoesEntityExist(vehicle) then
                    notifyFacility('Nie udało się utworzyć radiowozu.', 'error')
                    return
                end

                SetVehicleNumberPlateText(vehicle, ('LSPD%02d'):format(math.random(0, 99)))
                SetVehicleOnGroundProperly(vehicle)
                SetVehicleEngineOn(vehicle, true, true, false)
                TaskWarpPedIntoVehicle(PlayerPedId(), vehicle, -1)
            end,
        }
    end

    lib.registerContext({
        id = 'my_factions:policeGarage',
        title = 'Garaż policyjny',
        options = options,
    })
    lib.showContext('my_factions:policeGarage')
end

local function useFacility(pointId, point)
    local result = lib.callback.await('my_factions:server:authorizePoint', false, pointId)
    if not result or not result.success then
        notifyFacility(result and result.message or 'Nie masz dostępu do tego punktu.', 'error')
        return
    end

    if point.shop then
        exports.ox_inventory:openInventory('shop', { type = point.shop })
    elseif point.action == 'wardrobe' then
        openWardrobe()
    elseif point.action == 'garage' then
        spawnPoliceVehicle()
    end
end

CreateThread(function()
    for pointId, point in pairs(Config.facilities.points) do
        exports.ox_target:addSphereZone({
            coords = point.coords,
            radius = 1.0,
            debug = false,
            options = {
                {
                    name = ('my_factions_%s'):format(pointId),
                    icon = point.icon,
                    label = point.label,
                    canInteract = function()
                        return hasLocalAccess(point.role)
                    end,
                    onSelect = function()
                        useFacility(pointId, point)
                    end,
                },
            },
        })
    end
end)
