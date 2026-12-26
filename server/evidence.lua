-- Evidence: what the cameras saw of a crime. A name is only kept when the face was not covered.
local core, sites, cams, fail = V.core, V.sites, V.cams, V.fail
local open = {}   -- [src] = { [site] = entry }: entries that can still get more
local follow = {} -- [src] = { entry, till }: no number plate yet

local PARTS = { 'torso', 'legs', 'shoes', 'bag', 'mask' }
local PROPS = { 'hat', 'glasses' }

-- What somebody looks like now.
local function look(src)
    local a = V.ask('rsg-character', 'GetAppearance', src)
    if type(a) ~= 'table' then return { clothes = {} }, false end
    local sex, clothes = tonumber(a.sex) or 0, {}
    for _, p in ipairs(PARTS) do
        local c = type(a.components) == 'table' and a.components[p]
        if type(c) == 'table' then clothes[p] = { tonumber(c[1]) or 0, tonumber(c[2]) or 0 } end
    end
    for _, p in ipairs(PROPS) do
        local c = type(a.props) == 'table' and a.props[p]
        if type(c) == 'table' then clothes[p] = { tonumber(c[1]) or -1, tonumber(c[2]) or 0 } end
    end
    local mask, hat = clothes.mask and clothes.mask[1] or 0, clothes.hat and clothes.hat[1] or -1
    local covered = (mask ~= 0 and not (Config.OpenMasks[sex] or {})[mask]) or (Config.FaceHats[sex] or {})[hat] == true
    return { sex = sex, clothes = clothes }, covered
end
V.look = look

local function plateOf(veh)
    local text = (GetVehicleNumberPlateText(veh) or ''):gsub('^%s+', ''):gsub('%s+$', '')
    return text ~= '' and text:sub(1, 12) or nil
end

local function save(e)
    local data = json.encode({ kinds = e.kinds, cams = e.cams, sex = e.sex, covered = e.covered, clothes = e.clothes, weapon = e.weapon, model = e.model, carAt = e.carAt })
    if e.id then
        MySQL.update('UPDATE rsg_cctv_evidence SET name = ?, plate = ?, data = ? WHERE id = ?', { e.name or '', e.plate or '', data, e.id })
    elseif not e.saving then
        e.saving = true
        MySQL.insert('INSERT INTO rsg_cctv_evidence (site, label, created, name, plate, data) VALUES (?, ?, ?, ?, ?, ?)', { e.site, e.label, e.at, e.name or '', e.plate or '', data }, function(id)
            e.id, e.saving = id, nil
            if e.again then
                e.again = nil
                save(e)
            end
        end)
    else
        e.again = true
    end
end

local function car(e, src, where)
    local pos, ped = V.pos(src)
    local veh = ped and GetVehiclePedIsIn(ped, false) or 0
    if veh == 0 or not pos then return false end
    local seen = where and V.watching(GetEntityCoords(veh), GetPlayerRoutingBucket(src)) or nil
    local by
    for _, c in ipairs(seen or {}) do if c.outside then by = c break end end
    if where and not by then return false end
    e.plate, e.model = plateOf(veh), GetEntityModel(veh)
    if where then e.carAt = sites[by.site].label end
    return e.plate ~= nil
end

local function has(list, x)
    for _, v in ipairs(list) do if v == x then return true end end
end

