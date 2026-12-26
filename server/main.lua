-- The cameras: where they hang, which ones work, who may watch, and what they can see. The other server files use the table V.
V = {
    core = exports['rsg-core'],
    cams = {},    -- [id] = { id, site, name, pos, pitch, yaw, turn, world, outside, pole, broken, row }
    sites = {},   -- [key] = { key, label, public, cams = { id, ... }, box, dark, owner, share, warrant, ... }
    viewers = {}, -- [src] = { cam, back, started }
    ready = false,
}
local core, cams, sites, viewers = V.core, V.cams, V.sites, V.viewers
local RES = GetCurrentResourceName()
local busy, last = {}, {} -- cleared on logout: Enhanced reuses server IDs

function V.fail(err, arg) return { ok = false, err = err, arg = arg } end
local fail = V.fail
function V.notify(src, key, kind, ...) core:Notify(src, { description = L(key, ...), type = kind or 'info', icon = 'shield' }) end
function V.log(on, event, data) if on then core:Log('cctv', event, data) end end
function V.up(name) return GetResourceState(name) == 'started' end
-- Asks another resource. nil when it is not running or something goes wrong there.
function V.ask(resource, fn, ...)
    if not V.up(resource) then return nil end
    local args = table.pack(...)
    local ok, res = pcall(function() return exports[resource][fn](exports[resource], table.unpack(args, 1, args.n)) end)
    if ok then return res end
end

function V.pos(src)
    local ped = GetPlayerPed(src)
    if ped and ped ~= 0 then return GetEntityCoords(ped), ped end
end
function V.gap(a, b)
    if GetPlayerRoutingBucket(a) ~= GetPlayerRoutingBucket(b) then return math.huge end
    local x, y = V.pos(a), V.pos(b)
    return x and y and #(x - y) or math.huge
end
function V.nameOf(src)
    local d = core:GetPlayerData(src)
    local ci = d and d.charinfo or {}
    local name = ('%s %s'):format(ci.firstname or '', ci.lastname or ''):gsub('^%s+', ''):gsub('%s+$', '')
    return name ~= '' and name:sub(1, 60) or '-'
end
-- Typed by a player: one line, without control characters, or nil when it is too short.
function V.text(value, min, max)
    if type(value) ~= 'string' or #value > max * 4 then return nil end
    value = value:gsub('[%c]', ' '):gsub('%s+', ' '):gsub('^ ', ''):gsub(' $', '')
    local n = utf8.len(value)
    return n and n >= min and n <= max and value or nil
end
function V.num(v, min, max)
    v = tonumber(v)
    return v and v == v and v >= min and v <= max and v + 0.0 or nil
end
-- True when the player did not do the same thing within the last ms.
function V.slow(src, what, ms)
    local now = GetGameTimer()
    last[src] = last[src] or {}
    if last[src][what] and now - last[src][what] < ms then return false end
    last[src][what] = now
    return true
end
function V.able(src) return core:GetCitizenId(src) ~= nil and core:IsDead(src) == false and not Player(src).state.rsg_cuffed end

-- An officer who may use the police part, and the rank.
function V.officer(src)
    local job = core:GetJob(src)
    if type(job) ~= 'table' or job.name ~= Config.PoliceJob then return false end
    if V.up('rsg-police') and V.ask('rsg-police', 'IsOnDuty', src) ~= true then return false end
    return true, tonumber(job.grade) or 0
end

-- One request at a time per player: most of them wait for the database.
function V.guarded(name, fn)
    Callback.register(name, function(src, ...)
        if not V.ready then return fail('err_generic') end
        if busy[src] then return fail('err_busy') end
        busy[src] = true
        local ok, res = pcall(fn, src, ...)
        busy[src] = nil
        if not ok then print(('^1[rsg-cctv] %s failed: %s^0'):format(name, res)) return fail('err_generic') end
        return res
    end)
end

---------------------------------------------------------------- what is where
function V.site(key, label)
    if not sites[key] then sites[key] = { key = key, label = label or key, cams = {}, access = {}, owner = '', share = false, warrant = 0 } end
    return sites[key]
end

