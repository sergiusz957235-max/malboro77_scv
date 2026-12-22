Config = {}

Config.debug = false

Config.agency = {
    coords = vector4(412.8, -807.4, 29.3, 90.0),
    pedModel = 's_m_m_postal_01',
    blip = {
        sprite = 351,
        color = 5,
        scale = 0.8,
        label = 'Urząd pracy',
    },
}

Config.jobs = {
    unemployed = { label = 'Bezrobotny', grade = 0 },
    courier = { label = 'Kurier', grade = 0 },
    police = { label = 'Policjant', grade = 0 },
}

Config.courier = {
    vehicleModel = 'speedo',
    vehicleSpawn = vector4(405.0, -794.7, 29.3, 90.0),
    vehicleRadius = 3.0,
    deliveryRadius = 3.0,
    deliveryDuration = 7000,
    payout = 250,
    deliveryPoints = {
        { label = 'Alta Street', coords = vector3(285.4, -997.2, 29.3) },
        { label = 'Little Seoul', coords = vector3(-47.8, -1758.7, 29.4) },
        { label = 'Vespucci', coords = vector3(-1223.2, -907.2, 12.3) },
        { label = 'Mirror Park', coords = vector3(1142.4, -980.8, 46.4) },
        { label = 'Sandy Shores', coords = vector3(1961.2, 3740.5, 32.3) },
        { label = 'Paleto Bay', coords = vector3(1698.2, 4924.4, 42.1) },
    },
}
