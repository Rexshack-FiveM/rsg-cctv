# rsg-cctv - docs

## Requirements
oxmysql, rsg-core 2.19.6 and rsg-inventory. Optional: rsg-police 1.4.0 (duty and the tablet), rsg-phone 1.15.0 (the Cameras app), rsg-character (clothing and masks), rsg-target (the power boxes; without it the E key), rsg-economy, rsg-housing, rsg-business, rsg-nightclubs, rsg-importexport, rsg-weaponplant and the robbery resources.

## Watching
Arrow keys: other camera of the same place. Mouse: look around, 50 degrees to each side. Wheel: zoom. Backspace: stop. Push-to-talk works. The body stands still meanwhile, and the view ends when somebody hurts it. In a vehicle it only works from the driver's seat of one that stands still.

Homes, nightclubs, the warehouse and the weapons plant are rooms in a world of their own. To show such a camera, the server moves the watcher into that world. Nobody can see them then, so it only starts when nobody is within 25 m, only on foot, and ends after 120 seconds (`Config.Inside`). Somebody who is in such a room can only watch the cameras of that room.

## Private cameras
Outside, a camera can hang within `Config.Private[kind].radius` metres of the door. They belong to the place, not the player: a new owner gets the cameras, but the guests, the police permission and the recordings are deleted. Taking a working camera down gives the item back, a broken one is lost. **Recordings** on the owner's page lists the crimes the own cameras saw.

## Evidence
The server decides what a camera sees from the distance and the direction it points (`Config.Sight`). It does not know walls.
- Saved: robberies and heists (through the export `Alarm`), the crimes in `Config.Crimes` (by their reason in the money ledger), attacks with a weapon (`Config.Violence`), and shooting a camera or cutting the power.
- The name is saved when the face is not covered. Any mask (component 1) covers it; list the ones that do not in `Config.OpenMasks`, and helmets that do in `Config.FaceHats`.
- One entry for each person and place until `Config.MergeSeconds` pass without a new crime. Within `Config.CarMinutes`, a camera outside that sees them in a car adds the number plate.
- Officers on duty are not saved.
- **Compare with somebody nearby** tells an officer how many pieces of clothing match the picture.
- This is a log, not a video: the game cannot play back what happened.

## Alarms
| Cameras at the place | What the police get |
|---|---|
| Working | The warning of the robbery, and how many people were seen and how many had a covered face |
| Dark (shot or no power) | Only the part of the map. The robbery's own warning and blip are not sent |
| None, or rsg-cctv stopped | The warning as before |

A place is dark when none of its cameras works. The casino has cameras outside only: they save who goes in.

## Warrants
rsg-police has no warrants, so they live here. An officer on duty of rank `Config.Warrant.grade` or higher, within `distance` metres of the place, writes a reason. It lasts `minutes`, the owner is told, and it is in the Discord log.

## Configuration
`shared/config.lua` explains every setting. `shared/cameras.lua` has the public cameras (`PublicSites`) and the businesses (`PrivatePlaces`). Keep the keys: evidence and cameras are saved under them.

## Commands
| Command | Who | What |
|---|---|---|
| `/cctvadmin cam [place]` | `rsg.admin` | Put up a public camera for a place |
| `/cctvadmin box [place]` | `rsg.admin` | The power box of the place is where you stand |
| `/cctvadmin repair [place]` | `rsg.admin` | Repair the cameras and the power |
| `/cctvadmin delete` | `rsg.admin` | Remove the nearest camera that staff put up (10 m) |

Without a place it takes that of the nearest camera. Without anything it prints the list of places to the F8 console. `/giveitem <id> security_camera 1` gives a camera.

## Exports
Server:
- `Alarm(site, people, kind)`: a robbery's alarm. `site` such as `store:9`, `jewel`, `paleto`, `casino`, `kortz`, `bank:legion`; `people` a list of server ids. Returns `true` (cameras work), `false` (dark: do not send your own warning) or `nil` (no cameras).
- `Crime(src, kind, site)`: another crime where the player is now. `kind` is a text `kind_<name>`; `site` is optional. `true` when a camera saw it.
- `IsWatched(site)`: `true`, `false` (dark) or `nil` (none).

Client: `Open('police' | 'mine')`, `IsWatching()`.

## Money
`service:cctv_repair`, from the bank, with the service multiplier and tax of rsg-economy.

## Tables
`rsg_cctv_cameras`, `rsg_cctv_sites`, `rsg_cctv_access`, `rsg_cctv_evidence` (`sql/rsg-cctv.sql`). Damage to public cameras and cut power are not saved: a restart repairs them.

## Security
The server checks the owner, duty, rank, position, world, item and money for every request, one at a time for each player. It measures the time at the power box itself. Where a bullet lands is only known to the shooter's own game: the server checks the distance, the world and that a gun is in hand.

## Discord log
Channel `cctv` (`set rsg_webhook_cctv`). Events: `placed`, `removed`, `repaired`, `access` (`LogPrivate`), `warrant` (`LogWarrants`), `shot`, `power` (`LogSabotage`), `evidence` (`LogEvidence`), `admin` (`LogAdmin`).

## Check in game
Nothing here has been tested in game yet.
- Every public camera: position and direction. Those at stores 1, 5 and 16, all poles and the casino are estimates.
- The camera props: do they point the way the picture looks? Otherwise change `turn` in `Config.Model` and `Config.Pole`.
- The power boxes: can you reach each one? In the stores it is the spot where the clerk hides.
- Shooting a camera, the sparks and the sounds.
- Whether players far away show up in the picture, and how the rooms of homes and clubs look from outside.
- The tablet in the hand while watching.

## 1.0.1: Kortz Center
Three public cameras at the Kortz Center (site `kortz`), one at each way in of rsg-kortzheist, with a power box on the terrace. The camera at the staff door is where the game has one; the two poles are estimates to check in game.

## Support
- https://buymeacoffee.com/rexshack
- https://rexshack.tebex.store

## 1.0.2: car wash
The owner of rsg-carwash can buy cameras for the car wash.

## 1.0.3: weed shop
The owner of rsg-weedshop can buy cameras for the shop. Selling weed without papers at its counter (`crime:weedshop`) is saved as dealing when a camera sees it.

## 1.0.4: helicopter tours
The owner of rsg-helitours can buy cameras for the office and the door.

## 1.0.5: weapon smuggling
Selling smuggled weapons to the buyer of rsg-smuggling (`crime:smuggling`) is saved as weapon dealing when a camera sees it.

## 1.0.6: clean-up
Unused code is gone. Nothing works differently.

## 1.0.7: ATM robberies
Pulling a cash machine out (rsg-atmrobbery) is saved as a robbery when a camera sees it, and so is getting away with the money.
