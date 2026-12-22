fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'my_garages'
author 'Your Name'
description 'Standalone vehicle garages and dealership'
version '1.0.0'

shared_scripts {
    '@ox_lib/init.lua',
    'config.lua',
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server/main.lua',
}

client_scripts {
    'client/main.lua',
}

dependencies {
    'addon_vehicles',
    'my_core',
    'ox_lib',
    'ox_target',
    'oxmysql',
}
