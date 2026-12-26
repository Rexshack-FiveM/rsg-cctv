-- Private cameras: putting them up, and the owner's page on the phone. Cameras belong to the place: whoever owns it now decides about them.
local core, sites, cams, guarded, fail = V.core, V.sites, V.cams, V.guarded, V.fail
local inv = exports['rsg-inventory']

-- The character who owns a private place now, or nil when nobody does or the resource that knows is not running.
local function askOwner(key)
    local kind, id = key:match('^(%a+):(.+)$')
    if kind == 'home' then
        for _, h in ipairs(V.ask('rsg-housing', 'GetTaken') or {}) do if tostring(h.key) == id then return h.owner end end
        return nil
    end
    local p = PrivatePlaces[key]
    if not p then return nil end
    if p.kind == 'business' then return V.ask(p.resource, 'GetOwner', p.id) end
    if p.kind == 'club' then return V.ask(p.resource, 'GetClubOwner', p.id) end
    return V.ask(p.resource, 'GetOwner')
end

local function saveSite(s)
    MySQL.query.await([[INSERT INTO rsg_cctv_sites (site, owner, label, share, warrant, warrant_by, warrant_why, box) VALUES (?, ?, ?, ?, ?, ?, ?, ?)
        ON DUPLICATE KEY UPDATE owner = VALUES(owner), label = VALUES(label), share = VALUES(share), warrant = VALUES(warrant), warrant_by = VALUES(warrant_by), warrant_why = VALUES(warrant_why), box = VALUES(box)]],
        { s.key, s.owner or '', s.label:sub(1, 80), s.share and 1 or 0, s.warrant or 0, s.warrantBy or '', s.warrantWhy or '', s.box and ('%.2f %.2f %.2f'):format(s.box.x, s.box.y, s.box.z) or '' })
end
V.saveSite = saveSite

-- A new owner does not get the old one's guests, permissions and recordings.
function V.ownerOf(key)
    local s, owner = sites[key], askOwner(key)
    if type(owner) ~= 'string' or owner == '' then return nil end
    if s and s.owner ~= owner then
        s.owner, s.share, s.warrant, s.access = owner, false, 0, {}
        CreateThread(function()
            MySQL.query.await('DELETE FROM rsg_cctv_access WHERE site = ?', { key })
            MySQL.query.await('DELETE FROM rsg_cctv_evidence WHERE site = ?', { key })
            saveSite(s)
        end)
    end
    return owner
end

local function homeOf(id)
    local h = V.ask('rsg-housing', 'GetHome', id)
    return h and h.door and h or nil
end

-- The place this player owns and stands at: { key, label, kind, at }.
local function placeAt(src)
    local cid, pos, world = core:GetCitizenId(src), V.pos(src), GetPlayerRoutingBucket(src)
    if not cid or not pos then return nil end
    local function mine(key) return askOwner(key) == cid end
    if world ~= 0 then
        local home = V.ask('rsg-housing', 'GetHomeOf', src)
        if home then
            for _, h in ipairs(V.ask('rsg-housing', 'GetPlayerHomes', cid) or {}) do if h.id == home then return { key = 'home:' .. home, label = h.name, kind = 'home' } end end
            return nil
        end
        local club = V.ask('rsg-nightclubs', 'GetClubOf', src)
        for key, p in pairs(PrivatePlaces) do
            if (p.world == world or (p.kind == 'club' and p.id == club)) and mine(key) then return { key = key, label = p.label, kind = p.kind } end
        end
        return nil
    end
    local best, dist = nil, math.huge
    for key, p in pairs(PrivatePlaces) do
        local d = #(pos - p.at)
        if d <= Config.Private[p.kind].radius and d < dist and mine(key) then best, dist = { key = key, label = p.label, kind = p.kind, at = p.at }, d end
    end
    for _, h in ipairs(V.ask('rsg-housing', 'GetPlayerHomes', cid) or {}) do
        local home = homeOf(h.id)
        if home then
            local at = vector3(home.door.x, home.door.y, home.door.z)
            local d = #(pos - at)
            if d <= Config.Private.home.radius and d < dist then best, dist = { key = 'home:' .. h.id, label = h.name, kind = 'home', at = at }, d end
        end
    end
    return best
end

local function full(p) return sites[p.key] ~= nil and #sites[p.key].cams >= Config.Private[p.kind].max end

-- What the player's game sent about a new camera. Returns nil when it cannot be right.
function V.placement(src, d)
    if type(d) ~= 'table' then return nil end
    local x, y, z = V.num(d.x, -20000, 20000), V.num(d.y, -20000, 20000), V.num(d.z, -500, 3000)
    local pitch, yaw, turn = V.num(d.pitch, -89, 45), V.num(d.yaw, -720, 720), V.num(d.turn, -720, 720)
    local pos = V.pos(src)
    if not x or not y or not z or not pitch or not yaw or not turn or not pos then return nil end
    local at = vector3(x, y, z)
    if #(at - pos) > 8.0 then return nil end
    return at, pitch, yaw % 360.0, turn % 360.0
