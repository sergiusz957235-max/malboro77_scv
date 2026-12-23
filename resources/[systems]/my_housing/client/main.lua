local houseZones = {}
local houseBlips = {}
local interiorZones = {}
local mloZones = {}
local mloAccess = {}
local mloDoorStates = {}
local registeredDoors = {}
local appliedDoorStates = {}
local currentHouse

local function notify(description, kind)
    lib.notify({
        title = 'Mieszkania',
        description = description,
        type = kind or 'inform',
    })
end

local function customizeWardrobe()
    exports['illenium-appearance']:startPlayerCustomization(function(appearance)
        if not appearance then
            return
        end

        local result = lib.callback.await('my_bridge:server:saveAppearance', false, appearance)
        if not result or not result.success then
            notify(result and result.message or 'Nie udało się zapisać wyglądu.', 'error')
            return
        end

        notify('Wygląd został zapisany.', 'success')
    end, {
        components = true,
        props = true,
        enableExit = true,
    })
end

local function openWardrobe(houseId)
    if houseId then
        local result = lib.callback.await(
            'my_housing:server:canUseMloFeature',
            false,
            houseId,
            'wardrobeCoords'
        )
        if not result or not result.success then
            notify(result and result.message or 'Nie masz dostępu do tej szafy.', 'error')
            return
        end
    end

    customizeWardrobe()
end

local function clearInteriorZones()
    for key, zoneId in pairs(interiorZones) do
        exports.ox_target:removeZone(zoneId)
        interiorZones[key] = nil
    end
end

local function openStorage(houseId)
    local result = lib.callback.await('my_housing:server:openStorage', false, houseId or currentHouse)
    if not result or not result.success then
        notify(result and result.message or 'Nie udało się otworzyć schowka.', 'error')
    end
end

local function exitHouse()
    local result = lib.callback.await('my_housing:server:exitHouse', false, currentHouse)
    if not result or not result.success then
        notify(result and result.message or 'Nie udało się opuścić lokalu.', 'error')
    end
end

local function addInteriorZones()
    clearInteriorZones()
    interiorZones.exit = exports.ox_target:addSphereZone({
        coords = Config.interior.exit,
        radius = 1.0,
        debug = Config.debug,
        options = {
            {
                name = 'my_housing_exit',
                icon = 'fa-solid fa-door-open',
                label = 'Wyjdź z mieszkania',
                onSelect = exitHouse,
            },
        },
    })
    interiorZones.storage = exports.ox_target:addSphereZone({
        coords = Config.interior.storage,
        radius = 1.0,
        debug = Config.debug,
        options = {
            {
                name = 'my_housing_storage',
                icon = 'fa-solid fa-box-open',
                label = 'Otwórz prywatny schowek',
                onSelect = function()
                    openStorage()
                end,
            },
        },
    })
    interiorZones.wardrobe = exports.ox_target:addSphereZone({
        coords = Config.interior.wardrobe,
        radius = 1.0,
        debug = Config.debug,
        options = {
            {
                name = 'my_housing_wardrobe',
                icon = 'fa-solid fa-shirt',
                label = 'Otwórz szafę',
                onSelect = function()
                    openWardrobe()
                end,
            },
        },
    })
end

local function refreshMloAccess()
    local result = lib.callback.await('my_housing:server:getMloAccess', false)
    if result and result.success then
        mloAccess = result.houses or {}
    end
end

local function addMloZones()
    for _, house in ipairs(Config.houses) do
        if house.isMLO then
            mloZones[house.id] = {
                storage = exports.ox_target:addSphereZone({
                    coords = house.stashCoords,
                    radius = 1.0,
                    debug = Config.debug,
                    options = {
                        {
                            name = ('my_housing_%s_storage'):format(house.id),
                            icon = 'fa-solid fa-box-open',
                            label = 'Otwórz prywatny schowek',
                            canInteract = function()
                                return mloAccess[house.id] ~= nil
                            end,
                            onSelect = function()
                                openStorage(house.id)
                            end,
                        },
                    },
                }),
                wardrobe = exports.ox_target:addSphereZone({
                    coords = house.wardrobeCoords,
                    radius = 1.0,
                    debug = Config.debug,
                    options = {
                        {
                            name = ('my_housing_%s_wardrobe'):format(house.id),
                            icon = 'fa-solid fa-shirt',
                            label = 'Otwórz szafę',
                            canInteract = function()
                                return mloAccess[house.id] ~= nil
                            end,
                            onSelect = function()
                                openWardrobe(house.id)
                            end,
                        },
                    },
                }),
            }
        end
    end
end

