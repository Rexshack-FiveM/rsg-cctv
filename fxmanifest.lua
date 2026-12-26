fx_version 'cerulean'
game 'gta5'
name 'rsg-cctv'
author 'RexShack'
version '1.0.5'
repository 'https://github.com/Rexshack-FiveM/rsg-cctv'
description 'RSG security cameras for FiveM for GTA V Enhanced: public cameras for the police, private cameras for homes and businesses, and evidence of crimes'
shared_scripts { '@rsg-core/shared/locale.lua', '@rsg-core/shared/callback.lua', 'shared/config.lua', 'shared/cameras.lua' }
client_scripts { 'client/main.lua', 'client/view.lua', 'client/place.lua', 'client/page.lua' }
server_scripts { '@oxmysql/lib/MySQL.lua', '@rsg-core/shared/economy.lua', 'server/main.lua', 'server/evidence.lua', 'server/private.lua', 'server/police.lua', 'server/staff.lua' }
ui_page 'html/index.html'
files { 'html/*', 'locales/*.json', 'sql/*.sql' }
dependencies { 'rsg-core', 'oxmysql' }
