-- The cameras in the world: the props, shots at them and the power boxes. Shared by the other client files as K.
K = { cams = {}, boxes = {}, view = nil, placing = false }

function K.notify(key, kind, ...) exports['rsg-core']:Notify({ description = L(key, ...), type = kind or 'info', icon = 'shield' }) end
function K.request(name, ...)
    local res = Callback.await(name, ...) or { ok = false, err = 'err_generic' }
    if res.ok then return res end
    K.notify(res.err or 'err_generic', 'warn', res.arg)
end
function K.load(request, loaded, name, ms)
    request(name)
    local limit = GetGameTimer() + (ms or 5000)
    while not loaded(name) and GetGameTimer() < limit do Wait(0) end
    return loaded(name)
end
function K.targeting(off)
    if GetResourceState('rsg-target') == 'started' then exports['rsg-target']:disableTargeting(off) end
end
-- The direction of a camera.
function K.dir(pitch, yaw)
    local p, y = math.rad(pitch), math.rad(yaw)
    return vector3(-math.sin(y) * math.cos(p), math.cos(y) * math.cos(p), math.sin(p))
end

---------------------------------------------------------------- props
local props = {} -- [id] = entity, or false when the map has a camera there

local function removeProp(id)
    if props[id] and DoesEntityExist(props[id]) then DeleteEntity(props[id]) end
    props[id] = nil
end

local function mapCamera(at)
    for _, name in ipairs(Config.MapModels) do
        if GetClosestObjectOfType(at.x, at.y, at.z, 1.0, joaat(name), false, false, false) ~= 0 then return true end
    end
    return false
end

local function makeProp(c)
    if c.static and not c.pole and mapCamera(c.pos) then props[c.id] = false return end
    local m = c.pole and Config.Pole or Config.Model
    local hash = joaat(m.name)
    if not IsModelInCdimage(hash) or not K.load(RequestModel, HasModelLoaded, hash) then props[c.id] = false return end
    if not K.cams[c.id] or props[c.id] ~= nil then return SetModelAsNoLongerNeeded(hash) end
    local z = c.pos.z
    if c.pole then
        local found, ground = GetGroundZFor_3dCoord(c.pos.x, c.pos.y, c.pos.z - Config.Pole.height + 1.5, false)
        z = found and ground or c.pos.z - Config.Pole.height
    end
    local e = CreateObjectNoOffset(hash, c.pos.x, c.pos.y, z, false, false, false)
    SetModelAsNoLongerNeeded(hash)
    SetEntityHeading(e, (c.turn + m.turn) % 360.0)
    FreezeEntityPosition(e, true)
    SetEntityInvincible(e, true)
    props[c.id] = e
end

-- The own camera would be in its own picture.
function K.hideProp(id, on)
    if props[id] and DoesEntityExist(props[id]) then SetEntityVisible(props[id], not on, false) end
end

local function sparks(c)
    if K.load(RequestNamedPtfxAsset, HasNamedPtfxAssetLoaded, 'core', 2000) then
        UseParticleFxAsset('core')
        StartParticleFxNonLoopedAtCoord('ent_dst_elec_fire_sp', c.pos.x, c.pos.y, c.pos.z, 0.0, 0.0, 0.0, 1.0, false, false, false)
    end
    PlaySoundFromCoord(-1, 'Camera_Destroy', c.pos.x, c.pos.y, c.pos.z, 'DLC_HEIST_FLEECA_SOUNDSET', false, 0, false)
end

---------------------------------------------------------------- power boxes
local zones = {} -- [site] = target zone id
local useTarget = GetResourceState('rsg-target') == 'started'
local working = false

local function cut(site)
    if working or K.view or K.placing then return end
    working = true
    local start = K.request('cut', site)
    if start then
        local ped, done = PlayerPedId(), GetGameTimer() + start.seconds * 1000
        local box = K.boxes[site]
        if box then TaskTurnPedToFaceCoord(ped, box.pos.x, box.pos.y, box.pos.z, 800) end
        local dict, clip = 'mini@repair', 'fixing_a_ped'
        if K.load(RequestAnimDict, HasAnimDictLoaded, dict, 3000) then
            TaskPlayAnim(ped, dict, clip, 4.0, 4.0, -1, 49, 0.0, false, false, false)
            RemoveAnimDict(dict)
        end
        local from, ok = GetEntityCoords(ped), true
        while GetGameTimer() < done do
            Wait(0)
            local left = math.ceil((done - GetGameTimer()) / 1000)
            BeginTextCommandDisplayHelp('STRING')
            AddTextComponentSubstringPlayerName(L('cutting', left))
            EndTextCommandDisplayHelp(0, false, false, -1)
            if IsEntityDead(ped) or IsPedRagdoll(ped) or #(GetEntityCoords(ped) - from) > 1.2 or IsControlJustPressed(0, Config.Controls.exit) then ok = false break end
        end
        StopAnimTask(ped, dict, clip, 2.0)
        if ok then K.request('cutDone', site) else K.notify('cut_stopped', 'warn') end
    end
    working = false
