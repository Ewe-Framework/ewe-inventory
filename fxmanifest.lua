-- CFX Settings
fx_version 'cerulean'
game 'gta5'

-- Resource Information
author 'Ewe Framework'
description 'Inventory System'
url 'https://www.eweframework.dev'
version '0.0.1'

-- Manifest
client_scripts {
    'client/equipment.lua',
    'client/main.lua',
    'client/interactions.lua',
    'client/interactions/*.lua'
}

shared_scripts {
    'config/main.lua',
    'config/equipment.lua',
    'config/vehicles.lua',
    'locales/*.lua'
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'config/items.lua',
    'config/weapons.lua',
    'config/wearables.lua',
    'server/grid.lua',
    'server/storage.lua','server/access.lua','server/api.lua','server/main.lua'
}

ui_page 'web/index.html'

files {
    'web/*',
    'web/images/*'
}

dependencies {
    'ewe-core',
    'ewe-ui',
    'oxmysql',
    '/onesync'
}
