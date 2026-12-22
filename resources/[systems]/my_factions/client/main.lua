RegisterCommand('myfaction', function()
    local result = lib.callback.await('my_factions:server:getMembership', false)
    if not result or not result.success then
        lib.notify({
            title = 'Frakcja',
            description = 'Nie udało się pobrać danych postaci.',
            type = 'error',
        })
        return
    end

    local membership = result.membership
    if not membership then
        lib.notify({
            title = 'Frakcja',
            description = 'Nie należysz do żadnej frakcji.',
            type = 'inform',
        })
        return
    end

    lib.notify({
        title = membership.label,
        description = ('Stopień: %s (%s)'):format(membership.rankLabel, membership.rank),
        type = 'inform',
    })
end, false)

RegisterNetEvent('my_factions:client:update', function(membership)
    if membership then
        lib.notify({
            title = 'Frakcja',
            description = ('Przypisano: %s — %s.'):format(membership.label, membership.rankLabel),
            type = 'success',
        })
    else
        lib.notify({
            title = 'Frakcja',
            description = 'Usunięto przynależność do frakcji.',
            type = 'inform',
        })
    end
end)
