Config = {}

Config.debug = false
Config.targetRadius = 1.8
Config.houseAccessRadius = 5.0
Config.keyAccessRadius = 5.0
Config.interiorAccessRadius = 3.0
Config.routingBucketBase = 77000

Config.houses = {
    {
        id = 'white_mansion',
        label = 'White Mansion (Vinewood Hills)',
        coords = vector4(-174.12, 497.65, 137.65, 0.0),
        price = 1500000,
        isMLO = true,
        doorCoords = vector3(-174.12, 497.65, 137.65),
        stashCoords = vector3(-171.80, 495.65, 137.65),
        wardrobeCoords = vector3(-170.40, 496.80, 137.65),
    },
    {
        id = 'motel_room_1',
        label = 'Pokój motelowy 1',
        coords = vector4(326.4, -212.4, 54.1, 338.0),
        price = 12000,
    },
    {
        id = 'motel_room_2',
        label = 'Pokój motelowy 2',
        coords = vector4(312.8, -218.9, 54.1, 156.0),
        price = 14000,
    },
    {
        id = 'motel_room_3',
        label = 'Pokój motelowy 3',
        coords = vector4(307.0, -213.8, 54.1, 156.0),
        price = 15500,
    },
    {
        id = 'motel_room_4',
        label = 'Pokój motelowy 4',
        coords = vector4(312.4, -202.0, 54.1, 338.0),
        price = 17000,
    },
    {
        id = 'motel_room_5',
        label = 'Pokój motelowy 5',
        coords = vector4(320.9, -204.7, 54.1, 338.0),
        price = 19000,
    },
}

Config.interior = {
    entry = vector4(151.3, -1007.8, -99.0, 180.0),
    exit = vector3(151.3, -1007.8, -99.0),
    storage = vector3(154.1, -1002.8, -99.0),
    wardrobe = vector3(151.9, -1001.5, -99.0),
    storageSlots = 40,
    storageWeight = 25000,
}
