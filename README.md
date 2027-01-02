# rsg-cctv

Security cameras for the RSG framework (FiveM for GTA V Enhanced). Police watch the public ones from their tablet, players put up their own, and a camera that sees a crime saves evidence.

## Features
- **Public cameras** at the 20 stores, the banks, the bank in Paleto Bay, the jewel store, the casino, the Kortz Center and the 12 public garages. Officers on duty watch them live: **Cameras** in the police tablet.
- **Private cameras**: buy a security camera at YouTool ($600), use it at your own home, bar, nightclub, import/export company or weapons plant, choose a spot on a wall and point it. Watch it with the **Cameras** app on the phone. 4 for a home, 8 for a business, inside or outside.
- **Evidence**: a working camera that sees a crime saves the time, place, clothing, weapon and number plate. There is a name only when the face was not covered. Kept for 7 days.
- **Beating them**: shoot a camera, or cut the power at the box of the place (10 seconds). The police see that it is offline. Public cameras are repaired after 25 minutes, private ones by their owner ($150).
- **Robberies**: with working cameras the police get a description of the robbers. With dark ones they only hear which part of the map it is.
- **Privacy**: only the owner and up to 6 people they choose can watch a private camera. Police need the owner's permission, or a warrant (rank 1, within 150 m, 60 minutes). The owner is told about a warrant.
- 10 languages.

## Install
1. Update these together with this resource: rsg-core 2.19.6, rsg-inventory 2.17.0, rsg-police 1.4.0, rsg-phone 1.15.0, rsg-storerobbery, rsg-jewelheist, rsg-paletoheist and rsg-casinoheist 1.1.0.
2. Put `rsg-cctv` in resources and add `ensure rsg-cctv` to server.cfg, after rsg-inventory, rsg-police and rsg-housing.
3. The tables and the item are made on the first start. To import the tables yourself, set `Config.AutoDatabase = false` and run `sql/rsg-cctv.sql`.
4. Check the cameras in game, see "Check in game" in DOCS.md. `/cctvadmin` puts up more public cameras and moves power boxes.

## Item
`security_camera`, 450 g, stack 5. It has no picture yet.

## Discord log
Channel `cctv`. Set `set rsg_webhook_cctv "https://discord.com/api/webhooks/..."` (or the default `set rsg_webhook`) in server.cfg. Logged: private cameras (`Config.LogPrivate`), warrants (`Config.LogWarrants`), cameras shot and power cut (`Config.LogSabotage`), staff (`Config.LogAdmin`) and, off by default, every piece of evidence (`Config.LogEvidence`).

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

## License
Copyright (C) 2026 RexShack. Released under the [GNU General Public License v3.0](LICENSE) (GPLv3).
