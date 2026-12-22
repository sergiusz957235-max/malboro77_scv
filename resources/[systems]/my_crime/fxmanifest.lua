fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'my_crime'
author 'Your Name'
description 'Standalone crime records and police dispatch'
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
    'my_factions',
    'ox_lib',
    'oxmysql',
}
