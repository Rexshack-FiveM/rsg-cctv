-- Looking through a camera. The picture and the sounds are those of the camera room in the game's own properties (am_mp_bunker.c).
local C = Config.Controls
local TABLET = { dict = 'amb@code_human_in_bus_passenger_idles@female@tablet@base', clip = 'base', model = 'prop_cs_tablet', bone = 60309,
    offset = vector3(0.03, 0.002, -0.02), rot = vector3(10.0, 160.0, 0.0) }
local SOUNDS = 'MP_CCTV_SOUNDSET'

local function clamp(v, a, b) return math.max(a, math.min(b, v)) end
local function silence(v, key)
    if v[key] then
        StopSound(v[key])
        ReleaseSoundId(v[key])
        v[key] = nil
    end
end

-- Undoes everything, however it ended.
function K.endView()
    local v = K.view
    if not v then return end
    K.view = nil
    if v.handle then
        RenderScriptCams(false, false, 0, true, true)
        DestroyCam(v.handle, false)
    end
    ClearFocus()
    ClearTimecycleModifier()
    silence(v, 'hum')
    silence(v, 'pan')
    if IsAudioSceneActive('MP_CCTV_SCENE') then StopAudioScene('MP_CCTV_SCENE') end
    for _, name in ipairs(v.ipls) do RemoveIpl(name) end
    if v.cam then K.hideProp(v.cam.id, false) end
    if v.tablet and DoesEntityExist(v.tablet) then DeleteEntity(v.tablet) end
    local ped = PlayerPedId()
    if v.vehicle and DoesEntityExist(v.vehicle) then FreezeEntityPosition(v.vehicle, false) end
    FreezeEntityPosition(ped, false)
    StopAnimTask(ped, TABLET.dict, TABLET.clip, 2.0)
    K.targeting(false)
    SendNUIMessage({ action = 'viewEnd' })
    local back = v.back
    if back and not IsEntityDead(ped) then CreateThread(function() Wait(150) back() end) end
end

local function holdTablet(v, ped)
    if v.vehicle then return end
    if K.load(RequestAnimDict, HasAnimDictLoaded, TABLET.dict) then
        if K.view ~= v then return end
        TaskPlayAnim(ped, TABLET.dict, TABLET.clip, 3.0, 3.0, -1, 49, 0.0, false, false, false)
        RemoveAnimDict(TABLET.dict)
    end
    local hash = joaat(TABLET.model)
    if K.view ~= v or not K.load(RequestModel, HasModelLoaded, hash) or K.view ~= v then return end
    local p, o, r = GetEntityCoords(ped), TABLET.offset, TABLET.rot
    v.tablet = CreateObject(hash, p.x, p.y, p.z, true, true, false)
    AttachEntityToEntity(v.tablet, ped, GetPedBoneIndex(ped, TABLET.bone), o.x, o.y, o.z, r.x, r.y, r.z, true, true, false, true, 1, true)
    SetModelAsNoLongerNeeded(hash)
end

