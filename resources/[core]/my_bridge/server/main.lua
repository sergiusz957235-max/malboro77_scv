local registeredInventories = {}

local function getPlayer(source)
    return exports['my_core']:GetPlayer(source)
end

local function getInventoryId(player)
    return ('character_%s'):format(player.id)
end

local function registerCharacterInventory(source, player)
    local inventoryId = getInventoryId(player)

    if not registeredInventories[inventoryId] then
        exports.ox_inventory:RegisterStash(
            inventoryId,
            ('%s %s'):format(player.firstname, player.lastname),
            Config.characterInventory.slots,
            Config.characterInventory.weight,
            false
        )
        registeredInventories[inventoryId] = true
    end

    TriggerClientEvent('my_bridge:client:inventoryReady', source, inventoryId)
end

AddEventHandler('my_core:server:characterLoaded', registerCharacterInventory)

CreateThread(function()
    Wait(1000)

    for _, playerId in ipairs(GetPlayers()) do
        local source = tonumber(playerId)
        local player = source and getPlayer(source)
        if player then
            registerCharacterInventory(source, player)
        end
    end
end)

local function isNearClothingStore(source, storeIndex)
    local store = Config.clothingStores[storeIndex]
    if not store then
        return false
    end

    local ped = GetPlayerPed(source)
    if ped == 0 then
        return false
    end

    return #(GetEntityCoords(ped) - store.coords) <= store.radius + 2.0
end

lib.callback.register('my_bridge:server:purchaseClothingAccess', function(source, storeIndex)
    if type(storeIndex) ~= 'number' or storeIndex ~= math.floor(storeIndex)
        or not getPlayer(source) or not isNearClothingStore(source, storeIndex) then
        return { success = false, message = 'Nie możesz otworzyć tego sklepu.' }
    end

    if not exports['my_core']:RemoveMoney(source, Config.cashAccount, Config.clothingPrice) then
        return { success = false, message = 'Nie masz wystarczającej ilości gotówki.' }
    end

    TriggerClientEvent('my_bridge:client:openClothingEditor', source)
    return { success = true }
end)

lib.callback.register('my_bridge:server:saveAppearance', function(source, appearance)
    if type(appearance) ~= 'table' or not getPlayer(source) then
        return { success = false, message = 'Nie udało się zapisać wyglądu.' }
    end

    local success = exports['my_core']:SetSkin(source, appearance)
    if not success then
        return { success = false, message = 'Nie udało się zapisać wyglądu w bazie.' }
    end

    return { success = true }
end)

RegisterCommand(Config.inventoryCommand, function(source)
    if source == 0 then
        return
    end

    local player = getPlayer(source)
    if not player then
        TriggerClientEvent('ox_lib:notify', source, {
            title = 'Ekwipunek',
            description = 'Postać nie jest załadowana.',
            type = 'error',
        })
        return
    end

    registerCharacterInventory(source, player)
    exports.ox_inventory:forceOpenInventory(source, 'stash', getInventoryId(player))
end, false)

exports('GetCharacterInventoryId', function(source)
    local player = getPlayer(source)
    return player and getInventoryId(player) or nil
end)