-- Saves what the cameras see of this player now. opts.site: a place whose cameras see the whole room. opts.cams: exactly these.
-- Returns the entry, or nil when no working camera saw anything.
function V.crime(src, kind, opts)
    opts = opts or {}
    local cid, pos = core:GetCitizenId(src), V.pos(src)
    if not V.ready or not cid or not pos then return nil end
    if (V.officer(src)) then return nil end
    local seen = opts.cams or V.watching(pos, GetPlayerRoutingBucket(src), opts.site)
    if #seen == 0 then return nil end
    local key, now = opts.site or seen[1].site, os.time()
    local names = {}
    for _, c in ipairs(seen) do if c.site == key and #names < 4 then names[#names + 1] = c.name end end
    open[src] = open[src] or {}
    local e = open[src][key]
    if e and (e.cid ~= cid or now - e.last > Config.MergeSeconds) then e = nil end
    if not e then
        e = { site = key, label = sites[key].label, at = now, kinds = {}, cams = {}, cid = cid }
        open[src][key] = e
    end
    e.last = now
    if not has(e.kinds, kind) then e.kinds[#e.kinds + 1] = kind end
    for _, n in ipairs(names) do if not has(e.cams, n) and #e.cams < 6 then e.cams[#e.cams + 1] = n end end
    local now_, covered = look(src)
    -- A face that was seen once stays seen.
    if not e.name then
        e.sex, e.clothes, e.covered = now_.sex, now_.clothes, covered
        if not covered then e.name = V.nameOf(src) end
    end
    local w = V.ask('rsg-inventory', 'GetCurrentWeapon', src)
    if w then e.weapon = w.name end
    if not e.plate and not car(e, src) then follow[src] = { entry = e, till = now + Config.CarMinutes * 60 } end
    save(e)
    V.log(Config.LogEvidence, 'evidence', { src = src, title = 'Seen by a security camera', level = 'info', fields = { { name = 'Place', value = e.label }, { name = 'Kind', value = kind } } })
    return e
end

function V.forget(src) open[src], follow[src] = nil, nil end

-- After a crime: is that them, in a car in front of a camera?
CreateThread(function()
    while true do
        Wait(3000)
        local now = os.time()
        for src, f in pairs(follow) do
            local ok, done = pcall(function()
                if now > f.till or f.entry.plate then return true end
                if not car(f.entry, src, true) then return false end
                save(f.entry)
                return true
            end)
            if not ok or done then follow[src] = nil end
        end
        for src, list in pairs(open) do
            for key, e in pairs(list) do if now - e.last > Config.MergeSeconds then list[key] = nil end end
            if not next(list) then open[src] = nil end
        end
    end
end)

---------------------------------------------------------------- crimes nobody has to report
AddEventHandler('rsg-core:server:moneyChanged', function(src, _, _, amount, reason)
    local kind = reason and Config.Crimes[reason]
    if kind and (tonumber(amount) or 0) > 0 then V.crime(src, kind) end
end)

local UNARMED = joaat('WEAPON_UNARMED') & 0xFFFFFFFF
AddEventHandler('weaponDamageEvent', function(sender, data)
    local src = tonumber(sender)
    if not Config.Violence or not src or type(data) ~= 'table' or (math.tointeger(tonumber(data.weaponType) or 0) or 0) & 0xFFFFFFFF == UNARMED then return end
    if not V.slow(src, 'violence', 3000) then return end
    local person = false
    local hit = type(data.hitGlobalIds) == 'table' and data.hitGlobalIds or {}
    for _, net in ipairs(#hit > 0 and hit or { data.hitGlobalId }) do
        local ent = tonumber(net) and net ~= 0 and NetworkGetEntityFromNetworkId(net) or 0
        if ent and ent ~= 0 and DoesEntityExist(ent) and GetEntityType(ent) == 1 then person = true end
    end
    if person then V.crime(src, 'violence') end
end)

---------------------------------------------------------------- alarms
local function police(key, kind, ...)
    core:NotifyJob(Config.PoliceJob, { description = L(key, ...), type = kind, icon = 'shield' })
end

-- A robbery set off its alarm. people: server ids of the robbers. Returns
--   nil    there are no cameras at this place (or this resource is still starting): the caller warns the police as always
--   true   the cameras work: they saved who they saw, and the police get a description on top of the caller's own warning
--   false  the cameras are dark: the police only hear which part of the map it is, and the caller does not send its own warning
exports('Alarm', function(site, people, kind)
    local s = V.ready and type(site) == 'string' and sites[site]
    if not s or #s.cams == 0 then return nil end
    local works = false
    for _, id in ipairs(s.cams) do if V.works(cams[id]) then works = true end end
    if not works then
        police('alarm_dark', 'warn', s.label:match('^([^,]+),') or s.label)
        return false
    end
    local n, covered = 0, 0
    for _, src in ipairs(type(people) == 'table' and people or {}) do
        local ok, e = pcall(V.crime, tonumber(src), type(kind) == 'string' and kind or 'robbery', { site = site })
        -- Seen here a moment ago and out of sight since (the casino crew goes on in rooms without cameras).
        if ok and not e and open[tonumber(src)] then e = open[tonumber(src)][site] end
        if ok and e then
            n = n + 1
            if not e.name then covered = covered + 1 end
        end
    end
    if n > 0 then police('alarm_seen', 'warn', s.label, n, covered) else police('alarm_live', 'warn', s.label) end
    return true
end)
-- Any other crime at the place where the player is now. kind: a text kind_<name>. site is optional. true when a camera saw it.
exports('Crime', function(src, kind, site)
    return V.crime(tonumber(src), kind, { site = type(site) == 'string' and sites[site] and site or nil }) ~= nil
end)
-- Whether a place has a working camera; nil when it has none at all.
exports('IsWatched', function(site)
    local s = sites[site]
    if not s or #s.cams == 0 then return nil end
    for _, id in ipairs(s.cams) do if V.works(cams[id]) then return true end end
    return false
end)

---------------------------------------------------------------- reading it
-- keys: only these sites, or nil for all public ones and these.
function V.evidence(keys, public, page, text)
    local where, args, rows = {}, {}, Config.PageRows
    page = math.max(1, math.min(500, math.tointeger(tonumber(page) or 1) or 1))
    if Config.KeepDays > 0 then
        where[1] = 'created >= ?'
        args[1] = os.time() - Config.KeepDays * 86400
    end
    local names = {}
    for _, k in ipairs(keys) do names[#names + 1] = k end
    if public then for k, s in pairs(sites) do if s.public then names[#names + 1] = k end end end
    if #names == 0 then return { rows = {}, page = 1, more = false } end
    where[#where + 1] = ('site IN (%s)'):format(('?,'):rep(#names):sub(1, -2))
    for _, k in ipairs(names) do args[#args + 1] = k end
    if text then
        local like = '%' .. text:gsub('[%%_\\]', '\\%0') .. '%'
        where[#where + 1] = '(label LIKE ? OR name LIKE ? OR plate LIKE ?)'
        for _ = 1, 3 do args[#args + 1] = like end
    end
    local found = MySQL.query.await(('SELECT id, site, label, created, name, plate, data FROM rsg_cctv_evidence WHERE %s ORDER BY id DESC LIMIT %d OFFSET %d')
        :format(table.concat(where, ' AND '), rows + 1, (page - 1) * rows), args) or {}
    local out = {}
    for i = 1, math.min(#found, rows) do
        local r = found[i]
        local ok, d = pcall(json.decode, r.data)
        d = ok and type(d) == 'table' and d or {}
        out[i] = { id = r.id, site = r.site, label = r.label, at = r.created, name = r.name ~= '' and r.name or nil, plate = r.plate ~= '' and r.plate or nil, kinds = d.kinds, cams = d.cams, sex = d.sex,
            covered = d.covered, clothes = d.clothes, weapon = d.weapon, model = d.model, carAt = d.carAt }
    end
    return { rows = out, page = page, more = #found > rows }
end