end

local function clearZones()
    if GetResourceState('rsg-target') == 'started' then for _, id in pairs(zones) do pcall(function() exports['rsg-target']:removeZone(id) end) end end
    zones = {}
end
local function makeZones()
    clearZones()
    if not useTarget then return end
    for site, b in pairs(K.boxes) do
        zones[site] = exports['rsg-target']:addSphereZone({ coords = b.pos, radius = 0.9, options = { {
            name = 'rsg-cctv:box', label = L('cut_power'), icon = 'wrench', distance = Config.Power.distance, indicator = false,
            canInteract = function() return K.boxes[site] ~= nil and not K.boxes[site].dark and not working end,
            onSelect = function() CreateThread(function() cut(site) end) end,
        } } })
    end
end
AddEventHandler('onClientResourceStart', function(res)
    if res == 'rsg-target' then useTarget = true makeZones() end
end)
AddEventHandler('onClientResourceStop', function(res)
    if res == 'rsg-target' then useTarget, zones = false, {} end
end)

---------------------------------------------------------------- the list of the server
RegisterNetEvent('rsg-cctv:client:cams', function(d)
    local before, sig = K.cams, {}
    K.cams = {}
    for _, c in ipairs(d.cams or {}) do
        c.pos = vector3(c.x + 0.0, c.y + 0.0, c.z + 0.0)
        c.turn = (c.turn or 0) + 0.0
        K.cams[c.id] = c
        local old = before[c.id]
        if old and c.broken and not old.broken and #(GetEntityCoords(PlayerPedId()) - c.pos) < 60.0 then CreateThread(function() sparks(c) end) end
    end
    for id in pairs(props) do if not K.cams[id] then removeProp(id) end end
    local old = K.boxes
    K.boxes = {}
    local same = true
    for _, b in ipairs(d.boxes or {}) do
        K.boxes[b.site] = { pos = vector3(b.x + 0.0, b.y + 0.0, b.z + 0.0), dark = b.dark == true }
        sig[b.site] = true
        if not old[b.site] or #(old[b.site].pos - K.boxes[b.site].pos) > 0.01 then same = false end
    end
    for site in pairs(old) do if not sig[site] then same = false end end
    if not same or not next(zones) then makeZones() end
end)
CreateThread(function()
    Wait(1500)
    TriggerServerEvent('rsg-cctv:server:hello')
end)

-- Props come and go with the distance. The eye, not the body: a camera can look at another one.
CreateThread(function()
    while true do
        Wait(1000)
        local eye = GetFinalRenderedCamCoord()
        for id, c in pairs(K.cams) do
            local d = #(eye - c.pos)
            if d < Config.PropDistance and props[id] == nil then makeProp(c)
            elseif d > Config.PropDistance + 20.0 and props[id] ~= nil then removeProp(id) end
        end
    end
end)

---------------------------------------------------------------- shots
CreateThread(function()
    while true do
        local wait = 500
        local ped = PlayerPedId()
        if Config.Shoot and not K.view and IsPedArmed(ped, 4) then
            local pos, close = GetEntityCoords(ped), {}
            for id, c in pairs(K.cams) do if not c.broken and #(pos - c.pos) < Config.HitDistance then close[#close + 1] = c end end
            if #close > 0 then
                wait = 0
                local untilTime = GetGameTimer() + 1000
                while GetGameTimer() < untilTime do
                    if IsPedShooting(ped) then
                        Wait(0)
                        local hit, at = GetPedLastWeaponImpactCoord(ped)
                        if hit and hit ~= 0 then
                            for _, c in ipairs(close) do
                                if #(at - c.pos) <= Config.HitRadius then TriggerServerEvent('rsg-cctv:server:hit', c.id) break end
                            end
                        end
                    end
                    Wait(0)
                end
            end
        end
        Wait(wait)
    end
end)

-- Without rsg-target: the E key at a power box.
CreateThread(function()
    while true do
        local wait = 1000
        if not useTarget and not working and not K.view then
            local pos = GetEntityCoords(PlayerPedId())
            for site, b in pairs(K.boxes) do
                if not b.dark and #(pos - b.pos) < Config.Power.distance then
                    wait = 0
                    BeginTextCommandDisplayHelp('STRING')
                    AddTextComponentSubstringPlayerName('~INPUT_CONTEXT~ ' .. L('cut_power'))
                    EndTextCommandDisplayHelp(0, false, false, -1)
                    if IsControlJustPressed(0, 38) then cut(site) end
                    break
                end
            end
        end
        Wait(wait)
    end
end)

RegisterNetEvent('rsg-cctv:client:places', function(list) print(table.concat(list, '\n')) end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for id in pairs(props) do removeProp(id) end
    clearZones()
    if K.endView then K.endView() end
    if K.endPlace then K.endPlace() end
    if K.closePage then K.closePage() end
end)
