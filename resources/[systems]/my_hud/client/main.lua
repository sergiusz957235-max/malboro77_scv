local playerData
local nuiReady = false

local function clamp(value, minimum, maximum)
    return math.max(minimum, math.min(maximum, value))
end

local function getHealthPercent(ped)
    local maximum = GetEntityMaxHealth(ped) - 100
    if maximum <= 0 then
        return 0
    end

    return clamp(math.floor((GetEntityHealth(ped) - 100) / maximum * 100), 0, 100)
end

local function sendUpdate()
    if not nuiReady or not playerData then
        return
    end

    local ped = PlayerPedId()
    local vehicle = GetVehiclePedIsIn(ped, false)
    local inVehicle = vehicle ~= 0

    SendNUIMessage({
        action = 'update',
        visible = true,
        health = getHealthPercent(ped),
        armor = clamp(GetPedArmour(ped), 0, 100),
        hunger = playerData.hunger,
        thirst = playerData.thirst,
        cash = playerData.cash,
        bank = playerData.bank,
        inVehicle = inVehicle,
        speed = inVehicle and math.floor(GetEntitySpeed(vehicle) * 3.6 + 0.5) or 0,
        fuel = inVehicle and clamp(math.floor(GetVehicleFuelLevel(vehicle) + 0.5), 0, 100) or 0,
    })
end

local function setPlayerData(data)
    if type(data) ~= 'table' then
        return
    end

    playerData = {
        cash = type(data.cash) == 'number' and data.cash or 0,
        bank = type(data.bank) == 'number' and data.bank or 0,
        hunger = type(data.hunger) == 'number' and clamp(data.hunger, 0, 100) or 100,
        thirst = type(data.thirst) == 'number' and clamp(data.thirst, 0, 100) or 100,
    }

    sendUpdate()
end

RegisterNetEvent('my_core:client:playerUpdated', setPlayerData)

RegisterNUICallback('ready', function(_, callback)
    nuiReady = true
    callback({ success = true })
    sendUpdate()
end)

CreateThread(function()
    local state = LocalPlayer.state['my_core:playerData']
    if state then
        setPlayerData(state)
    end

    while true do
        if playerData then
            sendUpdate()
            Wait(250)
        else
            Wait(1000)
        end
    end
end)
