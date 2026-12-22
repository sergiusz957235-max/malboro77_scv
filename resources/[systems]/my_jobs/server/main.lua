local activeDeliveries = {}
local previousDeliveryPoints = {}
local nextDeliveryId = 0

local function getPlayer(source)
    return exports['my_core']:GetPlayer(source)
end

local function notify(source, description, kind)
    local data = {
        title = 'Praca',
        description = description,
        type = kind or 'inform',
    }

    if source == 0 then
        print(('[my_jobs] %s'):format(description))
    else
        TriggerClientEvent('ox_lib:notify', source, data)
    end
end

local function isNearAgency(source)
    local ped = GetPlayerPed(source)
    local agencyPosition = vector3(
        Config.agency.coords.x,
        Config.agency.coords.y,
        Config.agency.coords.z
    )
    return ped ~= 0 and #(GetEntityCoords(ped) - agencyPosition) <= 5.0
end

local function stopDelivery(source)
    activeDeliveries[source] = nil
    TriggerClientEvent('my_jobs:client:stopCourier', source)
end

local function createDelivery(source)
    local player = getPlayer(source)
    if not player or player.job ~= 'courier' then
        return { success = false, message = 'Musisz być kurierem, aby rozpocząć dostawę.' }
    end

    if not isNearAgency(source) then
        return { success = false, message = 'Rozpocznij zmianę przy urzędzie pracy.' }
    end

    if activeDeliveries[source] then
        return { success = false, message = 'Masz już aktywne zlecenie.' }
    end

    local points = Config.courier.deliveryPoints
    if #points == 0 then
        return { success = false, message = 'Brak dostępnych punktów dostawy.' }
    end

    local pointIndex = math.random(1, #points)
    if #points > 1 then
        while pointIndex == previousDeliveryPoints[source] do
            pointIndex = math.random(1, #points)
        end
    end

    previousDeliveryPoints[source] = pointIndex
    nextDeliveryId = nextDeliveryId + 1
    local delivery = {
        id = nextDeliveryId,
        pointIndex = pointIndex,
    }
    activeDeliveries[source] = delivery

    return {
        success = true,
        delivery = {
            id = delivery.id,
            label = points[pointIndex].label,
            coords = points[pointIndex].coords,
        },
    }
end

lib.callback.register('my_jobs:server:setJob', function(source, job)
    local jobData = type(job) == 'string' and Config.jobs[job]
    if not jobData or not isNearAgency(source) then
        return { success = false, message = 'Nie możesz wybrać tej pracy tutaj.' }
    end

    if not exports['my_core']:SetJob(source, job, jobData.grade) then
        return { success = false, message = 'Nie udało się zmienić pracy.' }
    end

    if job ~= 'courier' then
        stopDelivery(source)
    end

    return { success = true, label = jobData.label }
end)

lib.callback.register('my_jobs:server:startDelivery', function(source)
    return createDelivery(source)
end)

lib.callback.register('my_jobs:server:beginDeliveryProgress', function(source, deliveryId)
    local delivery = activeDeliveries[source]
    local player = getPlayer(source)
    if not delivery or delivery.id ~= deliveryId or not player or player.job ~= 'courier' then
        return { success = false, message = 'Zlecenie jest nieaktywne.' }
    end

    local point = Config.courier.deliveryPoints[delivery.pointIndex]
    local ped = GetPlayerPed(source)
    if ped == 0
        or GetVehiclePedIsIn(ped, false) ~= 0
        or #(GetEntityCoords(ped) - point.coords) > Config.courier.deliveryRadius + 2.0 then
        return { success = false, message = 'Podejdź do punktu dostawy i wysiądź z pojazdu.' }
    end

    delivery.progressStartedAt = GetGameTimer()
    return { success = true }
end)

lib.callback.register('my_jobs:server:cancelDeliveryProgress', function(source, deliveryId)
    local delivery = activeDeliveries[source]
    if not delivery or delivery.id ~= deliveryId then
        return false
    end

    delivery.progressStartedAt = nil
    return true
end)

lib.callback.register('my_jobs:server:completeDelivery', function(source, deliveryId)
    local delivery = activeDeliveries[source]
    local player = getPlayer(source)

    if not delivery or delivery.id ~= deliveryId or not player or player.job ~= 'courier' then
        return { success = false, message = 'Zlecenie jest nieaktywne.' }
    end

    local point = Config.courier.deliveryPoints[delivery.pointIndex]
    local ped = GetPlayerPed(source)
    if ped == 0
        or GetVehiclePedIsIn(ped, false) ~= 0
        or #(GetEntityCoords(ped) - point.coords) > Config.courier.deliveryRadius + 2.0 then
        return { success = false, message = 'Podejdź do punktu dostawy i wysiądź z pojazdu.' }
    end

    if not delivery.progressStartedAt
        or GetGameTimer() - delivery.progressStartedAt < Config.courier.deliveryDuration then
        return { success = false, message = 'Dostawa nie trwała wystarczająco długo.' }
    end

    if not exports['my_core']:AddMoney(source, 'cash', Config.courier.payout) then
        return { success = false, message = 'Nie udało się wypłacić wynagrodzenia.' }
    end

    activeDeliveries[source] = nil
    return { success = true, payout = Config.courier.payout }
end)

lib.callback.register('my_jobs:server:cancelDelivery', function(source, deliveryId)
    local delivery = activeDeliveries[source]
    if not delivery or delivery.id ~= deliveryId then
        return false
    end

    activeDeliveries[source] = nil
    return true
end)

lib.addCommand('setjob', {
    help = 'Ustaw pracę graczowi',
    restricted = true,
    params = {
        { name = 'player', type = 'number', help = 'ID gracza' },
        { name = 'job', type = 'string', help = 'unemployed, courier lub police' },
        { name = 'grade', type = 'number', help = 'Stopień pracy' },
    },
}, function(source, args)
    local jobData = Config.jobs[args.job]
    local target = math.floor(args.player)
    local grade = math.floor(args.grade)

    if not jobData or grade < 0 or not GetPlayerName(target) then
        notify(source, 'Nieprawidłowy gracz, praca lub stopień.', 'error')
        return
    end

    if not exports['my_core']:SetJob(target, args.job, grade) then
        notify(source, 'Nie udało się ustawić pracy.', 'error')
        return
    end

    if args.job ~= 'courier' then
        stopDelivery(target)
    end

    notify(source, ('Ustawiono pracę %s dla gracza %s.'):format(args.job, target), 'success')
    notify(target, ('Twoja praca to teraz: %s.'):format(jobData.label), 'success')
end)

lib.addCommand('givemoney', {
    help = 'Dodaj gotówkę lub pieniądze na konto gracza',
    restricted = true,
    params = {
        { name = 'player', type = 'number', help = 'ID gracza' },
        { name = 'account', type = 'string', help = 'cash lub bank' },
        { name = 'amount', type = 'number', help = 'Kwota' },
    },
}, function(source, args)
    local target = math.floor(args.player)
    local amount = math.floor(args.amount)

    if not GetPlayerName(target)
        or (args.account ~= 'cash' and args.account ~= 'bank')
        or amount <= 0 then
        notify(source, 'Nieprawidłowy gracz, konto lub kwota.', 'error')
        return
    end

    if not exports['my_core']:AddMoney(target, args.account, amount) then
        notify(source, 'Nie udało się dodać pieniędzy.', 'error')
        return
    end

    notify(source, ('Dodano %s$ na konto %s gracza %s.'):format(amount, args.account, target), 'success')
    notify(target, ('Otrzymano %s$.'):format(amount), 'success')
end)

lib.addCommand('car', {
    help = 'Zespawnuj pojazd',
    restricted = true,
    params = {
        { name = 'model', type = 'string', help = 'Model pojazdu' },
    },
}, function(source, args)
    if source == 0 then
        notify(source, 'Tej komendy używa się w grze.', 'error')
        return
    end

    if not args.model:match('^[%w_]+$') then
        notify(source, 'Nieprawidłowy model pojazdu.', 'error')
        return
    end

    TriggerClientEvent('my_jobs:client:spawnAdminVehicle', source, args.model)
end)

AddEventHandler('playerDropped', function()
    local source = source
    activeDeliveries[source] = nil
    previousDeliveryPoints[source] = nil
end)
