local housesById = {}
local houseIndices = {}
local activeHouses = {}
local registeredStashes = {}
local pendingHouses = {}
local pendingOwners = {}
local mloDoorStates = {}

for index, house in ipairs(Config.houses) do
    housesById[house.id] = house
    houseIndices[house.id] = index
end

local function getPlayer(source)
    return exports['my_core']:GetPlayer(source)
end

local function isNear(source, coords, radius)
    local ped = GetPlayerPed(source)
    return ped ~= 0 and #(GetEntityCoords(ped) - coords) <= radius
end

local function isNearHouse(source, house)
    local coords = house.isMLO and house.doorCoords
        or vector3(house.coords.x, house.coords.y, house.coords.z)
    return isNear(source, coords, Config.houseAccessRadius)
end

local function getHouseOwner(houseId)
    return MySQL.single.await(
        'SELECT h.char_id, c.firstname, c.lastname FROM player_houses h JOIN characters c ON c.id = h.char_id WHERE h.house_id = ? LIMIT 1',
        { houseId }
    )
end

local function ownsHouse(source, houseId)
    local player = getPlayer(source)
    if not player then
        return false
    end

    local owner = MySQL.scalar.await(
        'SELECT char_id FROM player_houses WHERE house_id = ? LIMIT 1',
        { houseId }
    )
    return tonumber(owner) == player.id
end

local function hasHouseAccess(source, houseId)
    local player = getPlayer(source)
    if not player then
        return false
    end

    if ownsHouse(source, houseId) then
        return true
    end

    local keyOwner = MySQL.scalar.await(
        'SELECT char_id FROM player_house_keys WHERE house_id = ? AND char_id = ? LIMIT 1',
        { houseId, player.id }
    )
    return tonumber(keyOwner) == player.id
end

local function canUseMloFeature(source, houseId, feature)
    local house = housesById[houseId]
    local coords = house and house[feature]
    return house and house.isMLO and coords
        and hasHouseAccess(source, houseId)
        and isNear(source, coords, Config.interiorAccessRadius)
end

lib.callback.register('my_housing:server:getHouseStatus', function(source, houseId)
    local house = type(houseId) == 'string' and housesById[houseId]
    local player = getPlayer(source)
    if not house or not player or not isNearHouse(source, house) then
        return { success = false, message = 'Podejdź do wejścia, aby sprawdzić lokal.' }
    end

    local owner = getHouseOwner(houseId)
    local ownedHouse = MySQL.scalar.await(
        'SELECT house_id FROM player_houses WHERE char_id = ? LIMIT 1',
        { player.id }
    )

    local status = {
        success = true,
        owned = owner ~= nil,
        ownedByPlayer = owner and tonumber(owner.char_id) == player.id or false,
        canBuy = not ownedHouse,
        owner = owner and ('%s %s'):format(owner.firstname, owner.lastname) or nil,
    }
    if house.isMLO then
        status.doorLocked = mloDoorStates[houseId] ~= false
    end
    return status
end)

lib.callback.register('my_housing:server:getMloDoorStates', function()
    local states = {}
    for houseId, house in pairs(housesById) do
        if house.isMLO then
            states[houseId] = mloDoorStates[houseId] ~= false
        end
    end

    return { success = true, houses = states }
end)

lib.callback.register('my_housing:server:getMloAccess', function(source)
    local player = getPlayer(source)
    if not player then
        return { success = false, message = 'Nie znaleziono postaci gracza.' }
    end

    local access = {}
    local rows = MySQL.query.await(
        [[
            SELECT h.house_id, h.char_id = ? AS is_owner, k.char_id IS NOT NULL AS has_key
            FROM player_houses h
            LEFT JOIN player_house_keys k ON k.house_id = h.house_id AND k.char_id = ?
            WHERE h.char_id = ? OR k.char_id = ?
        ]],
        { player.id, player.id, player.id, player.id }
    )

    for _, row in ipairs(rows) do
        local house = housesById[row.house_id]
        if house and house.isMLO then
            access[row.house_id] = {
                owner = tonumber(row.is_owner) == 1,
                hasKey = tonumber(row.has_key) == 1,
            }
        end
    end

    return { success = true, houses = access }
end)

lib.callback.register('my_housing:server:toggleMloDoor', function(source, houseId)
    local house = type(houseId) == 'string' and housesById[houseId]
    if not house or not house.isMLO or not ownsHouse(source, houseId)
        or not isNear(source, house.doorCoords, Config.houseAccessRadius) then
        return { success = false, message = 'Tylko właściciel przy wejściu może obsługiwać zamek.' }
    end

    local locked = mloDoorStates[houseId] == false
    mloDoorStates[houseId] = locked
    TriggerClientEvent('my_housing:client:setMloDoorState', -1, houseId, locked)
    return { success = true, locked = locked }
end)

