fx_version 'cerulean'
game 'gta5'
lua54 'yes'
use_fxv2_oal 'yes'
name 'vanta-scrapyard'
author 'Vanta Core (based on qb-scrapyard by Kakarot)'
description 'Scrapyard for Vanta Core: the wanted list, the cars and the materials are decided by the server'
version '2.0.0'
repository 'https://github.com/Vanta-Core-FiveM/vanta-scrapyard'

-- Resources that look for qb-scrapyard keep working.
provide 'qb-scrapyard'

shared_scripts {
    '@vanta-core/shared/locale.lua',
    'locales/en.lua',
    'config.lua',
}

-- No PolyZone, progressbar or qb-phone: lib/ has the prompts and the timer.
client_scripts {
    'lib/client.lua',
    'lib/spots.lua',
    'client/main.lua',
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server/main.lua',
}

ui_page 'html/index.html'

files {
    'html/index.html',
    'html/vanta.css',
    'html/scrapyard.css',
    'html/app.js',
}

dependencies {
    'vanta-core',
    'oxmysql',
}
