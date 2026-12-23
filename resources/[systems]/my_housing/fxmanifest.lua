fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'my_housing'
author 'Your Name'
description 'Purchasable homes with private storage, wardrobe, and MLO support'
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
    'illenium-appearance',
    'my_bridge',
    'my_core',
    'ox_inventory',
    'ox_lib',
    'oxmysql',
    'ox_target',
}
