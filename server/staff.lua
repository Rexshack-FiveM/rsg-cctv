-- Staff: more public cameras, other places for power boxes, and repairs. /cctvadmin [cam|box|delete|repair] [place]
local core, sites, cams, fail = V.core, V.sites, V.cams, V.fail
if not Config.StaffCommand then return end

local function staff(src) return src > 0 and IsPlayerAceAllowed(src, Config.Ace) end
local function log(src, title, site) V.log(Config.LogAdmin, 'admin', { src = src, title = title, level = 'admin', fields = { { name = 'Place', value = site.label } } }) end

local function closest(src)
    local pos, best, dist = V.pos(src), nil, math.huge
    for _, c in pairs(cams) do
        local d = pos and c.world == GetPlayerRoutingBucket(src) and #(c.pos - pos) or math.huge
        if d < dist then best, dist = c, d end
    end
    return best, dist
end

local placing = {} -- [src] = site key
RegisterCommand(Config.StaffCommand, function(src, args)
    if src == 0 then return print('Use this command in game.') end
    if not staff(src) then return V.notify(src, 'err_staff', 'error') end
    if not V.ready then return end
    local what, key = args[1], args[2]
    local near, dist = closest(src)
    if what == 'delete' then
        if not near or dist > 10.0 or not near.row or not sites[near.site].public then return V.notify(src, 'err_no_camera', 'warn') end
        local site = sites[near.site]
        V.dropCam(near.id)
        MySQL.update('DELETE FROM rsg_cctv_cameras WHERE id = ?', { near.row })
        V.changed(near.world)
        log(src, 'Public camera removed by staff', site)
        return V.notify(src, 'done', 'success')
    end
    -- Without a name: the place of the nearest camera.
    local site = sites[key or near and near.site or '']
    if (what ~= 'cam' and what ~= 'box' and what ~= 'repair') or not site or not site.public then
        local list = {}
        for k, s in pairs(sites) do if s.public then list[#list + 1] = k end end
        table.sort(list)
        TriggerClientEvent('rsg-cctv:client:places', src, list)
        return V.notify(src, 'usage', 'info', Config.StaffCommand)
    end
    if what == 'repair' then
        for _, id in ipairs(site.cams) do if cams[id].broken then V.fixCam(cams[id]) end end
        site.dark = nil
        V.changed(0)
        log(src, 'Cameras repaired by staff', site)
        return V.notify(src, 'done', 'success')
    end
    if GetPlayerRoutingBucket(src) ~= 0 then return V.notify(src, 'err_inside', 'warn') end
    if what == 'box' then
        site.box = V.pos(src)
        CreateThread(function() V.saveSite(site) end)
        V.changed(0)
        log(src, 'Power box moved by staff', site)
        return V.notify(src, 'done', 'success')
    end
    placing[src] = site.key
    TriggerClientEvent('rsg-cctv:client:place', src, site.label, true)
end, false)

V.guarded('placePublic', function(src, d)
    local site = sites[placing[src] or '']
    placing[src] = nil
    if not staff(src) or not site or GetPlayerRoutingBucket(src) ~= 0 then return fail('err_generic') end
    local at, pitch, yaw, turn = V.placement(src, d)
    if not at then return fail('err_generic') end
    if not V.newCam(site.key, L('camera_n', #site.cams + 1), 0, at, pitch, yaw, turn) then return fail('err_generic') end
    log(src, 'Public camera put up by staff', site)
    return { ok = true }
end)
AddEventHandler('playerDropped', function() placing[source] = nil end)