end

function V.newCam(site, name, world, at, pitch, yaw, turn)
    local id = MySQL.insert.await('INSERT INTO rsg_cctv_cameras (site, name, world, x, y, z, pitch, yaw, turn, broken, created) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, 0, ?)',
        { site, name, world, at.x, at.y, at.z, pitch, yaw, turn, os.time() })
    if not id then return nil end
    local c = V.addCam({ id = 'c' .. id, row = id, site = site, name = name, pos = at, pitch = pitch, yaw = yaw, turn = turn, world = world, outside = world == 0 })
    V.changed(world)
    return c
end

local function use(src)
    if not V.ready or not V.able(src) then return end
    local _, ped = V.pos(src)
    if not ped or GetVehiclePedIsIn(ped, false) ~= 0 then return V.notify(src, 'err_vehicle', 'warn') end
    local p = placeAt(src)
    if not p then return V.notify(src, 'err_not_yours', 'warn') end
    if full(p) then return V.notify(src, 'err_full', 'warn', Config.Private[p.kind].max) end
    inv:CloseInventory(src)
    TriggerClientEvent('rsg-cctv:client:place', src, p.label)
end

guarded('place', function(src, d)
    if not V.able(src) then return fail('err_generic') end
    local p = placeAt(src)
    if not p then return fail('err_not_yours') end
    if full(p) then return fail('err_full', Config.Private[p.kind].max) end
    local at, pitch, yaw, turn = V.placement(src, d)
    if not at then return fail('err_generic') end
    if p.at and #(at - p.at) > Config.Private[p.kind].radius + 3.0 then return fail('err_far') end
    if not inv:RemoveItem(src, Config.Item.name, 1) then return fail('err_no_item') end
    local s, cid = V.site(p.key, p.label), core:GetCitizenId(src)
    s.label = p.label
    if s.owner ~= cid then V.ownerOf(p.key) end
    local n = 1
    for _, id in ipairs(s.cams) do n = math.max(n, (tonumber(cams[id].name:match('(%d+)$')) or 0) + 1) end
    local ok, c = pcall(V.newCam, p.key, L('camera_n', n), GetPlayerRoutingBucket(src), at, pitch, yaw, turn)
    if not ok or not c then
        if not ok then print(('^1[rsg-cctv] %s^0'):format(c)) end
        inv:AddItem(src, Config.Item.name, 1)
        return fail('err_generic')
    end
    saveSite(s)
    V.log(Config.LogPrivate, 'placed', { src = src, title = 'Security camera put up', level = 'info', fields = { { name = 'Place', value = p.label } } })
    return { ok = true }
end)

---------------------------------------------------------------- the owner's page
function V.camView(c)
    return { id = c.id, name = c.name, broken = c.broken and true or nil, works = V.works(c), outside = c.outside and true or nil }