local function applyMloDoorStates()
    local playerCoords = GetEntityCoords(PlayerPedId())
    local objects = GetGamePool('CObject')

    for _, house in ipairs(Config.houses) do
        if house.isMLO and #(playerCoords - house.doorCoords) <= 50.0 then
            local closestObject
            local closestDistance = 2.0

            for _, object in ipairs(objects) do
                if DoesEntityExist(object) then
                    local distance = #(GetEntityCoords(object) - house.doorCoords)
                    if distance < closestDistance then
                        closestObject = object
                        closestDistance = distance
                    end
                end
            end

            if closestObject then
                local doorHash = GetHashKey(('my_housing_%s'):format(house.id))
                if not registeredDoors[house.id] then
                    AddDoorToSystem(
                        doorHash,
                        GetEntityModel(closestObject),
                        house.doorCoords.x,
                        house.doorCoords.y,
                        house.doorCoords.z,
                        false,
                        false,
                        false
                    )
                    registeredDoors[house.id] = true
                end

                local locked = mloDoorStates[house.id] ~= false
                if appliedDoorStates[house.id] ~= locked then
                    DoorSystemSetDoorState(doorHash, locked and 1 or 0, false, true)
                    appliedDoorStates[house.id] = locked
                end
            end
        end
    end
end

RegisterNetEvent('my_housing:client:refreshMloAccess', function()
    if source == 65535 then
        refreshMloAccess()
    end
end)

RegisterNetEvent('my_housing:client:setMloDoorState', function(houseId, locked)
    if source ~= 65535 or type(houseId) ~= 'string' or type(locked) ~= 'boolean' then
        return
    end

    mloDoorStates[houseId] = locked
    appliedDoorStates[houseId] = nil
end)

local function enterHouse(houseId, coords)
    local coordsType = type(coords)
    if source ~= 65535 or type(houseId) ~= 'string'
        or (coordsType ~= 'table' and coordsType ~= 'vector4') then
        return
    end

    currentHouse = houseId
    local ped = PlayerPedId()
    SetEntityCoordsNoOffset(ped, coords.x, coords.y, coords.z, false, false, false)
    SetEntityHeading(ped, coords.w or 0.0)
    addInteriorZones()
end

local function leaveHouse(coords)
    local coordsType = type(coords)
    if source ~= 65535 or (coordsType ~= 'table' and coordsType ~= 'vector4') then
        return
    end

    clearInteriorZones()
    currentHouse = nil
    local ped = PlayerPedId()
    SetEntityCoordsNoOffset(ped, coords.x, coords.y, coords.z, false, false, false)
    SetEntityHeading(ped, coords.w or 0.0)
end

RegisterNetEvent('my_housing:client:enterHouse', enterHouse)
RegisterNetEvent('my_housing:client:exitHouse', leaveHouse)