-- Points the view at the camera the server answered with.
local function show(v, res)
    local c = res.cam
    if v.cam then K.hideProp(v.cam.id, false) end
    v.cam, v.list, v.till = c, res.list, res.seconds and GetGameTimer() + res.seconds * 1000 or nil
    v.index = 1
    for i, id in ipairs(v.list) do if id == c.id then v.index = i end end
    v.yaw, v.pitch, v.zoom, v.fov = 0.0, 0.0, 1, Config.Fov
    for _, name in ipairs(c.ipl or {}) do
        if not IsIplActive(name) then
            RequestIpl(name)
            v.ipls[#v.ipls + 1] = name
        end
    end
    local d = K.dir(c.pitch, c.yaw)
    v.at = vector3(c.x, c.y, c.z) + d * 0.3
    if not v.handle then
        v.handle = CreateCamWithParams('DEFAULT_SCRIPTED_CAMERA', v.at.x, v.at.y, v.at.z, c.pitch, 0.0, c.yaw, Config.Fov, true, 2)
        SetCamNearClip(v.handle, 0.05)
        RenderScriptCams(true, false, 0, true, true)
    end
    SetCamCoord(v.handle, v.at.x, v.at.y, v.at.z)
    SetFocusPosAndVel(v.at.x, v.at.y, v.at.z, 0.0, 0.0, 0.0)
    v.fuzz = GetGameTimer() + 500
    SetTimecycleModifier('CAMERA_secuirity_FUZZ') -- the game spells it like this
    PlaySoundFrontend(-1, 'Change_Cam', SOUNDS, true)
    SendNUIMessage({ action = 'view', labels = LocaleTable(), place = res.label, name = c.name, index = v.index, count = #v.list })
end

local function move(v)
    local slow = Config.Look / Config.Zoom[v.zoom]
    local dx, dy = GetDisabledControlNormal(0, 1) * slow, GetDisabledControlNormal(0, 2) * slow
    local yaw, pitch = clamp(v.yaw - dx, -Config.Pan.yaw, Config.Pan.yaw), clamp(v.pitch - dy, -Config.Pan.pitch, Config.Pan.pitch)
    local moving = math.abs(yaw - v.yaw) + math.abs(pitch - v.pitch) > 0.02
    v.yaw, v.pitch = yaw, pitch
    if moving then
        v.panAt = GetGameTimer()
        if not v.pan then
            v.pan = GetSoundId()
            PlaySoundFrontend(v.pan, 'Pan', SOUNDS, true)
        end
    elseif v.pan and GetGameTimer() - (v.panAt or 0) > 150 then
        silence(v, 'pan')
    end
    local zoom = clamp(v.zoom + (IsDisabledControlJustPressed(0, C.zoomIn) and 1 or 0) - (IsDisabledControlJustPressed(0, C.zoomOut) and 1 or 0), 1, #Config.Zoom)
    if zoom ~= v.zoom then
        v.zoom = zoom
        PlaySoundFrontend(-1, 'HUD_Zoom_Change', 'GTAO_Drone_Sounds', true)
    end
end

local function switch(v, step)
    if v.busy or #v.list < 2 then return end
    v.busy = true
    CreateThread(function()
        -- The next one that works; broken ones are skipped.
        local res
        for n = 1, #v.list - 1 do
            res = Callback.await('watch', v.list[(v.index - 1 + step * n) % #v.list + 1])
            if K.view ~= v or (res and (res.ok or res.err ~= 'err_offline')) then break end
            Wait(Config.ViewCooldown * 500 + 100)
        end
        if K.view == v then
            if res and res.ok then show(v, res) else K.notify(res and res.err or 'err_generic', 'warn') end
        end
        v.busy = nil
    end)
end

-- id: the camera to start with. back: called when the view ends.
function K.watch(id, back)
    if K.view or K.placing then return end
    local ped = PlayerPedId()
    if IsEntityDead(ped) or IsPedRagdoll(ped) or IsPedFalling(ped) or IsEntityInWater(ped) then K.notify('err_generic', 'warn') return end
    local v = { ipls = {}, back = back, started = GetGameTimer() }
    K.view = v
    local res = Callback.await('watch', id)
    if K.view ~= v then return end
    if not res or not res.ok then
        K.view = nil
        K.notify(res and res.err or 'err_generic', 'warn')
        if back then back() end
        return
    end
    local vehicle = GetVehiclePedIsIn(ped, false)
    if vehicle ~= 0 then
        v.vehicle = vehicle
        FreezeEntityPosition(vehicle, true)
    end
    FreezeEntityPosition(ped, true) -- the ground here can unload while the camera is far away
    K.targeting(true)
    v.health = GetEntityHealth(ped)
    StartAudioScene('MP_CCTV_SCENE')
    v.hum = GetSoundId()
    PlaySoundFrontend(v.hum, 'Background', SOUNDS, true)
    show(v, res)
    CreateThread(function() holdTablet(v, ped) end)

    local nextHud = 0
    while K.view == v do
        DisableAllControlActions(0)
        EnableControlAction(0, 249, true) -- push to talk
        EnableControlAction(0, 199, true) -- pause menu
        EnableControlAction(0, 200, true)
        HideHudAndRadarThisFrame()
        ped = PlayerPedId()
        local now = GetGameTimer()
        if v.fuzz and now > v.fuzz then
            v.fuzz = nil
            SetTimecycleModifier('CAMERA_secuirity')
        end
        if not IsNuiFocused() and not IsPauseMenuActive() then
            move(v)
            if IsDisabledControlJustPressed(0, C.exit) then K.leave() end
            if IsDisabledControlJustPressed(0, C.last) then switch(v, -1) elseif IsDisabledControlJustPressed(0, C.next) then switch(v, 1) end
        end
        v.fov = v.fov + (Config.Fov / Config.Zoom[v.zoom] - v.fov) * (1.0 - math.exp(-10.0 * math.min(GetFrameTime(), 0.1)))
        SetCamFov(v.handle, v.fov)
        SetCamRot(v.handle, clamp(v.cam.pitch + v.pitch, -89.0, 60.0), 0.0, v.cam.yaw + v.yaw, 2)
        -- Somebody attacks the body: look up from the screen.
        local health = GetEntityHealth(ped)
        if health < v.health or IsEntityDead(ped) then
            v.back = nil
            K.leave()
            K.notify('view_hurt', 'warn')
            break
        end
        v.health = health
        if now >= nextHud then
            nextHud = now + 250
            K.hideProp(v.cam.id, true)
            SendNUIMessage({ action = 'viewInfo', clock = ('%02d:%02d:%02d'):format(GetClockHours(), GetClockMinutes(), GetClockSeconds()), zoom = Config.Zoom[v.zoom],
                left = v.till and math.max(0, math.ceil((v.till - now) / 1000)) or nil })
        end
        Wait(0)
    end
end

function K.leave()
    if not K.view then return end
    K.endView()
    TriggerServerEvent('rsg-cctv:server:unwatch')
end

RegisterNetEvent('rsg-cctv:client:stop', function(why)
    if not K.view then return end
    K.endView()
    if why == 'lost' then K.notify('view_lost', 'warn') elseif why == 'time' then K.notify('view_time', 'info') end
end)

exports('IsWatching', function() return K.view ~= nil end)
