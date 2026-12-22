local players = {}
local maxMoney = 4294967295

local function getLicenseIdentifier(source)
    return GetPlayerIdentifierByType(source, 'license')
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

local function normalizeNeed(value)
    value = tonumber(value)
    if not value or value ~= value then
        return Config.needs.startingValue
    end

    return math.floor(math.max(0, math.min(100, value)))
end

local function makePlayer(row, identifier)
    return {
        id = row.id,
        identifier = identifier,
        firstname = row.firstname,
        lastname = row.lastname,
        dob = row.dob,
        gender = row.gender,
        cash = row.cash,
        bank = row.bank,
        hunger = normalizeNeed(row.hunger),
        thirst = normalizeNeed(row.thirst),
        job = row.job,
        job_grade = row.job_grade,
        position = decodeJson(row.position),
        skin = decodeJson(row.skin),
    }
end

local function syncPlayer(source, player)
    local data = {
        cash = player.cash,
        bank = player.bank,
        hunger = player.hunger,
        thirst = player.thirst,
    }

    Player(source).state:set('my_core:playerData', data, true)
    TriggerClientEvent('my_core:client:playerUpdated', source, data)
end

local function getSafeName(value)
    if type(value) ~= 'string' then
        return nil
    end

    local name = value:match('^%s*(.-)%s*$')
    if #name < 2 or #name > 50 or name:find('[%c]') then
        return nil
    end

    return name
end

local function isValidDate(value)
    if type(value) ~= 'string' then
        return false
    end

    local year, month, day = value:match('^(%d%d%d%d)%-(%d%d)%-(%d%d)$')
    if not year then
        return false
    end

    year, month, day = tonumber(year), tonumber(month), tonumber(day)
    if year < 1900 or year > 2100 or month < 1 or month > 12 or day < 1 or day > 31 then
        return false
    end

    local timestamp = os.time({ year = year, month = month, day = day, hour = 12 })
    local date = os.date('*t', timestamp)
    return date.year == year and date.month == month and date.day == day
end

local function getPlayerPosition(source)
    local ped = GetPlayerPed(source)
    if ped == 0 then
        return nil
    end

    local coords = GetEntityCoords(ped)
    return {
        x = coords.x,
        y = coords.y,
        z = coords.z,
        heading = GetEntityHeading(ped),
    }
end

local function savePlayer(source)
    local player = players[source]
    if not player then
        return false
    end

    local position = getPlayerPosition(source) or player.position
    MySQL.update.await(
        'UPDATE characters SET cash = ?, bank = ?, hunger = ?, thirst = ?, job = ?, job_grade = ?, position = ? WHERE id = ? AND identifier = ?',
        {
            player.cash,
            player.bank,
            player.hunger,
            player.thirst,
            player.job,
            player.job_grade,
            position and json.encode(position) or nil,
            player.id,
            player.identifier,
        }
    )
    player.position = position
    return true
end

lib.callback.register('my_core:server:loadCharacter', function(source)
    local cachedPlayer = players[source]
    if cachedPlayer then
        return { status = 'loaded', player = cachedPlayer }
    end

    local identifier = getLicenseIdentifier(source)
    if not identifier then
        return { status = 'error', message = 'Nie udało się odczytać identyfikatora license.' }
    end

    local row = MySQL.single.await(
        'SELECT id, identifier, firstname, lastname, dob, gender, cash, bank, hunger, thirst, job, job_grade, position, skin FROM characters WHERE identifier = ? LIMIT 1',
        { identifier }
    )

    if not row then
        return { status = 'new' }
    end

    players[source] = makePlayer(row, identifier)
    syncPlayer(source, players[source])
    TriggerEvent('my_core:server:characterLoaded', source, players[source])
    return { status = 'loaded', player = players[source] }
end)

