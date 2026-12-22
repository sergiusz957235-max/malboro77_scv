RegisterCommand('mycrimes', function()
    local result = lib.callback.await('my_crime:server:getRecords', false)
    if not result or not result.success then
        lib.notify({
            title = 'Rejestr przestępstw',
            description = 'Nie udało się pobrać rejestru.',
            type = 'error',
        })
        return
    end

    local options = {}

    for _, record in ipairs(result.records) do
        local crime = Config.crimes[record.crime]
        options[#options + 1] = {
            title = ('%s • poziom %s'):format(crime and crime.label or record.crime, record.severity),
            description = record.description ~= '' and record.description or 'Brak opisu',
            icon = 'triangle-exclamation',
            disabled = true,
        }
    end

    if #options == 0 then
        options[1] = {
            title = 'Brak aktywnych wpisów',
            icon = 'check',
            disabled = true,
        }
    end

    lib.registerContext({
        id = 'my_crime:records',
        title = 'Rejestr przestępstw',
        options = options,
    })
    lib.showContext('my_crime:records')
end, false)

RegisterNetEvent('my_crime:client:dispatch', function(dispatch)
    lib.notify({
        title = 'Zgłoszenie policyjne',
        description = ('%s — %s (poziom %s)'):format(
            dispatch.crime,
            dispatch.description ~= '' and dispatch.description or dispatch.player,
            dispatch.severity
        ),
        type = 'warning',
        duration = 10000,
    })
end)
