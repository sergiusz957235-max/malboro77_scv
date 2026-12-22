fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'my_factions'
author 'Your Name'
description 'Standalone character faction membership'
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
    'my_core',
    'ox_lib',
    'oxmysql',
}
