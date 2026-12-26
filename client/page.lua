-- The page: the owner's cameras (from the phone) and the police page (from the tablet). The server decides everything; the page only asks.
local isOpen, opening, mode = false, false, nil
local GENERIC = { ok = false, err = 'err_generic' }

function K.closePage()
    if not isOpen then return end
    isOpen = false
    SetNuiFocusKeepInput(false)
    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'close' })
end

-- which: 'mine' or 'police'. again: the page as it was, after watching a camera.
function K.openPage(which, again)
    if isOpen or opening or K.view or K.placing or IsPauseMenuActive() or IsNuiFocused() or IsEntityDead(PlayerPedId()) then return end
    opening = true
    local data = K.request(which)
    opening = false
    if not data or isOpen or IsNuiFocused() then return end
    isOpen, mode = true, which
    SetNuiFocus(true, true)
    SetNuiFocusKeepInput(true)
    SendNUIMessage({ action = 'open', mode = which, data = data, labels = LocaleTable(), again = again == true, lang = GetConvar('rsg_locale', 'en') })
    CreateThread(function()
        while isOpen do
            DisableAllControlActions(0)
            EnableControlAction(0, 249, true) -- push to talk
            if IsEntityDead(PlayerPedId()) then K.closePage() end
            Wait(0)
        end
    end)
end

RegisterNUICallback('close', function(_, cb) K.closePage() cb({ ok = true }) end)
-- While a text box has the cursor the game gets no keys.
RegisterNUICallback('typing', function(data, cb)
    cb({})
    if isOpen then SetNuiFocusKeepInput(not (type(data) == 'table' and data.on == true)) end
end)

RegisterNUICallback('watch', function(data, cb)
    cb({ ok = true })
    if not isOpen or type(data) ~= 'table' or type(data.id) ~= 'string' then return end
    local which = mode
    K.closePage()
    CreateThread(function() K.watch(data.id, function() K.openPage(which, true) end) end)
end)

-- Models of cars as the game calls them.
local function cars(res)
    for _, r in ipairs(res.rows or {}) do
        if r.model then
            local label = GetLabelText(GetDisplayNameFromVehicleModel(r.model))
            r.car = label ~= 'NULL' and label or nil
        end
    end
    return res
end

local ASKS = { mine = {}, police = {}, rename = { 'id', 'name' }, remove = { 'id' }, repair = { 'id' }, share = { 'key', 'on' }, people = {}, invite = { 'key', 'target' }, revoke = { 'key', 'cid' },
    seen = { 'key', 'page' }, evidence = { 'page', 'text' }, warrant = { 'key', 'why' }, compare = { 'id', 'target' } }
for name, fields in pairs(ASKS) do
    RegisterNUICallback(name, function(data, cb)
        if not isOpen or type(data) ~= 'table' then return cb(GENERIC) end
        cb(cars(Callback.await(name, data[fields[1]], data[fields[2]]) or GENERIC))
    end)
end

exports('Open', function(which) CreateThread(function() K.openPage(which == 'police' and 'police' or 'mine') end) end)
