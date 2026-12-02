fx_version 'cerulean'
game 'gta5'
lua54 'yes'
name 'vanta-garbagejob'
author 'Vanta Core (based on qb-garbagejob by Kakarot)'
description 'Garbage job for Vanta Core: routes, bags, the truck and the pay are all decided by the server'
version '2.0.0'
repository 'https://github.com/Vanta-Core-FiveM/vanta-garbagejob'

-- Resources that depend on qb-garbagejob keep working.
provide 'qb-garbagejob'

shared_scripts {
    '@vanta-core/shared/locale.lua',
    'locales/en.lua',
    'locales/*.lua',
    'config.lua',
}

-- No PolyZone, qb-menu or progressbar needed: lib/ has the zones, the progress bar and the menu.
client_scripts {
    'lib/client.lua',
    'lib/zones.lua',
    'client/main.lua',
}

server_script 'server/main.lua'

ui_page 'html/index.html'

files {
    'html/index.html',
    'html/vanta.css',
    'html/job.css',
    'html/app.js',
}

dependency 'vanta-core'
