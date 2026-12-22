local agencyPed
local agencyBlip
local courierVehicle
local activeDelivery
local deliveryTarget
local deliveryBlip
local deliveryInProgress = false

local function notify(title, description, kind)
    lib.notify({
        title = title,
        description = description,
        type = kind or 'inform',
    })
end

local function clearDeliveryTarget()
    if deliveryTarget then
        exports.ox_target:removeZone(deliveryTarget)
        deliveryTarget = nil
    end

    if deliveryBlip then
        RemoveBlip(deliveryBlip)
        deliveryBlip = nil
    end

    activeDelivery = nil
    deliveryInProgress = false
end

local function deleteCourierVehicle()
    if courierVehicle and DoesEntityExist(courierVehicle) then
        SetEntityAsMissionEntity(courierVehicle, true, true)
        DeleteVehicle(courierVehicle)
    end

    courierVehicle = nil
end

local function ensureCourierVehicle()
    if courierVehicle and DoesEntityExist(courierVehicle) then
        return true
    end

    local spawn = Config.courier.vehicleSpawn
    if IsAnyVehicleNearPoint(spawn.x, spawn.y, spawn.z, Config.courier.vehicleRadius) then
        notify('Kurier', 'Miejsce służbowego pojazdu jest zajęte.', 'error')
        return false
    end

    local model = joaat(Config.courier.vehicleModel)
    if not IsModelInCdimage(model) or not IsModelAVehicle(model) then
        notify('Kurier', 'Nie znaleziono modelu pojazdu służbowego.', 'error')
        return false
    end

    lib.requestModel(model)
    courierVehicle = CreateVehicle(
        model,
        spawn.x,
        spawn.y,
        spawn.z,
        spawn.w,
        true,
        true
    )
    SetModelAsNoLongerNeeded(model)

    if courierVehicle == 0 or not DoesEntityExist(courierVehicle) then
        courierVehicle = nil
        notify('Kurier', 'Nie udało się utworzyć pojazdu służbowego.', 'error')
        return false
    end

    SetEntityAsMissionEntity(courierVehicle, true, true)
    SetVehicleNumberPlateText(courierVehicle, 'COURIER')
    SetVehicleOnGroundProperly(courierVehicle)
    TaskWarpPedIntoVehicle(PlayerPedId(), courierVehicle, -1)
    return true
end

local function attachDeliveryTarget(delivery)
    activeDelivery = delivery
    deliveryBlip = AddBlipForCoord(delivery.coords.x, delivery.coords.y, delivery.coords.z)
    SetBlipSprite(deliveryBlip, 1)
    SetBlipColour(deliveryBlip, 5)
    SetBlipRoute(deliveryBlip, true)
    SetBlipRouteColour(deliveryBlip, 5)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentString('Dostawa paczki')
    EndTextCommandSetBlipName(deliveryBlip)

    deliveryTarget = exports.ox_target:addSphereZone({
        coords = delivery.coords,
        radius = Config.courier.deliveryRadius,
        debug = Config.debug,
        options = {
            {
                name = ('my_jobs_delivery_%s'):format(delivery.id),
                icon = 'fa-solid fa-box',
                label = ('Dostarcz paczkę: %s'):format(delivery.label),
                onSelect = function()
                    if deliveryInProgress or not activeDelivery then
                        return
                    end

                    if IsPedInAnyVehicle(PlayerPedId(), false) then
                        notify('Kurier', 'Wyjdź z pojazdu, aby dostarczyć paczkę.', 'error')
                        return
                    end

                    local started = lib.callback.await(
                        'my_jobs:server:beginDeliveryProgress',
                        false,
                        delivery.id
                    )
                    if not started or not started.success then
                        notify('Kurier', started and started.message or 'Nie można rozpocząć dostawy.', 'error')
                        return
                    end

                    deliveryInProgress = true
                    local completed = lib.progressBar({
                        duration = Config.courier.deliveryDuration,
                        label = 'Dostarczanie paczki...',
                        useWhileDead = false,
                        canCancel = true,
                        disable = {
                            move = true,
                            car = true,
                            combat = true,
                        },
                        anim = {
                            dict = 'anim@heists@box_carry@',
                            clip = 'idle',
                        },
                    })

                    if not completed then
                        lib.callback.await(
                            'my_jobs:server:cancelDeliveryProgress',
                            false,
                            delivery.id
                        )
                        deliveryInProgress = false
                        return
                    end

                    local result = lib.callback.await(
                        'my_jobs:server:completeDelivery',
                        false,
                        delivery.id
                    )

                    if not result or not result.success then
                        deliveryInProgress = false
                        notify('Kurier', result and result.message or 'Nie udało się zakończyć dostawy.', 'error')
                        return
                    end

                    clearDeliveryTarget()
                    notify('Kurier', ('Dostawa zakończona. Otrzymano $%s. Użyj /delivery po kolejne zlecenie.'):format(result.payout), 'success')
                end,
            },
        },
    })
end

