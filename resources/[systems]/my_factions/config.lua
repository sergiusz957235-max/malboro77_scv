Config = {}

Config.factions = {
    police = {
        label = 'LSPD',
        ranks = {
            [0] = 'Cadet',
            [1] = 'Officer',
            [2] = 'Sergeant',
            [3] = 'Commander',
        },
    },
    ems = {
        label = 'EMS',
        ranks = {
            [0] = 'Cadet',
            [1] = 'Paramedic',
            [2] = 'Senior Paramedic',
            [3] = 'Chief',
        },
    },
    ballas = {
        label = 'Ballas',
        ranks = {
            [0] = 'Member',
            [1] = 'Veteran',
            [2] = 'Leader',
        },
    },
    families = {
        label = 'Families',
        ranks = {
            [0] = 'Member',
            [1] = 'Veteran',
            [2] = 'Leader',
        },
    },
    vagos = {
        label = 'Los Santos Vagos',
        ranks = {
            [0] = 'Member',
            [1] = 'Veteran',
            [2] = 'Leader',
        },
    },
}

Config.facilities = {
    accessRadius = 3.0,
    locations = {
        police = vector3(441.2, -981.9, 30.69),
        ems = vector3(307.7, -595.2, 43.28),
    },
    points = {
        police_armory = {
            role = 'police',
            coords = vector3(452.6, -980.0, 30.69),
            label = 'Otwórz zbrojownię',
            icon = 'fa-solid fa-gun',
            shop = 'PoliceArmoury',
        },
        police_wardrobe = {
            role = 'police',
            coords = vector3(461.0, -999.3, 30.69),
            label = 'Otwórz szatnię służbową',
            icon = 'fa-solid fa-shirt',
            action = 'wardrobe',
        },
        police_garage = {
            role = 'police',
            coords = vector3(454.6, -1017.4, 28.4),
            label = 'Otwórz garaż policyjny',
            icon = 'fa-solid fa-square-parking',
            action = 'garage',
            spawn = vector4(449.9, -1025.1, 28.6, 5.0),
        },
        ems_medicine = {
            role = 'ems',
            coords = vector3(306.3687, -601.5139, 43.28406),
            label = 'Otwórz aptekę EMS',
            icon = 'fa-solid fa-kit-medical',
            shop = 'Medicine',
        },
    },
    vehicles = {
        police = 'Vapid Police Cruiser',
        police2 = 'Police Buffalo',
        police3 = 'Police Interceptor',
    },
}
