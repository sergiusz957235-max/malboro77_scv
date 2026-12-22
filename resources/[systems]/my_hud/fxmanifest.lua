fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'my_hud'
author 'Your Name'
description 'Minimal status, wallet, and vehicle HUD'
version '1.0.0'

ui_page 'html/index.html'

files {
    'html/index.html',
    'html/style.css',
    'html/script.js',
}

client_scripts {
    'client/main.lua',
}

dependencies {
    'my_core',
}
