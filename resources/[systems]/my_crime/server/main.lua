local function getPlayer(source)
    return exports['my_core']:GetPlayer(source)
end

local function notify(source, title, description, kind)
    if source == 0 then
        print(('[my_crime] %s'):format(description))
        return
    end

    TriggerClientEvent('ox_lib:notify', source, {
        title = title,
        description = description,
        type = kind or 'inform',
    })
end

local function trim(value)
    return value:match('^%s*(.-)%s*$')
end

local function addCrime(source, crimeName, severity, description)
    local player = getPlayer(source)
    local crime = type(crimeName) == 'string' and Config.crimes[crimeName]
    if not player or not crime or type(severity) ~= 'number'
        or severity ~= math.floor(severity)
        or severity < 1 or severity > Config.maximumSeverity then
        return false
    end

    description = type(description) == 'string' and trim(description) or ''
    if #description > 255 or description:find('[%c]') then
        return false
    end

    local recordId = MySQL.insert.await(
        'INSERT INTO character_crimes (char_id, crime, severity, description) VALUES (?, ?, ?, ?)',
        { player.id, crimeName, severity, description }
    )

    local dispatch = {
        player = GetPlayerName(source),
        crime = crime.label,
        description = description,
        severity = severity,
    }

    for _, playerId in ipairs(GetPlayers()) do
        local policeSource = tonumber(playerId)
        local faction = policeSource and exports['my_factions']:GetFaction(policeSource)
        if faction and faction.name == 'police' then
            TriggerClientEvent('my_crime:client:dispatch', policeSource, dispatch)
        end
    end

    return recordId
end

local function clearCrime(source, recordId)
    local player = getPlayer(source)
    if not player or type(recordId) ~= 'number' or recordId ~= math.floor(recordId) then
        return false
    end

    local updated = MySQL.update.await(
        'UPDATE character_crimes SET active = 0 WHERE id = ? AND char_id = ? AND active = 1',
        { recordId, player.id }
    )
    return updated == 1
end

exports('AddCrime', addCrime)
exports('ClearCrime', clearCrime)

exports('GetCrimes', function(source, activeOnly)
    local player = getPlayer(source)
    if not player then
        return nil
    end

    local query = 'SELECT id, crime, severity, description, active, created_at FROM character_crimes WHERE char_id = ?'
    if activeOnly then
        query = query .. ' AND active = 1'
    end
    query = query .. ' ORDER BY created_at DESC LIMIT 50'

    return MySQL.query.await(query, { player.id })
end)

exports('GetWantedLevel', function(source)
    local player = getPlayer(source)
    if not player then
        return 0
    end

    return tonumber(MySQL.scalar.await(
        'SELECT COALESCE(SUM(severity), 0) FROM character_crimes WHERE char_id = ? AND active = 1',
        { player.id }
    )) or 0
end)

lib.callback.register('my_crime:server:getRecords', function(source)
    local records = exports['my_crime']:GetCrimes(source, true)
    return records and { success = true, records = records } or { success = false }
end)

lib.addCommand('addcrime', {
    help = 'Dodaj aktywny wpis przestępstwa postaci',
    restricted = true,
    params = {
        { name = 'player', type = 'number', help = 'ID gracza' },
        { name = 'crime', type = 'string', help = 'theft, assault, vandalism, trespassing lub weapons' },
        { name = 'severity', type = 'number', help = 'Poziom 1-5' },
        { name = 'description', type = 'longString', help = 'Opis zdarzenia' },
    },
}, function(source, args)
    local target = math.floor(args.player)
    local recordId = GetPlayerName(target) and addCrime(target, args.crime, math.floor(args.severity), args.description)
    if not recordId then
        notify(source, 'Rejestr przestępstw', 'Nie udało się dodać wpisu.', 'error')
        return
    end

    notify(source, ('Dodano wpis #%s graczowi %s.'):format(recordId, target), 'success')
    notify(target, 'Dodano aktywny wpis do Twojego rejestru.', 'error')
end)

lib.addCommand('clearcrime', {
    help = 'Zamknij wpis przestępstwa gracza',
    restricted = true,
    params = {
        { name = 'player', type = 'number', help = 'ID gracza' },
        { name = 'record', type = 'number', help = 'ID wpisu' },
    },
}, function(source, args)
    local target = math.floor(args.player)
    local recordId = math.floor(args.record)
    if not GetPlayerName(target) or not clearCrime(target, recordId) then
        notify(source, 'Rejestr przestępstw', 'Nie udało się zamknąć wpisu.', 'error')
        return
    end

    notify(source, ('Zamknięto wpis #%s gracza %s.'):format(recordId, target), 'success')
    notify(target, ('Wpis #%s został zamknięty.'):format(recordId), 'success')
end)