lib.callback.register('my_core:server:createCharacter', function(source, input)
    if players[source] then
        return { success = false, message = 'Postać jest już załadowana.' }
    end

    if type(input) ~= 'table' then
        return { success = false, message = 'Podano nieprawidłowe dane postaci.' }
    end

    local identifier = getLicenseIdentifier(source)
    if not identifier then
        return { success = false, message = 'Nie udało się odczytać identyfikatora license.' }
    end

    local firstname = getSafeName(input and input.firstname)
    local lastname = getSafeName(input and input.lastname)
    local dob = input and input.dob
    local gender = input and input.gender

    if not firstname or not lastname or not isValidDate(dob) then
        return { success = false, message = 'Podano nieprawidłowe dane postaci.' }
    end

    if gender ~= 'male' and gender ~= 'female' and gender ~= 'other' then
        return { success = false, message = 'Podano nieprawidłową płeć postaci.' }
    end

    local existing = MySQL.scalar.await(
        'SELECT id FROM characters WHERE identifier = ? LIMIT 1',
        { identifier }
    )
    if existing then
        return { success = false, message = 'Dla tego konta istnieje już postać.' }
    end

    local position = Config.defaultSpawn
    local id = MySQL.insert.await(
        'INSERT INTO characters (identifier, firstname, lastname, dob, gender, cash, bank, hunger, thirst, job, job_grade, position) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
        {
            identifier,
            firstname,
            lastname,
            dob,
            gender,
            Config.startingCash,
            Config.startingBank,
            Config.needs.startingValue,
            Config.needs.startingValue,
            Config.defaultJob,
            Config.defaultJobGrade,
            json.encode(position),
        }
    )

    local player = {
        id = id,
        identifier = identifier,
        firstname = firstname,
        lastname = lastname,
        dob = dob,
        gender = gender,
        cash = Config.startingCash,
        bank = Config.startingBank,
        hunger = Config.needs.startingValue,
        thirst = Config.needs.startingValue,
        job = Config.defaultJob,
        job_grade = Config.defaultJobGrade,
        position = position,
        skin = nil,
    }
    players[source] = player
    syncPlayer(source, player)
    TriggerEvent('my_core:server:characterLoaded', source, player)

    return { success = true, player = player }
end)

exports('GetPlayer', function(source)
    return players[source]
end)

exports('AddMoney', function(source, account, amount)
    local player = players[source]
    if not player or (account ~= 'cash' and account ~= 'bank') then
        return false
    end

    if type(amount) ~= 'number' or amount ~= amount or amount <= 0
        or amount == math.huge or amount > maxMoney or amount ~= math.floor(amount) then
        return false
    end

    if player[account] + amount > maxMoney then
        return false
    end

    player[account] = player[account] + amount
    syncPlayer(source, player)
    return true
end)

exports('RemoveMoney', function(source, account, amount)
    local player = players[source]
    if not player or (account ~= 'cash' and account ~= 'bank') then
        return false
    end

    if type(amount) ~= 'number' or amount ~= amount or amount <= 0
        or amount == math.huge or amount > maxMoney or amount ~= math.floor(amount) then
        return false
    end

    if player[account] < amount then
        return false
    end

    player[account] = player[account] - amount
    syncPlayer(source, player)
    return true
end)

AddEventHandler('ox_inventory:usedItem', function(playerSource, itemName)
    local player = players[tonumber(playerSource)]
    if not player then
        return
    end

    if itemName == 'water' then
        player.thirst = normalizeNeed(player.thirst + Config.needs.waterRestore)
    elseif itemName == 'bread' then
        player.hunger = normalizeNeed(player.hunger + Config.needs.breadRestore)
    else
        return
    end

    syncPlayer(tonumber(playerSource), player)
end)

CreateThread(function()
    while true do
        Wait(Config.needs.decayInterval)

        for source, player in pairs(players) do
            player.hunger = normalizeNeed(player.hunger - Config.needs.decayAmount)
            player.thirst = normalizeNeed(player.thirst - Config.needs.decayAmount)
            syncPlayer(source, player)
        end
    end
end)

CreateThread(function()
    while true do
        Wait(Config.needs.damageInterval)

        for source, player in pairs(players) do
            if player.hunger == 0 or player.thirst == 0 then
                TriggerClientEvent('my_core:client:needsDamage', source, Config.needs.damageAmount)
            end
        end
    end
end)

exports('SetJob', function(source, job, grade)
    local player = players[source]
    if not player or type(job) ~= 'string' or #job > 50 or not job:match('^[%w_%-]+$')
        or type(grade) ~= 'number' or grade ~= grade or grade < 0
        or grade == math.huge or grade > maxMoney or grade ~= math.floor(grade) then
        return false
    end

    player.job = job
    player.job_grade = grade
    MySQL.update.await(
        'UPDATE characters SET job = ?, job_grade = ? WHERE id = ? AND identifier = ?',
        { job, grade, player.id, player.identifier }
    )
    return true
end)

exports('SetSkin', function(source, skin)
    local player = players[source]
    if not player or type(skin) ~= 'table' then
        return false
    end

    local encodedSkin = json.encode(skin)
    if #encodedSkin > 100000 then
        return false
    end

    MySQL.update.await(
        'UPDATE characters SET skin = ? WHERE id = ? AND identifier = ?',
        { encodedSkin, player.id, player.identifier }
    )
    player.skin = skin
    return true
end)

AddEventHandler('playerDropped', function()
    local source = source
    savePlayer(source)
    players[source] = nil
end)

AddEventHandler('onResourceStop', function(resourceName)
    if resourceName ~= GetCurrentResourceName() then
        return
    end

    for source in pairs(players) do
        savePlayer(source)
    end
end)
