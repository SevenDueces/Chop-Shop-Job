# Chop Shop - Job (v1.0.3)

**Versions V1 to V1.02 have been tester versions, so don't worry. Follow instructions given.**

Turn your garage into a business. Steal a ride, deliver it to your mechanic and get paid.

A single-player side job for GTA VI on PS5. Free, open source and yours to tweak.

## Features

- Works with garages bought through the in-game Real Estate app
- Payouts by vehicle class, plus a distance bonus
- Damage lowers the price, so drive carefully
- Mechanic hand-off with a native Triangle prompt
- Cash goes to your wallet first, with overflow to BuckMe where supported

## Requirements

- A PS5 already set up to run GTA VI mods
- GTA VI 01.003.001 (the tested version)
- [VIModLoader](https://github.com/flashierpeak/VIModLoader) (tested on beta 0.36.1)
- [VISE](https://github.com/letilav0/VISE) (tested with vise-luau 0.2.0)
- At least one supported garage

Other game or loader versions are untested. Back up your save first.

## Install

1. Close GTA VI.
2. Download the zip from this repository's Releases page and extract it.
3. Copy the whole `Chop Shop - Job (Official Release)` folder to `/data/GTAVI-MODS/` (or `GTAVI-MODS/` on a USB drive).
4. Start VIModLoader as usual and check that VISE and Chop Shop are turned on.
5. Launch the game.

Upgrading? Remove older Chop Shop versions first so only one is active.

## How to play

1. Go into one of your garages on foot and hold **Left D-pad** for about a second.
2. Find a vehicle at least 200 m away. It must not be saved or registered to you.
3. Drive it back to the marker.
4. Park outside, clear of the garage door and near the mechanic. **Don't drive it into the garage.**
5. Get out, face the mechanic and press **Triangle**.
6. Get paid.

Hold **Left D-pad** again to quit a job before payment.

## Supported garages

Mitchell Auto Center, 7th Avenue Garage, Vela Rota Drive Garage, Persistence Road Garage, Wyatt Motors, Bonita Court Garage, Atlantic Court Garage, Store n' Bolt, Cutwater Garage, Underpass Garage, Pallet Row Garage, Canal Yard Garage.

Houses and Homestead purchases are not supported yet. Not every garage has been tested individually.

## Start sound

`scripts/chop_job_start.wav` is "Till-Gong-Bike remixes of kiddpark's Freesound #201159.wav" by Timbre (https://freesound.org/people/Timbre/sounds/404028/), a remix of "Cash Register" by kiddpark (https://freesound.org/people/kiddpark/sounds/201159/, CC BY 4.0). Timbre's remix is licensed CC BY-NC 4.0 (https://creativecommons.org/licenses/by-nc/4.0/). Changes: trimmed to the first cash register, faded out, converted to mono and lowered in volume. The sound is for non-commercial use only and is not covered by the MIT License.

## Troubleshooting

| Problem | Check |
|---|---|
| Mod not listed | Folder name and `scripts/chop_job.luau` path. Avoid a folder inside a folder. |
| No start prompt | You own a supported garage and are inside on foot. |
| No Triangle prompt | The car is outside, empty and clear of the door. Face the mechanic. |
| No payment | Room in your wallet and BuckMe account. |
| Pink marker but no route line | Normal on the tested setup. Follow the marker. |
| Crashes | Turn the mod off and check `/data/GTAVI-MODS/VIModLoader.log`. |

When reporting a bug, attach that log and say which garage and game version you used.

## Credits and license

See [CREDITS.md](CREDITS.md). Code released under the [MIT License](LICENSE). The sound has its own license, above.

Unofficial community mod, not affiliated with Rockstar Games.