local function openHouseMenu(house)
    local result = lib.callback.await('my_housing:server:getHouseStatus', false, house.id)
    if not result or not result.success then
        notify(result and result.message or 'Nie udało się sprawdzić lokalu.', 'error')
        return
    end

    local options = {}
    if result.ownedByPlayer then
        if house.isMLO then
            options[#options + 1] = {
                title = result.doorLocked and 'Otwórz zamek drzwi' or 'Zamknij zamek drzwi',
                icon = result.doorLocked and 'lock-open' or 'lock',
                onSelect = function()
                    local toggle = lib.callback.await('my_housing:server:toggleMloDoor', false, house.id)
                    if not toggle or not toggle.success then
                        notify(toggle and toggle.message or 'Nie udało się zmienić zamka.', 'error')
                        return
                    end

                    notify(toggle.locked and 'Drzwi zostały zamknięte.' or 'Drzwi zostały otwarte.', 'success')
                end,
            }
            options[#options + 1] = {
                title = 'Zarządzaj kluczami',
                icon = 'key',
                onSelect = function()
                    local result = lib.callback.await(
                        'my_housing:server:getMloKeyCandidates',
                        false,
                        house.id
                    )
                    if not result or not result.success then
                        notify(result and result.message or 'Nie udało się pobrać listy graczy.', 'error')
                        return
                    end

                    local keyOptions = {}
                    for _, candidate in ipairs(result.players) do
                        local selectedCandidate = candidate
                        keyOptions[#keyOptions + 1] = {
                            title = ('%s (%s)'):format(selectedCandidate.name, selectedCandidate.serverId),
                            description = selectedCandidate.hasKey and 'Odbierz klucz' or 'Nadaj klucz',
                            icon = 'key',
                            onSelect = function()
                                local action = selectedCandidate.hasKey and 'revoke' or 'grant'
                                local updated = lib.callback.await(
                                    'my_housing:server:manageMloKey',
                                    false,
                                    house.id,
                                    selectedCandidate.serverId,
                                    action
                                )
                                if not updated or not updated.success then
                                    notify(updated and updated.message or 'Nie udało się zmienić klucza.', 'error')
                                    return
                                end

                                notify(
                                    updated.granted and 'Nadano klucz do willi.' or 'Odebrano klucz do willi.',
                                    'success'
                                )
                                openHouseMenu(house)
                            end,
                        }
                    end

                    if #keyOptions == 0 then
                        keyOptions[1] = {
                            title = 'Brak pobliskich graczy',
                            disabled = true,
                        }
                    end

                    local keyMenuId = ('my_housing:keys:%s'):format(house.id)
                    lib.registerContext({
                        id = keyMenuId,
                        title = 'Klucze do willi',
                        menu = ('my_housing:house:%s'):format(house.id),
                        options = keyOptions,
                    })
                    lib.showContext(keyMenuId)
                end,
            }
        else
            options[#options + 1] = {
                title = 'Wejdź do mieszkania',
                description = 'Prywatny schowek i szafa na ubrania',
                icon = 'door-open',
                onSelect = function()
                    local entered = lib.callback.await('my_housing:server:enterHouse', false, house.id)
                    if not entered or not entered.success then
                        notify(entered and entered.message or 'Nie udało się wejść do lokalu.', 'error')
                    end
                end,
            }
        end
    elseif result.owned then
        options[#options + 1] = {
            title = 'Lokal jest zajęty',
            description = ('Właściciel: %s'):format(result.owner or 'nieznany'),
            icon = 'lock',
            disabled = true,
        }
    elseif result.canBuy then
        options[#options + 1] = {
            title = ('Kup lokal za $%s'):format(house.price),
            description = house.label,
            icon = 'key',
            onSelect = function()
                local answer = lib.alertDialog({
                    header = 'Zakup mieszkania',
                    content = ('Czy chcesz kupić **%s** za **$%s**?'):format(house.label, house.price),
                    centered = true,
                    cancel = true,
                })
                if answer ~= 'confirm' then
                    return
                end

                local purchase = lib.callback.await('my_housing:server:purchaseHouse', false, house.id)
                if not purchase or not purchase.success then
                    notify(purchase and purchase.message or 'Nie udało się kupić lokalu.', 'error')
                    return
                end

                notify(('Kupiono %s.'):format(purchase.label), 'success')
                refreshMloAccess()
            end,
        }
    else
        options[#options + 1] = {
            title = 'Masz już własne mieszkanie',
            icon = 'house',
            disabled = true,
        }
    end

    local contextId = ('my_housing:house:%s'):format(house.id)
    lib.registerContext({
        id = contextId,
        title = house.label,
        options = options,
    })
    lib.showContext(contextId)
end

CreateThread(function()
    for index, house in ipairs(Config.houses) do
        local coords = house.isMLO and house.doorCoords
            or vector3(house.coords.x, house.coords.y, house.coords.z)
        houseZones[index] = exports.ox_target:addSphereZone({
            coords = coords,
            radius = Config.targetRadius,
            debug = Config.debug,
            options = {
                {
                    name = ('my_housing_%s'):format(house.id),
                    icon = 'fa-solid fa-house',
                    label = ('%s • $%s'):format(house.label, house.price),
                    onSelect = function()
                        openHouseMenu(house)
                    end,
                },
            },
        })

        local blip = AddBlipForCoord(coords.x, coords.y, coords.z)
        SetBlipSprite(blip, 40)
        SetBlipColour(blip, 47)
        SetBlipScale(blip, 0.65)
        SetBlipAsShortRange(blip, true)
        BeginTextCommandSetBlipName('STRING')
        AddTextComponentString(house.label)
        EndTextCommandSetBlipName(blip)
        houseBlips[#houseBlips + 1] = blip
    end

    addMloZones()
    refreshMloAccess()
    local doorStates = lib.callback.await('my_housing:server:getMloDoorStates', false)
    if doorStates and doorStates.success then
        mloDoorStates = doorStates.houses or {}
    end
    local nextAccessRefresh = GetGameTimer() + 30000
    while true do
        Wait(1000)
        applyMloDoorStates()

        if GetGameTimer() >= nextAccessRefresh then
            refreshMloAccess()
            nextAccessRefresh = GetGameTimer() + 30000
        end
    end
end)

AddEventHandler('onResourceStop', function(resourceName)
    if resourceName ~= GetCurrentResourceName() then
        return
    end

    clearInteriorZones()
    for _, zones in pairs(mloZones) do
        exports.ox_target:removeZone(zones.storage)
        exports.ox_target:removeZone(zones.wardrobe)
    end
    for _, zoneId in pairs(houseZones) do
        exports.ox_target:removeZone(zoneId)
    end
    for _, blip in ipairs(houseBlips) do
        RemoveBlip(blip)
    end
    for houseId in pairs(registeredDoors) do
        RemoveDoorFromSystem(GetHashKey(('my_housing_%s'):format(houseId)))
    end
end)
