local memberships = {}

local function getPlayer(source)
    return exports['my_core']:GetPlayer(source)
end

local function isNear(source, coords, radius)
    local ped = GetPlayerPed(source)
    return ped ~= 0 and #(GetEntityCoords(ped) - coords) <= radius
end

local function notify(source, description, kind)
    if source == 0 then
        print(('[my_factions] %s'):format(description))
        return
    end

    TriggerClientEvent('ox_lib:notify', source, {
        title = 'Frakcje',
        description = description,
        type = kind or 'inform',
    })
end

local function getMembership(charId)
    local row = MySQL.single.await(
        'SELECT faction, rank FROM character_factions WHERE char_id = ? LIMIT 1',
        { charId }
    )
    if not row then
        return nil
    end

    local faction = Config.factions[row.faction]
    local rank = tonumber(row.rank)
    if not faction or not rank or not faction.ranks[rank] then
        return nil
    end

    return {
        name = row.faction,
        label = faction.label,
        rank = rank,
        rankLabel = faction.ranks[rank],
    }
end

local function loadMembership(source, player)
    memberships[source] = getMembership(player.id)
    TriggerClientEvent('my_factions:client:update', source, memberships[source])
end

local function hasFacilityAccess(source, role)
    local membership = memberships[source]
    return membership ~= nil and membership.name == role
end

local function isNearFacilityPoint(source, point)
    return point and isNear(source, point.coords, Config.facilities.accessRadius)
end

local function getShopPoint(shopType)
    for _, point in pairs(Config.facilities.points) do
        if point.shop == shopType then
            return point
        end
    end
end

AddEventHandler('my_core:server:characterLoaded', loadMembership)

CreateThread(function()
    Wait(1000)

    for _, playerId in ipairs(GetPlayers()) do
        local source = tonumber(playerId)
        local player = source and getPlayer(source)
        if player then
            loadMembership(source, player)
        end
    end
end)

exports('GetFaction', function(source)
    return memberships[source]
end)

exports('SetFaction', function(source, factionName, rank)
    local player = getPlayer(source)
    if not player then
        return false
    end

    if factionName == nil or factionName == 'none' then
        MySQL.update.await('DELETE FROM character_factions WHERE char_id = ?', { player.id })
        memberships[source] = nil
        TriggerClientEvent('my_factions:client:update', source, nil)
        return true
    end

    local faction = type(factionName) == 'string' and Config.factions[factionName]
    if not faction or type(rank) ~= 'number' or rank ~= math.floor(rank)
        or not faction.ranks[rank] then
        return false
    end

    MySQL.update.await(
        'INSERT INTO character_factions (char_id, faction, rank) VALUES (?, ?, ?) ON DUPLICATE KEY UPDATE faction = VALUES(faction), rank = VALUES(rank)',
        { player.id, factionName, rank }
    )

    memberships[source] = {
        name = factionName,
        label = faction.label,
        rank = rank,
        rankLabel = faction.ranks[rank],
    }
    TriggerClientEvent('my_factions:client:update', source, memberships[source])
    return true
end)

lib.callback.register('my_factions:server:getMembership', function(source)
    if not getPlayer(source) then
        return { success = false }
    end

    return { success = true, membership = memberships[source] }
end)

lib.callback.register('my_factions:server:authorizePoint', function(source, pointId)
    local point = type(pointId) == 'string' and Config.facilities.points[pointId]
    if not point or not hasFacilityAccess(source, point.role) then
        return { success = false, message = 'Nie masz uprawnień do tej służby.' }
    end

    if not isNearFacilityPoint(source, point) then
        return { success = false, message = 'Podejdź do punktu służbowego.' }
    end

    return { success = true }
end)

lib.callback.register('my_factions:server:spawnPoliceVehicle', function(source, model)
    local point = Config.facilities.points.police_garage
    if type(model) ~= 'string' or not Config.facilities.vehicles[model]
        or not hasFacilityAccess(source, 'police')
        or not isNearFacilityPoint(source, point) then
        return { success = false, message = 'Nie możesz pobrać tego radiowozu.' }
    end

    return {
        success = true,
        model = model,
        spawn = point.spawn,
    }
end)

exports.ox_inventory:registerHook('openShop', function(payload)
    local point = getShopPoint(payload.shopType)
    if not point then
        return
    end

    return hasFacilityAccess(payload.source, point.role)
        and isNearFacilityPoint(payload.source, point)
end)

exports.ox_inventory:registerHook('buyItem', function(payload)
    local point = getShopPoint(payload.shopType)
    if not point then
        return
    end

    local source = payload.source
    if not hasFacilityAccess(source, point.role) or not isNearFacilityPoint(source, point) then
        return false
    end

    if payload.shopType == 'PoliceArmoury' and payload.itemName == 'WEAPON_CARBINERIFLE' then
        local membership = memberships[source]
        local factionRank = membership and membership.name == 'police' and membership.rank or 0
        if factionRank < 3 then
            return false
        end
    end
end)

lib.addCommand('setfaction', {
    help = 'Ustaw frakcję postaci',
    restricted = true,
    params = {
        { name = 'player', type = 'number', help = 'ID gracza' },
        { name = 'faction', type = 'string', help = 'Nazwa frakcji lub none' },
        { name = 'rank', type = 'number', help = 'Stopień frakcji (0 przy none)' },
    },
}, function(source, args)
    local target = math.floor(args.player)
    local rank = math.floor(args.rank)

    if not GetPlayerName(target) then
        notify(source, 'Nie znaleziono gracza.', 'error')
        return
    end

    if not exports['my_factions']:SetFaction(target, args.faction, rank) then
        notify(source, 'Nieprawidłowa frakcja lub stopień.', 'error')
        return
    end

    notify(source, ('Zaktualizowano frakcję gracza %s.'):format(target), 'success')
    if args.faction ~= 'none' then
        notify(target, ('Ustawiono frakcję: %s.'):format(args.faction), 'success')
    end
end)

AddEventHandler('playerDropped', function()
    memberships[source] = nil
end)
