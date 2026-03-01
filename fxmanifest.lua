fx_version 'cerulean'
game 'gta5'
lua54 'yes'

author 'NightRider18133'
description 'Fuel System'
version '1.4.3'

provide 'ox_fuel'

shared_scripts {
    '@ox_lib/init.lua',
    'config.lua'
}

client_scripts {
    'bridge/bridge_client.lua',
    'core/client.lua'
}

server_scripts {
    'bridge/bridge.lua',
    'core/server.lua'
}

dependencies {
    'ox_lib'
}

escrow_ignore {
    'bridge/*.lua',
    'config.lua',
    'core/*.lua'
}