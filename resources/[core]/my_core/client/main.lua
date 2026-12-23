local characterLoaded = false
local creatorOpen = false

RegisterNetEvent('my_core:client:playerUpdated', function(data)
    if type(data) ~= 'table' then
        return
    end

    LocalPlayer.state:set('my_core:playerData', data, false)
end)

RegisterNetEvent('my_core:client:needsDamage', function(amount)
    if type(amount) ~= 'number' or amount <= 0 or amount ~= math.floor(amount) then
        return
    end

    local ped = PlayerPedId()
    if IsEntityDead(ped) then
        return
    end

    SetEntityHealth(ped, math.max(0, GetEntityHealth(ped) - amount))
end)

local function isFiniteNumber(value)
    return type(value) == 'number' and value == value
        and value ~= math.huge and value ~= -math.huge
end

local function applyPosition(position)
    if type(position) ~= 'table'
        or not isFiniteNumber(position.x)
        or not isFiniteNumber(position.y)
        or not isFiniteNumber(position.z)
        or (position.heading ~= nil and not isFiniteNumber(position.heading)) then
        position = Config.defaultSpawn
    end

    local ped = PlayerPedId()
    SetEntityCoordsNoOffset(ped, position.x, position.y, position.z, false, false, false)
    SetEntityHeading(ped, position.heading or Config.defaultSpawn.heading)
end

local function finishCharacterLoad(player)
    characterLoaded = true
    applyPosition(player.position)
    TriggerEvent('my_core:client:characterLoaded', player)
    lib.notify({
        title = 'Witaj',
        description = ('Witaj, %s %s.'):format(player.firstname, player.lastname),
        type = 'success',
    })
end

local function openCharacterCreator()
    if creatorOpen or characterLoaded then
        return
    end

    creatorOpen = true
    local input = lib.inputDialog('Tworzenie postaci', {
        {
            type = 'input',
            label = 'Imię',
            required = true,
            min = 2,
            max = 50,
        },
        {
            type = 'input',
            label = 'Nazwisko',
            required = true,
            min = 2,
            max = 50,
        },
        {
            type = 'input',
            label = 'Data urodzenia (RRRR-MM-DD)',
            description = 'Wpisz datę w formacie YYYY-MM-DD',
            required = true,
            min = 10,
            max = 10,
        },
        {
            type = 'select',
            label = 'Płeć',
            required = true,
            options = {
                { value = 'male', label = 'Mężczyzna' },
                { value = 'female', label = 'Kobieta' },
                { value = 'other', label = 'Inna' },
            },
        },
    })
    creatorOpen = false

    if not input then
        lib.notify({
            title = 'Tworzenie postaci',
            description = ('Aby utworzyć postać, użyj /%s.'):format(Config.createCharacterCommand),
            type = 'inform',
        })
        return
    end

    local result = lib.callback.await('my_core:server:createCharacter', false, {
        firstname = input[1],
        lastname = input[2],
        dob = input[3],
        gender = input[4],
    })

    if not result or not result.success then
        lib.notify({
            title = 'Błąd tworzenia postaci',
            description = result and result.message or 'Nie udało się utworzyć postaci.',
            type = 'error',
        })
        return
    end

    finishCharacterLoad(result.player)
end

RegisterCommand(Config.createCharacterCommand, function()
    if characterLoaded then
        lib.notify({
            title = 'Postać',
            description = 'Twoja postać jest już załadowana.',
            type = 'inform',
        })
        return
    end

    openCharacterCreator()
end, false)

CreateThread(function()
    Wait(1500)

    if GetResourceState('bob74_ipl') ~= 'started' then
        print('[my_core] bob74_ipl nie jest uruchomiony; wnętrze Pillbox nie zostało zainicjalizowane.')
    else
        local success, failure = pcall(function()
            local hospital = exports['bob74_ipl']:GetPillboxHospitalObject()
            if type(hospital) ~= 'table' or type(hospital.Enable) ~= 'function' then
                error('brak eksportu PillboxHospital.Enable')
            end

            hospital.Enable(true)
        end)

        if not success then
            print(('[my_core] Nie udało się zainicjalizować Pillbox z bob74_ipl: %s'):format(failure))
        end
    end

    local result = lib.callback.await('my_core:server:loadCharacter', false)
    if result and result.status == 'loaded' then
        finishCharacterLoad(result.player)
    elseif result and result.status == 'new' then
        openCharacterCreator()
    else
        lib.notify({
            title = 'Błąd ładowania',
            description = result and result.message or 'Nie udało się załadować postaci.',
            type = 'error',
        })
    end
end)