lib.callback.register('my_housing:server:getMloKeyCandidates', function(source, houseId)
    local house = type(houseId) == 'string' and housesById[houseId]
    if not house or not house.isMLO or not ownsHouse(source, houseId)
        or not isNear(source, house.doorCoords, Config.houseAccessRadius) then
        return { success = false, message = 'Tylko właściciel przy wejściu może zarządzać kluczami.' }
    end

    local players = {}
    for _, playerSource in ipairs(GetPlayers()) do
        local targetSource = tonumber(playerSource)
        if targetSource and targetSource ~= source
            and isNear(targetSource, house.doorCoords, Config.keyAccessRadius) then
            local target = getPlayer(targetSource)
            if target then
                local hasKey = MySQL.scalar.await(
                    'SELECT char_id FROM player_house_keys WHERE house_id = ? AND char_id = ? LIMIT 1',
                    { houseId, target.id }
                )
                players[#players + 1] = {
                    serverId = targetSource,
                    name = ('%s %s'):format(target.firstname, target.lastname),
                    hasKey = tonumber(hasKey) == target.id,
                }
            end
        end
    end

    return { success = true, players = players }
end)

lib.callback.register('my_housing:server:manageMloKey', function(source, houseId, targetSource, action)
    local house = type(houseId) == 'string' and housesById[houseId]
    targetSource = tonumber(targetSource)
    local target = targetSource and getPlayer(targetSource)
    if not house or not house.isMLO or not ownsHouse(source, houseId)
        or not isNear(source, house.doorCoords, Config.houseAccessRadius)
        or not target or targetSource == source
        or not isNear(targetSource, house.doorCoords, Config.keyAccessRadius)
        or (action ~= 'grant' and action ~= 'revoke') then
        return { success = false, message = 'Nie można zmienić klucza dla tego gracza.' }
    end

    local existingKey = MySQL.scalar.await(
        'SELECT char_id FROM player_house_keys WHERE house_id = ? AND char_id = ? LIMIT 1',
        { houseId, target.id }
    )
    if action == 'grant' and not existingKey then
        MySQL.insert.await(
            'INSERT INTO player_house_keys (house_id, char_id) VALUES (?, ?)',
            { houseId, target.id }
        )
    elseif action == 'revoke' and existingKey then
        MySQL.update.await(
            'DELETE FROM player_house_keys WHERE house_id = ? AND char_id = ?',
            { houseId, target.id }
        )
    end

    local granted = action == 'grant'
    TriggerClientEvent('my_housing:client:refreshMloAccess', targetSource)
    return { success = true, granted = granted }
end)

lib.callback.register('my_housing:server:purchaseHouse', function(source, houseId)
    local house = type(houseId) == 'string' and housesById[houseId]
    local player = getPlayer(source)
    if not house or not player or not isNearHouse(source, house) then
        return { success = false, message = 'Nie możesz kupić tego lokalu tutaj.' }
    end

    if pendingHouses[houseId] or pendingOwners[player.id] then
        return { success = false, message = 'Zakup lokalu jest już przetwarzany.' }
    end

    if player.cash < house.price then
        return { success = false, message = 'Nie masz wystarczającej ilości gotówki.' }
    end

    pendingHouses[houseId] = source
    pendingOwners[player.id] = houseId

    if getHouseOwner(houseId) then
        pendingHouses[houseId] = nil
        pendingOwners[player.id] = nil
        return { success = false, message = 'Ten lokal jest już zajęty.' }
    end

    local ownedHouse = MySQL.scalar.await(
        'SELECT house_id FROM player_houses WHERE char_id = ? LIMIT 1',
        { player.id }
    )
    if ownedHouse then
        pendingHouses[houseId] = nil
        pendingOwners[player.id] = nil
        return { success = false, message = 'Możesz posiadać tylko jeden lokal.' }
    end

    local insertId = MySQL.insert.await(
        'INSERT INTO player_houses (house_id, char_id) VALUES (?, ?)',
        { houseId, player.id }
    )
    if insertId == nil or insertId == false then
        pendingHouses[houseId] = nil
        pendingOwners[player.id] = nil
        return { success = false, message = 'Nie udało się zapisać właściciela lokalu.' }
    end

    if not exports['my_core']:RemoveMoney(source, 'cash', house.price, ('Zakup: %s'):format(house.label)) then
        MySQL.update.await('DELETE FROM player_houses WHERE house_id = ? AND char_id = ?', { houseId, player.id })
        pendingHouses[houseId] = nil
        pendingOwners[player.id] = nil
        return { success = false, message = 'Nie udało się pobrać pieniędzy za lokal.' }
    end

    pendingHouses[houseId] = nil
    pendingOwners[player.id] = nil
    exports['my_core']:SendDiscordLog(
        'economy',
        'Zakup mieszkania',
        ('%s (ID %s) kupił %s za $%s.'):format(
            GetPlayerName(source) or 'Nieznany gracz',
            source,
            house.label,
            house.price
        )
    )

    return { success = true, label = house.label }
end)

