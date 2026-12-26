-- The police page: public cameras, evidence, and private cameras with permission or a warrant.
local core, sites, cams, guarded, fail = V.core, V.sites, V.cams, V.guarded, V.fail
local W = Config.Warrant

local function status(s)
    local list = {}
    for _, id in ipairs(s.cams) do list[#list + 1] = V.camView(cams[id]) end
    return { key = s.key, label = s.label, cams = list }
end

-- Where a private place is, for the officer in front of it: the closest camera outside, or the business itself.
local function near(src, s)
    if GetPlayerRoutingBucket(src) ~= 0 then return false end
    local pos = V.pos(src)
    if not pos then return false end
    local p = PrivatePlaces[s.key]
    if p and #(pos - p.at) <= W.distance then return true end
    for _, id in ipairs(s.cams) do if cams[id].world == 0 and #(pos - cams[id].pos) <= W.distance then return true end end
    local home = tonumber(s.key:match('^home:(%d+)$'))
    local h = home and V.ask('rsg-housing', 'GetHome', home)
    return h ~= nil and h.door ~= nil and #(pos - vector3(h.door.x, h.door.y, h.door.z)) <= W.distance
end

local function allowed(s) return s.share or s.warrant > os.time() end

local function page(src)
    local on, grade = V.officer(src)
    if not on then return fail('err_police_only') end
    local public, private = {}, {}
    for key, s in pairs(sites) do
        if s.public then
            public[#public + 1] = status(s)
        elseif #s.cams > 0 and V.ownerOf(key) then
            if allowed(s) then
                local v = status(s)
                v.open, v.share, v.till, v.why = true, s.share, not s.share and s.warrant or nil, not s.share and s.warrantWhy or nil
                private[#private + 1] = v
            elseif near(src, s) then
                private[#private + 1] = { key = key, label = s.label, cams = {}, count = #s.cams }
            end
        end
    end
    local function byLabel(a, b) return a.label < b.label end
    table.sort(public, byLabel)
    table.sort(private, byLabel)
    return { ok = true, public = public, private = private, warrants = grade >= W.grade, minutes = W.minutes, days = Config.KeepDays, metres = math.floor(W.distance) }
end
guarded('police', page)

guarded('warrant', function(src, key, why)
    local on, grade = V.officer(src)
    if not on or not V.able(src) then return fail('err_police_only') end
    if grade < W.grade then return fail('err_rank') end
    local s = type(key) == 'string' and sites[key]
    why = V.text(why, W.reason, 120)
    if not s or s.public or #s.cams == 0 or not V.ownerOf(key) or not near(src, s) then return fail('err_generic') end
    if not why then return fail('err_reason', W.reason) end
    s.warrant, s.warrantBy, s.warrantWhy = os.time() + W.minutes * 60, V.nameOf(src), why
    V.saveSite(s)
    V.log(Config.LogWarrants, 'warrant', { src = src, title = 'Warrant for private security cameras', level = 'warn', fields = { { name = 'Place', value = s.label }, { name = 'Reason', value = why } } })
    for _, id in ipairs(GetPlayers()) do -- the owner hears about it, now or on their page
        if core:GetCitizenId(tonumber(id)) == s.owner then V.notify(tonumber(id), 'warrant_told', 'warn', s.label) end
    end
    return page(src)
end)

guarded('evidence', function(src, n, text)
    if not V.officer(src) then return fail('err_police_only') end
    local keys = {}
    for key, s in pairs(sites) do if not s.public and #s.cams > 0 and allowed(s) and V.ownerOf(key) then keys[#keys + 1] = key end end
    local r = V.evidence(keys, true, n, V.text(text, 1, 40))
    r.ok = true
    return r
end)

-- Is this the person in the picture? Tells how many pieces of clothing are the same.
guarded('compare', function(src, id, target)
    if not V.officer(src) then return fail('err_police_only') end
    id, target = math.tointeger(id), math.tointeger(target)
    if not id or not target or target <= 0 or target == src or not core:GetCitizenId(target) or V.gap(src, target) > Config.PersonDistance + 2.0 then return fail('err_person') end
    local r = MySQL.single.await('SELECT site, data FROM rsg_cctv_evidence WHERE id = ?', { id })
    local s = r and sites[r.site]
    if not s or not (s.public or (allowed(s) and V.ownerOf(r.site))) then return fail('err_generic') end
    local ok, d = pcall(json.decode, r.data)
    if not ok or type(d) ~= 'table' or type(d.clothes) ~= 'table' then return fail('err_generic') end
    local now, same, total = V.look(target), 0, 0
    for part, c in pairs(d.clothes) do
        local x = now.clothes[part]
        total = total + 1
        if x and x[1] == c[1] and x[2] == c[2] then same = same + 1 end
    end
    if total == 0 then return fail('err_generic') end
    return { ok = true, same = same, total = total, sex = d.sex == now.sex, name = V.nameOf(target) }
end)