end
local function siteView(s, cid)
    local list, people, mine = {}, {}, V.ownerOf(s.key) == cid
    for _, id in ipairs(s.cams) do list[#list + 1] = V.camView(cams[id]) end
    if mine then for id, name in pairs(s.access) do people[#people + 1] = { cid = id, name = name } end end
    table.sort(people, function(a, b) return a.name < b.name end)
    return { key = s.key, label = s.label, mine = mine, cams = list, people = people, share = mine and s.share or nil,
        warrant = mine and s.warrant > os.time() and { till = s.warrant, by = s.warrantBy, why = s.warrantWhy } or nil }
end
local function page(src)
    local cid, list = core:GetCitizenId(src), {}
    for key, s in pairs(sites) do
        if not s.public and #s.cams > 0 then
            local owner = V.ownerOf(key)
            if owner and (owner == cid or s.access[cid]) then list[#list + 1] = siteView(s, cid) end
        end
    end
    table.sort(list, function(a, b) return a.label < b.label end)
    return { ok = true, sites = list, repair = math.floor(Economy.Price('service', Config.RepairPrice)), max = Config.MaxAccess, days = Config.KeepDays }
end
guarded('mine', page)

-- A camera or place of the player who asks.
local function own(src, key)
    local s = type(key) == 'string' and sites[key]
    if not s or s.public or not V.able(src) or V.ownerOf(key) ~= core:GetCitizenId(src) then return nil end
    return s
end
local function ownCam(src, id)
    local c = type(id) == 'string' and cams[id]
    return c and own(src, c.site) and c or nil
end

guarded('rename', function(src, id, name)
    local c = ownCam(src, id)
    name = V.text(name, 1, 30)
    if not c then return fail('err_access') end
    if not name then return fail('err_text') end
    c.name = name
    MySQL.update.await('UPDATE rsg_cctv_cameras SET name = ? WHERE id = ?', { name, c.row })
    return page(src)
end)

guarded('remove', function(src, id)
    local c = ownCam(src, id)
    if not c then return fail('err_access') end
    if not c.broken and not inv:CanCarryItem(src, Config.Item.name, 1) then return fail('err_carry') end
    local label, whole = sites[c.site].label, not c.broken
    V.dropCam(id)
    MySQL.query.await('DELETE FROM rsg_cctv_cameras WHERE id = ?', { c.row })
    V.changed(c.world)
    if whole then inv:AddItem(src, Config.Item.name, 1) end
    V.log(Config.LogPrivate, 'removed', { src = src, title = 'Security camera taken down', level = 'info', fields = { { name = 'Place', value = label } } })
    return page(src)
end)

guarded('repair', function(src, id)
    local c = ownCam(src, id)
    if not c then return fail('err_access') end
    if not c.broken then return page(src) end
    local price = math.floor(Economy.Price('service', Config.RepairPrice))
    if price > 0 then
        if not core:RemoveMoney(src, Config.PayFrom, price, 'service:cctv_repair') then return fail('err_money', price) end
        Economy.Collect(price, 'service:cctv_repair')
    end
    V.fixCam(c)
    V.log(Config.LogPrivate, 'repaired', { src = src, title = 'Security camera repaired', level = 'info', fields = { { name = 'Place', value = sites[c.site].label }, { name = 'Paid', value = '$' .. price } } })
    return page(src)
end)

guarded('share', function(src, key, on)
    local s = own(src, key)
    if not s then return fail('err_access') end
    s.share = on == true
    saveSite(s)
    return page(src)
end)

guarded('people', function(src)
    local list = {}
    for _, id in ipairs(GetPlayers()) do
        id = tonumber(id)
        if id ~= src and core:GetCitizenId(id) and V.gap(src, id) <= Config.PersonDistance then list[#list + 1] = { id = id, name = V.nameOf(id) } end
    end
    return { ok = true, near = list }
end)

guarded('invite', function(src, key, target)
    local s = own(src, key)
    if not s then return fail('err_access') end
    target = math.tointeger(target)
    local cid = target and target > 0 and target ~= src and core:GetCitizenId(target)
    if not cid or V.gap(src, target) > Config.PersonDistance + 2.0 then return fail('err_person') end
    local n = 0
    for _ in pairs(s.access) do n = n + 1 end
    if not s.access[cid] and n >= Config.MaxAccess then return fail('err_people', Config.MaxAccess) end
    s.access[cid] = V.nameOf(target)
    MySQL.query.await('INSERT INTO rsg_cctv_access (site, citizenid, name) VALUES (?, ?, ?) ON DUPLICATE KEY UPDATE name = VALUES(name)', { key, cid, s.access[cid] })
    V.notify(target, 'access_given', 'info', s.label)
    V.log(Config.LogPrivate, 'access', { src = src, target = target, title = 'May watch security cameras', level = 'info', fields = { { name = 'Place', value = s.label } } })
    return page(src)
end)
guarded('revoke', function(src, key, cid)
    local s = own(src, key)
    if not s then return fail('err_access') end
    if type(cid) == 'string' and s.access[cid] then
        s.access[cid] = nil
        MySQL.query.await('DELETE FROM rsg_cctv_access WHERE site = ? AND citizenid = ?', { key, cid })
    end
    return page(src)
end)

guarded('seen', function(src, key, n)
    local s, cid = type(key) == 'string' and sites[key], core:GetCitizenId(src)
    local owner = s and not s.public and V.ownerOf(key)
    if not owner or not (owner == cid or s.access[cid]) then return fail('err_access') end
    local r = V.evidence({ key }, false, n)
    r.ok = true
    return r
end)

---------------------------------------------------------------- the item
local function setup()
    for _ = 1, 60 do
        if V.up('rsg-inventory') then
            local ok, items = pcall(function() return inv:Items() end)
            if ok and type(items) == 'table' and next(items) then
                if not items[Config.Item.name] then
                    local added, err = inv:AddItemDefinition(Config.Item.name, Config.Item.item)
                    if not added then print(('^1[rsg-cctv] item %s was not added: %s^0'):format(Config.Item.name, tostring(err))) end
                end
                inv:CreateUsableItem(Config.Item.name, function(src) use(src) end)
                return
            end
        end
        Wait(1000)
    end
end
AddEventHandler('onResourceStart', function(res)
    if res == GetCurrentResourceName() or res == 'rsg-inventory' then CreateThread(setup) end
end)

AddEventHandler('rsg-core:server:characterDeleted', function(cid)
    for _, s in pairs(sites) do s.access[cid] = nil end
    MySQL.update('DELETE FROM rsg_cctv_access WHERE citizenid = ?', { cid })
end)
