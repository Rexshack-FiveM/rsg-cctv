-- The public cameras: x, y, z, how far they look down, and the way they look. Indoor positions come from the public qb-policejob config, power
-- boxes in the stores are the spot where the clerk hides (the game's own am_hold_up.c). Poles outside are estimates to check in game:
-- /cctvadmin (see DOCS.md) puts up more cameras and moves power boxes without editing this file.
local function cam(x, y, z, pitch, yaw) return { pos = vector3(x, y, z), pitch = pitch + 0.0, yaw = yaw + 0.0 } end
-- A camera on a pole that looks from one place on the ground towards another.
local function pole(x, y, z, tx, ty)
    return { pos = vector3(x, y, z + Config.Pole.height), pitch = -20.0, yaw = math.deg(math.atan(x - tx, ty - y)), pole = true, outside = true }
end

-- The keys are kept with the evidence, so do not change them. store:<n> is the number of the store in rsg-storerobbery.
PublicSites = {
    ['store:1'] = { label = "Sandy Shores, Liquor Ace", cams = { cam(1396.35, 3608.42, 37.20, -35, 145.89) }, box = vector3(1394.85, 3609.51, 34.98) }, -- camera: estimate
    ['store:2'] = { label = "Banham Canyon, 24/7", cams = { cam(-3046.75, 592.49, 9.81, -35, -116.67) }, box = vector3(-3047.51, 588.98, 7.91) },
    ['store:3'] = { label = "Chumash, 24/7", cams = { cam(-3246.49, 1010.41, 14.71, -35, -135.22) }, box = vector3(-3249.11, 1006.56, 12.83) },
    ['store:4'] = { label = "Harmony, 24/7", cams = { cam(539.77, 2664.90, 44.06, -35, -42.95) }, box = vector3(543.08, 2663.97, 42.16) },
    ['store:5'] = { label = "Palomino Freeway, 24/7", cams = { cam(2552.15, 390.91, 110.50, -35, -136.00) }, box = vector3(2549.85, 387.16, 108.62) }, -- camera: estimate
    ['store:6'] = { label = "Senora Freeway, 24/7", cams = { cam(2673.58, 3281.26, 57.54, -35, -80.24) }, box = vector3(2671.35, 3283.14, 55.24) },
    ['store:7'] = { label = "Mount Chiliad, 24/7", cams = { cam(1729.52, 6419.87, 37.26, -35, -160.09) }, box = vector3(1733.97, 6421.49, 35.04) },
    ['store:8'] = { label = "Sandy Shores, 24/7", cams = { cam(1966.24, 3749.55, 34.14, -35, 163.06) }, box = vector3(1958.92, 3746.27, 32.34) },
    ['store:9'] = { label = "Strawberry, 24/7", cams = { cam(23.89, -1342.44, 31.67, -35, -142.92) }, box = vector3(30.57, -1339.78, 29.49) },
    ['store:10'] = { label = "Downtown Vinewood, 24/7", cams = { cam(383.40, 328.92, 105.54, -35, 118.58) }, box = vector3(376.30, 331.82, 103.57) },
    ['store:11'] = { label = "Route 68, Scoops Liquor Barn", cams = { cam(1169.86, 2711.49, 40.43, -35, 127.17) }, box = vector3(1168.97, 2719.12, 37.06) },
    ['store:12'] = { label = "Banham Canyon, Rob's Liquor", cams = { cam(-2966.15, 387.07, 17.39, -35, 32.92) }, box = vector3(-2962.98, 391.98, 15.04) },
    ['store:13'] = { label = "Vespucci Canals, Rob's Liquor", cams = { cam(-1224.87, -911.09, 14.40, -35, -6.78) }, box = vector3(-1218.28, -915.71, 11.33) },
    ['store:14'] = { label = "Murrieta Heights, Rob's Liquor", cams = { cam(1133.02, -978.71, 48.52, -35, -137.30) }, box = vector3(1130.15, -979.28, 46.42) },
    ['store:15'] = { label = "Morningwood, Rob's Liquor", cams = { cam(-1482.90, -380.46, 42.36, -35, 79.53) }, box = vector3(-1479.16, -375.03, 39.16) },
    ['store:16'] = { label = "Grapeseed, LTD", cams = { cam(1709.04, 4929.50, 44.26, -35, 99.00) }, box = vector3(1707.30, 4918.31, 42.06) }, -- camera: estimate
    ['store:17'] = { label = "Little Seoul, LTD", cams = { cam(-718.15, -909.21, 21.49, -35, -137.14) }, box = vector3(-709.80, -907.14, 19.22) },
    ['store:18'] = { label = "Davis, LTD", cams = { cam(-53.14, -1746.71, 31.55, -35, -168.92) }, box = vector3(-40.42, -1751.42, 29.42) },
    ['store:19'] = { label = "Mirror Park, LTD", cams = { cam(1151.93, -320.39, 71.33, -35, -119.45) }, box = vector3(1159.68, -314.25, 69.21) },
    ['store:20'] = { label = "Richman Glen, LTD", cams = { cam(-1832.06, 789.39, 140.44, -35, -91.48) }, box = vector3(-1828.91, 799.61, 138.18) },
    donsstore = { label = "Paleto Bay, Don's Country Store", cams = { cam(166.42, 6634.40, 33.69, -35, 32.0), cam(163.74, 6644.34, 33.69, -35, 168.0), cam(169.54, 6640.89, 33.69, -35, 5.78) } },
    ['bank:pacific'] = { label = 'Downtown Vinewood, Pacific Standard', cams = { cam(257.45, 210.07, 109.08, -25, 28.05), cam(232.86, 221.46, 107.83, -25, -140.91), cam(252.27, 225.52, 103.99, -35, -74.87) } },
    ['bank:hawick'] = { label = 'Hawick, Fleeca', cams = { cam(309.34, -281.44, 55.88, -35, -146.16) } },
    ['bank:legion'] = { label = 'Legion Square, Fleeca', cams = { cam(144.87, -1043.04, 31.02, -35, -143.98) } },
    ['bank:burton'] = { label = 'Burton, Fleeca', cams = { cam(-355.76, -52.51, 50.75, -35, -143.87) } },
    ['bank:delperro'] = { label = 'Del Perro, Fleeca', cams = { cam(-1214.23, -335.86, 39.52, -35, -97.86) } },
    ['bank:ocean'] = { label = 'Great Ocean Highway, Fleeca', cams = { cam(-2958.89, 478.98, 17.41, -35, -34.70) } },
    paleto = { label = 'Paleto Bay, Blaine County Savings', cams = { cam(-102.94, 6467.67, 33.42, -35, 24.66) } },
    jewel = { label = 'Rockford Hills, Vangelico', cams = { cam(-627.54, -239.74, 40.33, -35, 5.78), cam(-627.51, -229.51, 40.24, -35, -95.78), cam(-620.30, -224.31, 40.23, -35, 165.78),
        cam(-622.57, -236.30, 40.31, -35, 5.78) }, box = vector3(-625.79, -216.20, 58.6) }, -- the box is on the roof, at the end of the way up
    casino = { label = 'Vinewood Park Drive, Diamond Casino', cams = { pole(984.0, 60.5, 79.99, 992.5, 76.0), pole(970.0, 18.6, 79.99, 978.4, 18.7) } },
    -- The first camera is one of the game's own; the poles look at the manhole and the loading bay.
    kortz = { label = 'Pacific Bluffs, Kortz Center', cams = { { pos = vector3(-2182.99, 251.08, 187.24), pitch = -45.0, yaw = 96.7, outside = true }, pole(-2297.0, 226.0, 166.77, -2303.97, 218.78), pole(-2341.0, 263.0, 165.32, -2350.10, 261.16) },
        box = vector3(-2230.89, 327.80, 174.59) },
}

-- The public garages of rsg-garages: a pole two metres behind the point where players stand, looking at the parking bays.
for key, g in pairs({
    pillbox = { 'Pillbox Hill', 213.2, -796.05, 29.86, 226.0, -801.5 }, alta = { 'Alta', 274.29, -334.15, 43.92, 265.96, -332.3 },
    vinewood = { 'Vinewood', 69.84, 12.6, 67.96, 57.8, 19.0 }, delperro = { 'Del Perro', -1160.86, -741.41, 18.63, -1167.9, -746.0 },
    vespucci = { 'Vespucci Beach', -1185.32, -1500.64, 3.38, -1190.4, -1498.7 }, airport = { 'Airport', -773.12, -2033.04, 7.88, -779.77, -2040.18 },
    grove = { 'Grove Street', -71.29, -1821.68, 24.94, -66.6, -1826.7 }, docks = { 'Elysian Island', 165.75, -3227.2, 4.89, 164.8, -3220.0 },
    harmony = { 'Harmony', 1137.77, 2663.54, 36.9, 1127.7, 2647.84 }, sandy = { 'Sandy Shores', 1737.03, 3718.88, 33.05, 1725.4, 3716.78 },
    grapeseed = { 'Grapeseed', 2552.68, 4671.8, 32.95, 2550.17, 4681.96 }, paleto = { 'Paleto Bay', 76.88, 6397.3, 30.23, 62.15, 6403.41 },
}) do
    local x, y, z, tx, ty = g[2], g[3], g[4], g[5], g[6]
    local d = math.max(0.1, math.sqrt((tx - x) ^ 2 + (ty - y) ^ 2))
    PublicSites['garage:' .. key] = { label = g[1] .. ' garage', cams = { pole(x - (tx - x) / d * 2.0, y - (ty - y) / d * 2.0, z, tx, ty) } }
end

-- Businesses that can have private cameras. at: where the radius is measured from. world: the routing bucket of the room. ipl: a room that is only loaded while somebody is in it.
-- Homes are asked from rsg-housing.
PrivatePlaces = {
    ['business:tequilala'] = { kind = 'business', label = 'Tequi-la-la', at = vector3(-560.0, 285.0, 82.0), resource = 'rsg-business', id = 'tequilala' },
    ['business:vanillaunicorn'] = { kind = 'business', label = 'Vanilla Unicorn', at = vector3(118.0, -1291.0, 28.5), resource = 'rsg-business', id = 'vanillaunicorn' },
    ['company:importexport'] = { kind = 'company', label = 'Import and export company', at = vector3(1019.12, -2511.69, 28.3), resource = 'rsg-importexport', world = 46001,
        ipl = { 'ex_exec_warehouse_placement_interior_1_int_warehouse_s_dlc_milo_', 'ex_exec_warehouse_placement_interior_0_int_warehouse_m_dlc_milo_', 'ex_exec_warehouse_placement_interior_2_int_warehouse_l_dlc_milo_' } },
    ['carwash:handson'] = { kind = 'company', label = 'Hands On Car Wash', at = vector3(26.39, -1409.89, 28.33), resource = 'rsg-carwash', world = 47001 },
    ['weedshop:smoke'] = { kind = 'company', label = 'Smoke on the Water', at = vector3(-1163.27, -1566.26, 3.43), resource = 'rsg-weedshop', world = 48001 },
    ['helitours:higgins'] = { kind = 'company', label = 'Higgins Helitours', at = vector3(-751.05, -1510.79, 3.99), resource = 'rsg-helitours', world = 49001 },
    ['plant:weapons'] = { kind = 'plant', label = 'Weapons plant', at = vector3(849.60, 3021.70, 41.3), resource = 'rsg-weaponplant', world = 45001 },
}
-- The nightclubs of rsg-nightclubs: the pavement in front of the door.
for key, c in pairs({
    mesa = { 'La Mesa', 759.85, -1332.67, 27.3 }, missionrow = { 'Mission Row', 347.66, -976.34, 29.3 }, strawberry = { 'Strawberry', -118.40, -1258.79, 29.3 },
    vinewoodwest = { 'West Vinewood', 7.89, 219.70, 107.8 }, cypress = { 'Cypress Flats', 868.08, -2098.53, 30.4 }, delperro = { 'Del Perro', -1286.62, -650.11, 26.6 },
    airport = { 'LSIA', -679.07, -2460.94, 13.9 }, elysian = { 'Elysian Island', 192.30, -3167.42, 5.8 }, downtown = { 'Downtown Vinewood', 371.92, 255.04, 103.0 },
    vespucci = { 'Vespucci Canals', -1171.85, -1152.71, 5.7 },
}) do
    PrivatePlaces['club:' .. key] = { kind = 'club', label = 'Nightclub ' .. c[1], at = vector3(c[2], c[3], c[4]), resource = 'rsg-nightclubs', id = key }
end
