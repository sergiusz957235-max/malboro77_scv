fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'my_jobs'
author 'Your Name'
description 'Standalone jobs, courier deliveries and admin commands'
version '1.0.0'

shared_scripts {
    '@ox_lib/init.lua',
    'config.lua',
}

server_scripts {
    'server/main.lua',
}

client_scripts {
    'client/main.lua',
}

dependencies {
    'my_core',
    'ox_lib',
    'ox_target',
}
