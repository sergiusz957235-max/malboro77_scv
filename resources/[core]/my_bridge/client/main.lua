local editorOpen = false
local targetZones = {}

local function saveAppearance(appearance)
    if type(appearance) ~= 'table' then
        return false
    end

    local result = lib.callback.await('my_bridge:server:saveAppearance', false, appearance)
    if not result or not result.success then
        lib.notify({
            title = 'Wygląd',
            description = result and result.message or 'Nie udało się zapisać wyglądu.',
            type = 'error',
        })
        return false
    end

    lib.notify({
        title = 'Wygląd',
        description = 'Wygląd został zapisany.',
        type = 'success',
    })
    return true
end

local function openAppearanceEditor(options)
    if editorOpen then
        return
    end

    if GetResourceState('illenium-appearance') ~= 'started' then
        lib.notify({
            title = 'Wygląd',
            description = 'Zasób illenium-appearance nie jest uruchomiony.',
            type = 'error',
        })
        return
    end

    editorOpen = true
    exports['illenium-appearance']:startPlayerCustomization(function(appearance)
        editorOpen = false
        if appearance then
            saveAppearance(appearance)
        end
    end, options)
end

AddEventHandler('my_core:client:characterLoaded', function(player)
    if player.skin then
        exports['illenium-appearance']:setPlayerAppearance(player.skin)
        return
    end

    openAppearanceEditor(Config.creationEditor)
end)

RegisterCommand(Config.appearanceCommand, function()
    openAppearanceEditor(Config.clothingEditor)
end, false)

RegisterNetEvent('my_bridge:client:openClothingEditor', function()
    lib.notify({
        title = 'Sklep odzieżowy',
        description = ('$%s pobrano z gotówki za otwarcie menu.'):format(Config.clothingPrice),
        type = 'inform',
    })
    openAppearanceEditor(Config.clothingEditor)
end)

RegisterNetEvent('my_bridge:client:inventoryReady', function(inventoryId)
    LocalPlayer.state:set('my_core:inventoryId', inventoryId, true)
end)

CreateThread(function()
    for storeIndex, store in ipairs(Config.clothingStores) do
        lib.zones.sphere({
            coords = store.coords,
            radius = Config.storeZoneRadius,
            debug = Config.debug,
            onEnter = function()
                if targetZones[storeIndex] then
                    return
                end

                targetZones[storeIndex] = exports.ox_target:addSphereZone({
                    coords = store.coords,
                    radius = Config.targetRadius,
                    debug = Config.debug,
                    options = {
                        {
                            name = ('my_bridge_clothing_%s'):format(storeIndex),
                            icon = 'fa-solid fa-shirt',
                            label = ('Otwórz sklep odzieżowy ($%s)'):format(Config.clothingPrice),
                            onSelect = function()
                                local result = lib.callback.await(
                                    'my_bridge:server:purchaseClothingAccess',
                                    false,
                                    storeIndex
                                )

                                if not result or not result.success then
                                    lib.notify({
                                        title = 'Sklep odzieżowy',
                                        description = result and result.message or 'Nie udało się otworzyć sklepu.',
                                        type = 'error',
                                    })
                                end
                            end,
                        },
                    },
                })
            end,
            onExit = function()
                local zoneId = targetZones[storeIndex]
                if zoneId then
                    exports.ox_target:removeZone(zoneId)
                    targetZones[storeIndex] = nil
                end
            end,
        })
    end
end)
