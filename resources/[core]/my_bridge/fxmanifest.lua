fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'my_bridge'
author 'Your Name'
description 'Standalone bridge for my_core, illenium-appearance and ox_inventory'
version '1.0.0'

shared_scripts {
    '@ox_lib/init.lua',
    'config.lua',
}

client_scripts {
    'client/main.lua',
}

server_scripts {
    'server/main.lua',
}

dependencies {
    'my_core',
    'ox_lib',
    'ox_target',
    'ox_inventory',
    'illenium-appearance',
}
