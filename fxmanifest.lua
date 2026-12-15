shared_script '@esxlogs90bad830/init.lua'
fx_version 'cerulean'
game 'gta5'
lua54 'yes'

author 'Lama224'
description 'Job vinaře pro ESX + ox_lib + ox_target + ox_inventory + oxmysql (aim placement + NUI info)'
version '1.1.0'

ui_page 'html/index.html'

files {
    'html/index.html',
    'html/style.css',
    'html/script.js'
}

dependencies {
    'es_extended',
    'ox_lib',
    'ox_target',
    'ox_inventory',
    'oxmysql'
}

shared_scripts {
    '@es_extended/imports.lua',
    '@ox_lib/init.lua',
    'config.lua'
}

client_scripts {
    'client/main.lua',
    'client/winery.lua',
    'client/placer.lua'
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server/webhooks.lua',
    'server/main.lua'
}
