Config = {}
Config.AutoDatabase = true   -- create the tables on start (false: import sql/rsg-cctv.sql yourself)
Config.PoliceJob = 'police'  -- with rsg-police only officers on duty count, without it everybody working this job

-- The camera players buy. It is added to the items when it is missing, and sold by YouTool (rsg-inventory).
Config.Item = { name = 'security_camera', item = { label = 'Security camera', weight = 450, stack = 5, close = true,
    description = 'Use it at your home or business to put it on a wall. Watch it on your phone.' } }

-- Where it can be used. radius: metres from the door in which cameras can hang outside. max: cameras for one place, inside and outside together.
Config.Private = {
    home = { radius = 20.0, max = 4 },
    business = { radius = 45.0, max = 8 },
    club = { radius = 25.0, max = 8 },
    company = { radius = 45.0, max = 8 },
    plant = { radius = 45.0, max = 8 },
}
Config.MaxAccess = 6         -- people an owner can let watch
Config.PersonDistance = 5.0  -- metres to somebody you add, or compare with a picture
Config.RepairPrice = 150     -- a private camera that was shot (rsg-economy's service multiplier and tax are applied)
Config.PayFrom = 'bank'

-- Watching.
Config.Fov = 70.0
Config.Zoom = { 1, 2, 4 }
Config.Pan = { yaw = 50.0, pitch = 25.0 } -- degrees to each side
Config.Look = 5.0
Config.Inside = {            -- cameras in a room of its own world (homes, nightclubs, warehouse, plant): the watcher is moved to that world meanwhile,
    clear = 25.0,            -- and nobody else can see them. So only when nobody is within this many metres,
    seconds = 120,           -- and not longer than this
}
-- Controls: https://docs.fivem.net/docs/game-references/controls/ The names on the screen are the key_ texts in the locales.
Config.Controls = { exit = 194, last = 174, next = 175, zoomIn = 241, zoomOut = 242, confirm = 191, turnLeft = 174, turnRight = 175 }

-- What a camera sees. The server cannot see walls, so keep the ranges short.
Config.Sight = {
    range = 18.0,            -- metres, cameras inside
    outside = 35.0,          -- metres, cameras outside
    angle = 60.0,            -- degrees to each side of where it points
    room = 25.0,             -- a robbery at a place with cameras is seen by every working one this close, whatever way it points
}

-- Beating them.
Config.Shoot = true          -- a shot breaks a camera
Config.HitRadius = 0.6       -- metres from the camera
Config.HitDistance = 90.0    -- metres from the shooter
Config.RepairMinutes = 25    -- public cameras are repaired by themselves after this. Private ones wait for their owner
Config.Power = { seconds = 10, minutes = 25, distance = 2.0 } -- cutting the power of a place: time it takes, and how long every camera there is dark

-- Evidence.
Config.KeepDays = 7
Config.PageRows = 20
Config.MergeSeconds = 180    -- the same person at the same place within this time stays one entry
Config.CarMinutes = 10       -- after a crime, a camera outside that sees them in a car within this time adds the number plate
Config.Violence = true       -- hurting somebody with a weapon in front of a camera
-- Crimes that are paid on the spot, by their reason in the money ledger, and the kind they are saved as (text kind_<name>).
Config.Crimes = { ['crime:streetdealer'] = 'dealing', ['crime:weedshop'] = 'dealing', ['crime:chopshop'] = 'carcrime', ['crime:cartheft'] = 'carcrime', ['crime:stashhouse'] = 'theft', ['crime:securityvan'] = 'robbery', ['crime:atmrobbery'] = 'robbery', ['crime:smuggling'] = 'arms' }
-- Masks (component 1) that do not hide the face, and hats (prop 0) that do, by drawable number. 0 male, 1 female.
Config.OpenMasks = { [0] = {}, [1] = {} }
Config.FaceHats = { [0] = {}, [1] = {} }

-- Police.
Config.Warrant = { grade = 1, minutes = 60, distance = 150.0, reason = 5 } -- lowest rank, how long it lasts, how close the officer must be, letters the reason needs
Config.ViewCooldown = 1      -- seconds between two cameras

-- Props. The game's own camera is used where the map has one. turn: degrees between the way the model points and the way it looks.
Config.Model = { name = 'prop_cctv_cam_01a', turn = 0.0 }
Config.Pole = { name = 'prop_cctv_pole_01a', turn = 0.0, height = 5.5 }
Config.MapModels = { 'prop_cctv_cam_01a', 'prop_cctv_cam_01b', 'prop_cctv_cam_02a', 'prop_cctv_cam_03a', 'prop_cctv_cam_04a', 'prop_cctv_cam_04b', 'prop_cctv_cam_04c', 'prop_cctv_cam_05a', 'prop_cctv_cam_06a', 'prop_cctv_cam_07a',
    'hei_prop_bank_cctv_01', 'hei_prop_bank_cctv_02' }
Config.PropDistance = 80.0

Config.Ace = 'rsg.admin'
Config.StaffCommand = 'cctvadmin' -- false for none

-- Discord log (rsg-core webhook channel "cctv").
Config.LogPrivate = true     -- private cameras put up, taken down and repaired, and who may watch
Config.LogWarrants = true
Config.LogSabotage = true    -- cameras shot and power cut
Config.LogEvidence = false   -- every entry
Config.LogAdmin = true
