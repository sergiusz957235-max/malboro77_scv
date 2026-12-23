fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'my_core'
author 'Your Name'
description 'Standalone character and player core using ox_lib and oxmysql'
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
    'ox_lib',
    'oxmysql',
    'bob74_ipl',
}