local function startDelivery()
    if activeDelivery then
        notify('Kurier', 'Masz już aktywne zlecenie.', 'error')
        return
    end

    local result = lib.callback.await('my_jobs:server:startDelivery', false)
    if not result or not result.success then
        notify('Kurier', result and result.message or 'Nie udało się rozpocząć dostawy.', 'error')
        return
    end

    if not ensureCourierVehicle() then
        lib.callback.await('my_jobs:server:cancelDelivery', false, result.delivery.id)
        return
    end

    attachDeliveryTarget(result.delivery)
    notify('Kurier', ('Dostarcz paczkę: %s.'):format(result.delivery.label), 'success')
end

local function chooseJob(job)
    local result = lib.callback.await('my_jobs:server:setJob', false, job)
    if not result or not result.success then
        notify('Urząd pracy', result and result.message or 'Nie udało się wybrać pracy.', 'error')
        return
    end

    notify('Urząd pracy', ('Twoja nowa praca: %s.'):format(result.label), 'success')
    if job == 'courier' then
        startDelivery()
    end
end

local function openJobMenu()
    local options = {}

    for job, data in pairs(Config.jobs) do
        options[#options + 1] = {
            title = data.label,
            description = ('Wybierz pracę: %s'):format(job),
            icon = job == 'police' and 'shield' or (job == 'courier' and 'box' or 'user'),
            onSelect = function()
                chooseJob(job)
            end,
        }
    end

    lib.registerContext({
        id = 'my_jobs:agency',
        title = 'Urząd pracy',
        options = options,
    })
    lib.showContext('my_jobs:agency')
end

RegisterCommand('delivery', startDelivery, false)

RegisterCommand('enddelivery', function()
    if not activeDelivery then
        notify('Kurier', 'Nie masz aktywnego zlecenia.', 'inform')
        return
    end

    local deliveryId = activeDelivery.id
    lib.callback.await('my_jobs:server:cancelDelivery', false, deliveryId)
    clearDeliveryTarget()
    deleteCourierVehicle()
    notify('Kurier', 'Zlecenie anulowane.', 'inform')
end, false)

RegisterNetEvent('my_jobs:client:stopCourier', function()
    if activeDelivery then
        clearDeliveryTarget()
    end
    deleteCourierVehicle()
end)

RegisterNetEvent('my_jobs:client:spawnAdminVehicle', function(modelName)
    local model = joaat(modelName)
    if not IsModelInCdimage(model) or not IsModelAVehicle(model) then
        notify('Admin', 'Nieprawidłowy model pojazdu.', 'error')
        return
    end

    local ped = PlayerPedId()
    local coords = GetEntityCoords(ped)
    local heading = GetEntityHeading(ped)
    lib.requestModel(model)
    local vehicle = CreateVehicle(
        model,
        coords.x,
        coords.y,
        coords.z,
        heading,
        true,
        true
    )
    SetModelAsNoLongerNeeded(model)

    if vehicle == 0 or not DoesEntityExist(vehicle) then
        notify('Admin', 'Nie udało się utworzyć pojazdu.', 'error')
        return
    end

    SetEntityAsMissionEntity(vehicle, true, true)
    SetPedIntoVehicle(ped, vehicle, -1)
    notify('Admin', ('Utworzono pojazd %s.'):format(modelName), 'success')
end)

CreateThread(function()
    local model = joaat(Config.agency.pedModel)
    lib.requestModel(model)
    agencyPed = CreatePed(
        0,
        model,
        Config.agency.coords.x,
        Config.agency.coords.y,
        Config.agency.coords.z - 1.0,
        Config.agency.coords.w,
        false,
        true
    )
    SetModelAsNoLongerNeeded(model)
    SetEntityAsMissionEntity(agencyPed, true, true)
    FreezeEntityPosition(agencyPed, true)
    SetEntityInvincible(agencyPed, true)
    SetBlockingOfNonTemporaryEvents(agencyPed, true)

    exports.ox_target:addLocalEntity(agencyPed, {
        {
            name = 'my_jobs_open_agency',
            icon = 'fa-solid fa-briefcase',
            label = 'Przeglądaj dostępne prace',
            onSelect = openJobMenu,
        },
    })

    agencyBlip = AddBlipForCoord(
        Config.agency.coords.x,
        Config.agency.coords.y,
        Config.agency.coords.z
    )
    SetBlipSprite(agencyBlip, Config.agency.blip.sprite)
    SetBlipColour(agencyBlip, Config.agency.blip.color)
    SetBlipScale(agencyBlip, Config.agency.blip.scale)
    SetBlipAsShortRange(agencyBlip, true)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentString(Config.agency.blip.label)
    EndTextCommandSetBlipName(agencyBlip)
end)

AddEventHandler('onResourceStop', function(resourceName)
    if resourceName ~= GetCurrentResourceName() then
        return
    end

    clearDeliveryTarget()
    deleteCourierVehicle()

    if agencyPed and DoesEntityExist(agencyPed) then
        exports.ox_target:removeLocalEntity(agencyPed, 'my_jobs_open_agency')
        DeleteEntity(agencyPed)
    end

    if agencyBlip then
        RemoveBlip(agencyBlip)
    end
end)
