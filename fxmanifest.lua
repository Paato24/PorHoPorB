fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'burguerking'
author 'PaatoDev'
description 'Trabajo de hamburgueseria para ESX Legacy con pedidos en tiempo real'
version '1.0.0'

ui_page 'web/index.html'

shared_scripts {
    '@ox_lib/init.lua',
    'config.lua'
}

client_scripts {
    'client/main.lua'
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server/main.lua'
}

files {
    'web/index.html',
    'web/style.css',
    'web/app.js'
}

dependencies {
    'es_extended',
    'ox_inventory',
    'ox_lib',
    'ox_target',
    'oxmysql'
}