function V.addCam(c)
    cams[c.id] = c
    local list = V.site(c.site).cams
    list[#list + 1] = c.id
    return c
end
function V.dropCam(id)
    local c = cams[id]
    if not c then return end
    cams[id] = nil
    for i, x in ipairs(sites[c.site].cams) do if x == id then table.remove(sites[c.site].cams, i) break end end
    for src, v in pairs(viewers) do if v.cam == id then V.stopView(src, 'lost') end end
end

function V.works(c) return not c.broken and not sites[c.site].dark end

for key, s in pairs(PublicSites) do
    local site = V.site(key, s.label)
    site.public, site.box = true, s.box
    for i, c in ipairs(s.cams) do
        V.addCam({ id = ('%s#%d'):format(key, i), site = key, name = L('camera_n', i), pos = c.pos, pitch = c.pitch, yaw = c.yaw, turn = c.yaw, world = 0, outside = c.outside, pole = c.pole, static = true })
    end
end

---------------------------------------------------------------- what every game draws and may shoot at
local worldOf = {} -- [src] = the world whose cameras this player has

local function listFor(world)
    local list, boxes = {}, {}
    for id, c in pairs(cams) do
        if c.world == world then
            list[#list + 1] = { id = id, x = c.pos.x, y = c.pos.y, z = c.pos.z, turn = c.turn, pole = c.pole, outside = c.outside, broken = c.broken and true or nil, static = c.static }
        end
    end
    if world == 0 then
        for key, s in pairs(sites) do if s.box then boxes[#boxes + 1] = { site = key, x = s.box.x, y = s.box.y, z = s.box.z, dark = s.dark and true or nil } end end
    end
    return { cams = list, boxes = boxes }
end

local function send(src, world, data)
    worldOf[src] = world
    TriggerClientEvent('rsg-cctv:client:cams', src, data or listFor(world))
end
-- Something changed in a world: everybody there gets the new list. Changes in quick succession go out together.
local pending = {}
function V.changed(world)
    if pending[world] then return end
    pending[world] = true
    SetTimeout(250, function()
        pending[world] = nil
        local data
        for src, w in pairs(worldOf) do
            if w == world then
                data = data or listFor(world)
                send(src, world, data)
            end
        end
    end)
end

RegisterNetEvent('rsg-cctv:server:hello', function()
    local src = source
    if V.slow(src, 'hello', 5000) then send(src, GetPlayerRoutingBucket(src)) end
end)

---------------------------------------------------------------- sight
local function direction(c)
    local yaw, pitch = math.rad(c.yaw), math.rad(c.pitch)
    return vector3(-math.sin(yaw) * math.cos(pitch), math.cos(yaw) * math.cos(pitch), math.sin(pitch))
end
-- Whether a place is in the picture. Walls are not known here.
function V.sees(c, pos)
    local d = pos - c.pos
    local len = #d
    if len > (c.outside and Config.Sight.outside or Config.Sight.range) then return false end
    if len < 1.0 then return true end
    c.dir = c.dir or direction(c)
    return (d.x * c.dir.x + d.y * c.dir.y + d.z * c.dir.z) / len >= math.cos(math.rad(Config.Sight.angle))
end
-- The working cameras that see a place. site: also those of this site which are close enough, whatever way they point.
function V.watching(pos, world, site)
    local list = {}
    for _, c in pairs(cams) do
        if c.world == world and V.works(c) and (V.sees(c, pos) or (site and c.site == site and #(c.pos - pos) <= Config.Sight.room)) then list[#list + 1] = c end
    end
    table.sort(list, function(a, b) return #(a.pos - pos) < #(b.pos - pos) end)
    return list
end

---------------------------------------------------------------- breaking and repairing
function V.breakCam(c, src)
    c.broken = true
    if c.row then MySQL.update('UPDATE rsg_cctv_cameras SET broken = 1 WHERE id = ?', { c.row }) end
    local site = sites[c.site]
    if site.public then c.fixAt = os.time() + Config.RepairMinutes * 60 end
    for id, v in pairs(viewers) do if v.cam == c.id then V.stopView(id, 'lost') end end
    V.changed(c.world)
    V.log(Config.LogSabotage, 'shot', { src = src, title = 'Security camera shot', level = 'info', fields = { { name = 'Place', value = site.label }, { name = 'Camera', value = c.name } } })
end
function V.fixCam(c)
    c.broken, c.fixAt = nil, nil
    if c.row then MySQL.update('UPDATE rsg_cctv_cameras SET broken = 0 WHERE id = ?', { c.row }) end
    V.changed(c.world)
end

local MELEE = { weapon_knife = true, weapon_bat = true, weapon_nightstick = true, weapon_flashlight = true, weapon_stungun = true, weapon_unarmed = true }

-- A player's bullet hit something next to a camera. Only their own game knows where bullets land.
RegisterNetEvent('rsg-cctv:server:hit', function(id)
    local src = source
    if not Config.Shoot or not V.ready or type(id) ~= 'string' or not V.slow(src, 'hit', 300) then return end
    local c, pos = cams[id], V.pos(src)
    if not c or c.broken or not pos or not V.able(src) or GetPlayerRoutingBucket(src) ~= c.world or #(pos - c.pos) > Config.HitDistance + 5.0 then return end
    if V.up('rsg-inventory') then
        local w = V.ask('rsg-inventory', 'GetCurrentWeapon', src)
        if not w or MELEE[w.name] then return end
    end
    if V.works(c) and V.sees(c, pos) then V.crime(src, 'sabotage', { cams = { c } }) end -- the last thing it saw
    V.breakCam(c, src)
end)

-- The power of a place. The time is measured here.
local cutting = {} -- [src] = { site, at }
local function atBox(src, key)
    local s = type(key) == 'string' and sites[key]
    if not s or not s.box or not V.able(src) or GetPlayerRoutingBucket(src) ~= 0 then return end
    local pos, ped = V.pos(src)
    if not pos or GetVehiclePedIsIn(ped, false) ~= 0 or #(pos - s.box) > Config.Power.distance + 1.5 then return end
    return s
end
V.guarded('cut', function(src, key)
    local s = atBox(src, key)
    if not s then return fail('err_generic') end
    if s.dark then return fail('err_dark') end
    if V.officer(src) then return fail('err_police') end
    cutting[src] = { site = key, at = GetGameTimer() }
    return { ok = true, seconds = Config.Power.seconds }
end)
V.guarded('cutDone', function(src, key)
    local w, s = cutting[src], atBox(src, key)
    cutting[src] = nil
    if not s or not w or w.site ~= key or GetGameTimer() - w.at < Config.Power.seconds * 1000 - 500 or s.dark then return fail('err_generic') end
    V.crime(src, 'sabotage', { site = key })
    s.dark = os.time() + Config.Power.minutes * 60
    for id, v in pairs(viewers) do if cams[v.cam] and cams[v.cam].site == key then V.stopView(id, 'lost') end end
    V.changed(0)
    V.notify(src, 'power_cut', 'success', Config.Power.minutes)
    V.log(Config.LogSabotage, 'power', { src = src, title = 'Power of the security cameras cut', level = 'info', fields = { { name = 'Place', value = s.label } } })
    return { ok = true }
end)

---------------------------------------------------------------- who may watch
-- Public places: officers. Private ones: the owner and who they chose; officers with the owner's permission or a warrant.
function V.mayWatch(src, site)
    if site.public then return (V.officer(src)) end
    local cid, owner = core:GetCitizenId(src), V.ownerOf(site.key)
    if not cid or not owner then return false end
    if owner == cid or site.access[cid] then return true end
    return (site.share or site.warrant > os.time()) and (V.officer(src))
end

function V.stopView(src, why)
    local v = viewers[src]
    if not v then return end
    viewers[src] = nil
    if v.moved and GetPlayerRoutingBucket(src) == v.moved then SetPlayerRoutingBucket(src, 0) end
    TriggerClientEvent('rsg-cctv:client:stop', src, why)
end

-- Somebody else is near the place where the watcher's body would disappear.
local function company(src)
    for _, id in ipairs(GetPlayers()) do
        id = tonumber(id)
        if id ~= src and V.gap(src, id) <= Config.Inside.clear then return true end
    end
    return false
end

-- Whether this player can watch this camera now: an error key when not.
local function refuse(src, c)
    if not V.able(src) then return 'err_generic' end
    if not V.mayWatch(src, sites[c.site]) then return 'err_access' end
    if not V.works(c) then return 'err_offline' end
end

V.guarded('watch', function(src, id)
    local c = type(id) == 'string' and cams[id]
    if not c then return fail('err_generic') end
    local err = refuse(src, c)
    if err then return fail(err) end
    if not V.slow(src, 'watch', Config.ViewCooldown * 500) then return fail('err_busy') end
    local v, bucket = viewers[src], GetPlayerRoutingBucket(src)
    local home = v and v.moved and 0 or bucket -- the world the player really is in
    local _, ped = V.pos(src)
    local vehicle = ped and GetVehiclePedIsIn(ped, false) or 0
    if vehicle ~= 0 and (GetPedInVehicleSeat(vehicle, -1) ~= ped or #GetEntityVelocity(vehicle) > 1.0) then return fail('err_vehicle') end
    if c.world ~= home then
        if home ~= 0 then return fail('err_inside') end
        if vehicle ~= 0 then return fail('err_vehicle') end
        if not (v and v.moved) and company(src) then return fail('err_company') end
    end
    if not v then
        v = { started = os.time() }
        viewers[src] = v
    end
    v.cam = id
    if c.world ~= bucket then
        if c.world ~= 0 then SetRoutingBucketPopulationEnabled(c.world, false) end
        SetPlayerRoutingBucket(src, c.world)
    end
    v.moved = c.world ~= home and c.world or nil
    if v.moved then v.till = v.till or os.time() + Config.Inside.seconds else v.till = nil end
    local list, site = {}, sites[c.site]
    for _, x in ipairs(site.cams) do list[#list + 1] = x end
    return { ok = true, cam = { id = id, name = c.name, x = c.pos.x, y = c.pos.y, z = c.pos.z, pitch = c.pitch, yaw = c.yaw, outside = c.outside, ipl = PrivatePlaces[c.site] and c.world ~= 0 and PrivatePlaces[c.site].ipl or nil },
        label = site.label, list = list, seconds = v.till and math.max(0, v.till - os.time()) or nil }
end)
RegisterNetEvent('rsg-cctv:server:unwatch', function() V.stopView(source, 'done') end)

---------------------------------------------------------------- every second
local function tick(now)
    for id, c in pairs(cams) do if c.fixAt and now >= c.fixAt then V.fixCam(cams[id]) end end
    for _, s in pairs(sites) do
        if s.dark and now >= s.dark then
            s.dark = nil
            V.changed(0)
        end
    end
    local list = {}
    for src in pairs(viewers) do list[#list + 1] = src end
    for _, src in ipairs(list) do
        local v = viewers[src]
        local c = v and cams[v.cam]
        if v then
            if not c or refuse(src, c) then V.stopView(src, 'lost')
            elseif GetPlayerRoutingBucket(src) ~= c.world then v.moved = nil V.stopView(src, 'lost') -- something else moved the player
            elseif v.till and now >= v.till then V.stopView(src, 'time') end
        end
    end
end

CreateThread(function()
    while true do
        Wait(1000)
        local ok, err = pcall(tick, os.time())
        if not ok then print(('^1[rsg-cctv] %s^0'):format(err)) end
        for _, id in ipairs(GetPlayers()) do -- somebody went into another world
            local src = tonumber(id)
            local world = GetPlayerRoutingBucket(src)
            if worldOf[src] and worldOf[src] ~= world then send(src, world) end
        end
    end
end)

---------------------------------------------------------------- start and end
CreateThread(function()
    if Config.AutoDatabase then
        for statement in (LoadResourceFile(RES, 'sql/rsg-cctv.sql') or ''):gmatch('[^;]+') do
            if statement:find('%S') then MySQL.query.await(statement) end
        end
    end
    if Config.KeepDays > 0 then MySQL.query.await('DELETE FROM rsg_cctv_evidence WHERE created < ?', { os.time() - Config.KeepDays * 86400 }) end
    for _, r in ipairs(MySQL.query.await('SELECT * FROM rsg_cctv_sites') or {}) do
        local s = V.site(r.site, r.label ~= '' and r.label or nil)
        s.owner, s.share, s.warrant, s.warrantBy, s.warrantWhy = r.owner, tonumber(r.share) == 1 or r.share == true, tonumber(r.warrant) or 0, r.warrant_by, r.warrant_why
        local x, y, z = tostring(r.box):match('^(%S+) (%S+) (%S+)$')
        if x and s.public then s.box = vector3(tonumber(x) + 0.0, tonumber(y) + 0.0, tonumber(z) + 0.0) end
    end
    for _, r in ipairs(MySQL.query.await('SELECT * FROM rsg_cctv_access') or {}) do V.site(r.site).access[r.citizenid] = r.name end
    for _, r in ipairs(MySQL.query.await('SELECT * FROM rsg_cctv_cameras ORDER BY id') or {}) do
        local world, public = tonumber(r.world) or 0, PublicSites[r.site] ~= nil
        local broken = not public and (r.broken == true or tonumber(r.broken) == 1) or nil
        V.addCam({ id = 'c' .. r.id, row = r.id, site = r.site, name = r.name, pos = vector3(r.x + 0.0, r.y + 0.0, r.z + 0.0), pitch = r.pitch + 0.0, yaw = r.yaw + 0.0, turn = r.turn + 0.0,
            world = world, outside = world == 0, broken = broken })
    end
    V.ready = true
    V.changed(0)
end)

local function gone(src)
    V.stopView(src, 'done')
    busy[src], last[src], cutting[src], worldOf[src] = nil, nil, nil, nil
    if V.forget then V.forget(src) end
end
AddEventHandler('playerDropped', function() gone(source) end)
AddEventHandler('rsg-core:server:playerUnloaded', function(src)
    local world = worldOf[src]
    gone(src)
    worldOf[src] = world -- still connected, at the character screen
end)
AddEventHandler('onResourceStop', function(res)
    if res ~= RES then return end
    local list = {}
    for src in pairs(viewers) do list[#list + 1] = src end
    for _, src in ipairs(list) do V.stopView(src, 'done') end
end)