lib.callback.register('my_housing:server:enterHouse', function(source, houseId)
    local house = type(houseId) == 'string' and housesById[houseId]
    if not house or house.isMLO or activeHouses[source] or not getPlayer(source)
        or not isNearHouse(source, house) or not ownsHouse(source, houseId) then
        return { success = false, message = 'Nie masz dostępu do tego lokalu.' }
    end

    local bucket = Config.routingBucketBase + houseIndices[houseId]
    activeHouses[source] = {
        houseId = houseId,
        bucket = bucket,
        returnBucket = GetPlayerRoutingBucket(source),
    }
    SetPlayerRoutingBucket(source, bucket)
    TriggerClientEvent('my_housing:client:enterHouse', source, houseId, Config.interior.entry)
    return { success = true }
end)

lib.callback.register('my_housing:server:openStorage', function(source, houseId)
    local house = type(houseId) == 'string' and housesById[houseId]
    if house and house.isMLO then
        if not canUseMloFeature(source, houseId, 'stashCoords') then
            return { success = false, message = 'Nie masz dostępu do tego schowka.' }
        end
    else
        local activeHouse = activeHouses[source]
        local player = getPlayer(source)
        if not activeHouse or activeHouse.houseId ~= houseId or not player
            or GetPlayerRoutingBucket(source) ~= activeHouse.bucket
            or not isNear(source, Config.interior.storage, Config.interiorAccessRadius)
            or not ownsHouse(source, houseId) then
            return { success = false, message = 'Nie masz dostępu do tego schowka.' }
        end
    end

    local stashId = ('my_housing_%s'):format(houseId)
    if not registeredStashes[stashId] then
        exports.ox_inventory:RegisterStash(
            stashId,
            ('Schowek: %s'):format(house.label),
            Config.interior.storageSlots,
            Config.interior.storageWeight,
            false
        )
        registeredStashes[stashId] = true
    end

    exports.ox_inventory:forceOpenInventory(source, 'stash', stashId)
    return { success = true }
end)

lib.callback.register('my_housing:server:canUseMloFeature', function(source, houseId, feature)
    if feature ~= 'stashCoords' and feature ~= 'wardrobeCoords' then
        return { success = false, message = 'Nieprawidłowy punkt interakcji.' }
    end

    if not canUseMloFeature(source, houseId, feature) then
        return { success = false, message = 'Nie masz dostępu do tego punktu.' }
    end

    return { success = true }
end)

lib.callback.register('my_housing:server:exitHouse', function(source, houseId)
    local activeHouse = activeHouses[source]
    local house = housesById[houseId]
    if not activeHouse or activeHouse.houseId ~= houseId or not house
        or GetPlayerRoutingBucket(source) ~= activeHouse.bucket
        or not isNear(source, Config.interior.exit, Config.interiorAccessRadius) then
        return { success = false, message = 'Nie możesz teraz opuścić lokalu.' }
    end

    SetPlayerRoutingBucket(source, activeHouse.returnBucket)
    activeHouses[source] = nil
    TriggerClientEvent('my_housing:client:exitHouse', source, house.coords)
    return { success = true }
end)

AddEventHandler('playerDropped', function()
    local source = source
    activeHouses[source] = nil

    for houseId, owner in pairs(pendingHouses) do
        if owner == source then
            pendingHouses[houseId] = nil
        end
    end

    for charId, houseId in pairs(pendingOwners) do
        if pendingHouses[houseId] == nil then
            pendingOwners[charId] = nil
        end
    end
end)

AddEventHandler('onResourceStop', function(resourceName)
    if resourceName ~= GetCurrentResourceName() then
        return
    end

    for source, activeHouse in pairs(activeHouses) do
        SetPlayerRoutingBucket(source, activeHouse.returnBucket)
        local house = housesById[activeHouse.houseId]
        if house then
            TriggerClientEvent('my_housing:client:exitHouse', source, house.coords)
        end
    end
end)
