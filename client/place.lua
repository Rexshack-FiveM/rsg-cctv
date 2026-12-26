-- Putting up a camera: first a place on a wall, then a look through it to point it.
local C = Config.Controls
local P

function K.endPlace()
    local p = P
    if not p then return end
    P, K.placing = nil, false
    if p.ghost and DoesEntityExist(p.ghost) then DeleteEntity(p.ghost) end
    if p.handle then
        RenderScriptCams(false, false, 0, true, true)
        DestroyCam(p.handle, false)
        ClearTimecycleModifier()
        FreezeEntityPosition(PlayerPedId(), false)
    end
    K.targeting(false)
    SendNUIMessage({ action = 'placeEnd' })
end

-- What the player looks at: position and the way the wall faces.
local function wall(ped)
    local from, r = GetGameplayCamCoord(), GetGameplayCamRot(2)
    local to = from + K.dir(r.x, r.z) * 10.0
    local ray = StartExpensiveSynchronousShapeTestLosProbe(from.x, from.y, from.z, to.x, to.y, to.z, 1 | 16, ped, 4)
    local _, hit, at, normal = GetShapeTestResult(ray)
    if (hit == 1 or hit == true) and #(at - GetEntityCoords(ped)) < 6.0 then return at, normal end
end

RegisterNetEvent('rsg-cctv:client:place', function(label, public)
    if P or K.view or K.placing or IsEntityDead(PlayerPedId()) then return end
    local p = { step = 1, turn = 0.0 }
    P, K.placing = p, true
    local hash = joaat(Config.Model.name)
    if not IsModelInCdimage(hash) or not K.load(RequestModel, HasModelLoaded, hash) or P ~= p then
        if P == p then K.endPlace() end
        return K.notify('err_generic', 'warn')
    end
    local ped = PlayerPedId()
    local at = GetEntityCoords(ped)
    p.ghost = CreateObjectNoOffset(hash, at.x, at.y, at.z - 5.0, false, false, false)
    SetModelAsNoLongerNeeded(hash)
    SetEntityCollision(p.ghost, false, false)
    SetEntityAlpha(p.ghost, 180, false)
    FreezeEntityPosition(p.ghost, true)
    K.targeting(true)
    SendNUIMessage({ action = 'place', labels = LocaleTable(), place = label, step = 1 })

    while P == p do
        ped = PlayerPedId()
        if IsEntityDead(ped) or IsPedInAnyVehicle(ped, false) or IsPedRagdoll(ped) then K.endPlace() break end
        local typing = IsNuiFocused() or IsPauseMenuActive()
        if p.step == 1 then
            for _, control in ipairs({ 24, 25, 140, 141, 142, 257, C.confirm, C.turnLeft, C.turnRight, C.exit }) do DisableControlAction(0, control, true) end
            local spot, normal = wall(ped)
            local fits = spot ~= nil and normal.z > -0.95 and normal.z < 0.7 -- walls and slopes, not floors
            if fits then
                if IsDisabledControlPressed(0, C.turnLeft) then p.turn = p.turn + 1.5 elseif IsDisabledControlPressed(0, C.turnRight) then p.turn = p.turn - 1.5 end
                p.out = math.deg(math.atan(-normal.x, normal.y))
                p.pos = spot + normal * 0.12
                SetEntityCoordsNoOffset(p.ghost, p.pos.x, p.pos.y, p.pos.z, false, false, false)
                SetEntityHeading(p.ghost, (p.out + p.turn + Config.Model.turn) % 360.0)
            end
            SetEntityVisible(p.ghost, fits, false)
            if p.fits ~= fits then
                p.fits = fits
                SendNUIMessage({ action = 'placeFits', ok = fits })
            end
            if not typing and IsDisabledControlJustPressed(0, C.exit) then K.endPlace() break end
            if not typing and fits and IsDisabledControlJustPressed(0, C.confirm) then
                p.step, p.yaw, p.pitch = 2, (p.out + p.turn) % 360.0, -20.0
                p.heading = p.yaw
                local eye = p.pos + K.dir(p.pitch, p.yaw) * 0.3
                p.handle = CreateCamWithParams('DEFAULT_SCRIPTED_CAMERA', eye.x, eye.y, eye.z, p.pitch, 0.0, p.yaw, Config.Fov, true, 2)
                SetCamNearClip(p.handle, 0.05)
                RenderScriptCams(true, false, 0, true, true)
                SetTimecycleModifier('CAMERA_secuirity')
                FreezeEntityPosition(ped, true)
                SetEntityVisible(p.ghost, false, false)
                SendNUIMessage({ action = 'place', labels = LocaleTable(), place = label, step = 2 })
            end
        else
            DisableAllControlActions(0)
            EnableControlAction(0, 249, true)
            HideHudAndRadarThisFrame()
            if not typing then
                p.yaw = (p.yaw - GetDisabledControlNormal(0, 1) * Config.Look) % 360.0
                p.pitch = math.max(-80.0, math.min(20.0, p.pitch - GetDisabledControlNormal(0, 2) * Config.Look))
                -- Not into the wall behind it.
                local off = (p.yaw - p.out + 180.0) % 360.0 - 180.0
                p.yaw = (p.out + math.max(-85.0, math.min(85.0, off))) % 360.0
                SetCamRot(p.handle, p.pitch, 0.0, p.yaw, 2)
                if IsDisabledControlJustPressed(0, C.exit) then K.endPlace() break end
                if IsDisabledControlJustPressed(0, C.confirm) then
                    local d = { x = p.pos.x, y = p.pos.y, z = p.pos.z, pitch = p.pitch, yaw = p.yaw, turn = p.yaw }
                    K.endPlace()
                    if K.request(public and 'placePublic' or 'place', d) then
                        PlaySoundFrontend(-1, 'Change_Cam', 'MP_CCTV_SOUNDSET', true)
                        K.notify(public and 'done' or 'placed', 'success')
                    end
                    break
                end
            end
        end
        Wait(0)
    end
end)
