# Chop Shop - Job (Official Release) 

**Stable v1.0.3 · Standard Edition · PS5 · Single-player**

**Versions V1 to V1.02 have been tester versions first so don't worry. Follow instructions given.**

A garage-based Chop Shop side job with an exterior mechanic hand-off, dynamic vehicle payouts, damage deductions, distance bonuses, cash/BuckMe payments, a job-start sound, and a native Triangle interaction.

> **Compatibility — vanilla in-game Real Estate app only**
>
> This release only supports the listed standalone 8 garages purchased through the vanilla GTA VI in-game Real Estate app. Garages acquired through Homestead or other third-party property mods are not currently supported. Support for additional secret/given and Homestead garages is planned for a future update. Houses and unowned garages are not eligible.

**Tested with the vanilla GTA VI in-game Real Estate app.** The original V1.8.2 Beta gameplay was confirmed on the developer's PS5 using garages purchased through the game's real estate system. The developer subsequently confirmed the v1.0.3 dialogue update works flawlessly in-game. This Official Release packages that same confirmed gameplay, with only release branding and the loading-title layout adjusted. No manually maintained ownership list or external property purchase system is required by the script. The mod still requires VIModLoader and VISE; “vanilla Real Estate app” describes the base-game property integration, not an unmodded game session.

## 1. Requirements

- A PS5 already configured to run GTA VI mods through VIModLoader; use your own copy of the game and only play single-player.
- Tested game version: **01.003.001**.
- Tested loader: **VIModLoader beta 0.36.1**, with the **vise-luau 0.2.0** runtime in the supplied gameplay logs.
- An enabled compatible VISE runner providing the native, input, HUD, audio and safe BuckMe transaction APIs used by this mod. VISE is installed separately, once. Keep the working version if you already have one.
- At least one listed standalone garage purchased through the **vanilla in-game Real Estate app**, owned by the current character/eligible shared inventory. Homestead purchases and houses are not supported in this release.
- A backup of your GTA save and existing mods directory before updating.

If you do not already have the loader and VISE, obtain their compatible builds from their respective official projects:

- VIModLoader: https://github.com/flashierpeak/VIModLoader
- VISE: https://github.com/letilav0/VISE

Use the setup instructions for your exact console/game build. This archive is only the Chop Shop script and sound; it does not contain a loader ELF, VISE binaries, game files, or a custom font. Other game builds, firmware combinations and loader versions are not certified by this release.

## 2. Download and extract on Windows

1. Download the new v1.0.3 release ZIP named `Chop Shop - Job (Official Release).zip` and extract it using Windows File Explorer (right-click → Extract All) or your usual ZIP extractor.
2. Inside the extracted download, locate the folder named exactly **Chop Shop - Job (Official Release)**. Its contents are:

       Chop Shop - Job (Official Release)/
         README.md
         SHA256SUMS.md
         CREDITS.md
         scripts/
           chop_job.luau
           chop_job_start.wav

3. Keep the file names and directory structure intact. The folder name is how the loader identifies the mod in its Mods list. Do not rename the sound or copy only the Lua file if installing fresh.

## 3. Install VISE if it is not already present

If your current setup already loads `vise-luau.asi`, skip this section. Do not install a second copy.

1. Close GTA VI completely.
2. Obtain the compatible VISE Runner Bundle from the official VISE release page. Extract it on your PC.
3. Create `/data/GTAVI-MODS/VISE/plugins/` on the PS5 if required, and copy the bundle's `plugins/vise-luau.asi` into it.
4. The VIModLoader mods screen should show VISE as enabled. If you use a different already-working folder arrangement, keep it; the runner must only be loaded once.

Do not install PC-only DLLs or run PC installers on PS5. VISE is the runtime for this Luau script; it is not necessary to compile a new loader for Chop Shop.

## 4. Install or upgrade Chop Shop

1. Close GTA VI completely. Use your usual PS5 FTP connection or USB transfer method.
2. Back up any old Chop Shop script, start sound, and optional font to a location **outside** the active mods directory.
3. If upgrading, remove or disable the previous **Chop Shop - JobV1** folder (or any earlier Chop Shop version) in VIModLoader before installing the newly named folder. Do not keep both versions enabled. Check for stray old copies in `/data/GTAVI-MODS/scripts/` or another mod folder. Do not remove unrelated mods, VISE, or other shared scripts. Moving an old `.luau` to another folder within an enabled mod might still load it; store backups outside the active tree.
4. Copy the complete **Chop Shop - Job (Official Release)** folder directly into `/data/GTAVI-MODS/`. With the tested VIModLoader layout, the result is:

       /data/GTAVI-MODS/
         VISE/
           plugins/
             vise-luau.asi
         Chop Shop - Job (Official Release)/
           README.md
           SHA256SUMS.md
           CREDITS.md
           scripts/
             chop_job.luau
             chop_job_start.wav

   If you already use a licensed/custom Chop Shop font at `scripts/fonts/ChopJob.ttf`, retain that existing font in the applicable scripts directory. No font file is bundled. The packaged script uses the same existing font request and HUD fallback as the tested build.

5. Send/start your existing VIModLoader using your normal configured payload-sender procedure with the game closed. Do not replace or recompile the loader just to install Chop Shop. If switching versions of VIModLoader itself, follow its documented restart procedure.
6. Open the VIModLoader page (or in game, Pause → VIModLoader), look for **Chop Shop - Job (Official Release)**, and select **Turn on** if it is Off. Changes made in the pause-menu Mods list normally apply at the next game launch. Do not use experimental live reload for a VISE script.
7. Launch GTA VI. During the early Luau HUD phase, the two-line title should read `Chop Shop - Job (Official Release)`. The VIModLoader log at `/data/GTAVI-MODS/VIModLoader.log` should contain:

       chop_job: Chop Shop - Job (Official Release) loaded [V1.0.3 STABLE]

   Note: the loader's earlier Debug: **VIModLoader: mods loaded** notification enumerates DLL/ASI modules (such as vise-luau.asi). A Luau script cannot add itself to that earlier binary list on an unmodified loader; the separate Mods menu entry comes from the named folder.

### USB alternative

If your VIModLoader setup uses USB, extract the ZIP on your computer and copy the named folder into `GTAVI-MODS/` at the root of the USB drive. The same `Chop Shop - Job (Official Release)/scripts/` structure is required. Use the loader's normal USB install/enable workflow with GTA closed. Do not leave a second active installed copy on the PS5 or USB.

## 5. How to play

1. Open GTA VI's **vanilla in-game Real Estate app** and buy/own one of the supported standalone garages. Only this ownership workflow is supported in v1.0.3; Homestead garage purchases are planned for future support. The script checks ownership automatically. No manual configuration or purchase of a house is needed.
2. Near an owned garage, the hint reads “Head inside. There's work waiting.” Enter the garage **on foot**. Hold **Left D-pad** for approximately one second. The job-start sound plays if the audio API and WAV are available. The briefing reads “Source a vehicle from another neighbourhood. Bring it back to your mechanic.”
3. Acquire an eligible unregistered vehicle at least **200 metres** from the original job starting point. The mod records the exact vehicle and displays the return marker and a preliminary quote with a random confirmation, such as “This ride will do. Head back.”
4. Follow the pink return marker to the garage where you started. A full pink route is only drawn on versions providing the relevant mission GPS native; on the tested PS5 setup a pink destination marker was confirmed.
5. Park the stolen vehicle **outside**, clear of the garage door (5–30 m from the entrance and within 25 m of the mechanic's recorded spot). Leave the car empty and on the same street level. Do not drive the stolen car into the garage or save/register it in the game's storage system.
6. Step out and follow the prompt “Let's get this chopped. Speak to your mechanic.” Walk up to the mechanic and face him. When the native **Triangle — CHOP UP STOLEN VEHICLE** prompt appears, press **Triangle**. L2 is not required.
7. After the hand-off is verified, payment goes to your wallet first; overflow goes to BuckMe via a safe bank transaction if supported and room is available. The payout depends on vehicle class, distance and condition. The receipt displays the sale amount and the cash/BuckMe breakdown without the technical exterior hand-off label.
8. Allow the approximately three-second vehicle fade and verified removal to finish. The mechanic is cleaned up by the script. You can then begin a new job from an eligible garage.
9. To ditch a job before payment, hold **Left D-pad** again. A committed/pending payment cannot be cancelled in a way that would duplicate a sale.

## 6. Supported vanilla standalone garages (mapped locations)

| Garage | Garage |
|---|---|
| Mitchell Auto Center | 7th Avenue Garage |
| Vela Rota Drive Garage | Persistence Road Garage |
| Wyatt Motors | Bonita Court Garage |
| Atlantic Court Garage | Store n' Bolt |
| Cutwater Garage | Underpass Garage |
| Pallet Row Garage | Canal Yard Garage |

The garage catalogue is explicit: only the mapped standalone garages purchased through the vanilla in-game Real Estate app are supported; the script verifies ownership at these mapped locations. Additional garages purchased through Homestead are planned for future support and are not part of this release. It is not an automatic discovery system for every new property added in future game updates. The user's successful game testing included Atlantic Court Garage and their mapped base-game garage workflow; not every listed garage/character combination or save reload has been separately certified here.

## 7. Features

- Automatic vanilla Real Estate app garage ownership checks and standalone-garage-only activation.
- Contextual garage hints within a 40 m radius, timed/fading white messages and a stolen-vehicle exit warning.
- Professional dialogue with 8 pickup confirmations × 3 return instructions (24 independent RNG combinations; repeats possible), a revised mechanic prompt, and a cleaner sale receipt. Technical sale diagnostics remain in the log.
- Recorded exterior mechanic locations with grounded spawning, fade-in, and cleanup.
- Native Triangle interaction: **CHOP UP STOLEN VEHICLE**, with a compatibility fallback if registration fails.
- Pink destination marker, vehicle-class pricing, distance bonuses, and damage deductions.
- Wallet-first payout to the $20,000 wallet cap; safe BuckMe overflow where supported. No raw bank writes. If full/unsupported funds prevent full payment, the vehicle is retained.
- Exterior-only sale, verified vehicle fade/removal, and protection against stored/registered vehicle records and duplicate payment.
- Included original job-start WAV (optional audio playback; gameplay remains available if the audio API fails).

## 8. Troubleshooting

| Problem | What to check |
|---|---|
| Mod missing from VIModLoader | Check the exact named folder and `scripts/chop_job.luau` location. Avoid double nesting or placing the ZIP itself in the active folder. Confirm VISE is enabled. |
| Mod says Off | Turn it on, close GTA and relaunch. |
| No start prompt | Make sure the supported standalone garage was purchased through the vanilla in-game Real Estate app, is actually owned, and the player is inside on foot. The contextual hint fades; the hold control still works when eligible. |
| No sound | Verify `scripts/chop_job_start.wav` is present, the original name is unchanged, and your VISE build supports audio. Check `chop_job SOUND: start sound played=true` in the log. |
| No Triangle | Park the exact unregistered vehicle outside, empty and clear of the door, then approach and face the grounded mechanic. If the native interaction is unavailable, the compatibility prompt is used. |
| Sale not ready / stored | Move the vehicle to the correct exterior spot. If it has entered storage or gained an inventory link, cancel the unpaid job and start with a fresh vehicle. |
| No payment | Check wallet and BuckMe account room and the log for PAYMENT messages. The mod deliberately refuses unsafe bank writes. |
| Vehicle returns after sale | Preserve the log, note the garage and whether it was parked fully outside, and send the log for investigation. Do not force-delete another vehicle or edit the garage inventory. |
| Pink marker but no line | Expected on the tested PS5 loader where the mission-route native is unsupported. Follow the pink destination marker. |
| Game crash | Close the game, disable Chop Shop (or move its whole folder outside the active mods directory), and restore the prior stable script and save if needed. Keep the loader log. |

## 9. Release, compatibility and rollback

### v1.0.3 — Official Release (1 January 2027)

- v1.0.1: revised the job-start briefing.
- v1.0.2: revised the outside-garage invitation.
- v1.0.3: randomised pickup confirmation and return instructions, polished mechanic dialogue, and hid “(exterior hand-off)” on the sale receipt without changing its underlying log or sale logic.
- The developer confirmed v1.0.3 works flawlessly in-game. The release now carries the requested name **Chop Shop - Job (Official Release)**. Only the title, release version/log identity, and two-line loading title presentation were adjusted after that confirmation. The mod folder name is used by VIModLoader's Mods menu.
- Supported garage purchases: vanilla in-game Real Estate app only. **Planned future update:** additional Homestead garage locations and compatibility. No release date is announced.
- All earlier stable gameplay, payouts, ownership checks, inputs, waypoint/marker, mechanic and fade/removal behaviour are retained. The original v1.0.0 ZIP and developer checkpoint remain preserved separately.

Local syntax, simulated regression, ZIP integrity and loader archive-planner checks validate this package. The newly branded title has not yet been visually rechecked on PS5. The original test reports establish the known game/loader compatibility, not a guarantee for every garage, every save/reload or every game/loader build. “Official Release” means the official release of this independent community mod, not a Rockstar Games release.

To uninstall, close GTA VI and turn off or move **Chop Shop - Job (Official Release)** outside the active mods tree. Restore the previous copy only if needed; never run both. Keep your original save and the previous console-confirmed stable baseline. Verify the SHA-256 hashes in `SHA256SUMS.md` if you need to check that the script/sound are unchanged.

## 10. Source acknowledgements

Special thanks to **VIModLoader (flashierpeak), VISE (letilav0), Kerosene (ACDevkit), ViceHook (0x000NULL), Homestead (seven) and Palmshift (Piixell)** and their contributors. Read **CREDITS.md** for the full homage and file-level source/reference list, and the distinctions between required runtime, technical references and test-only research. No upstream mod source bundles or binaries are included.

This is an independent community mod; it is not affiliated with Rockstar Games or the loader/runtime authors. The WAV is the original user-supplied sound; confirm redistribution rights before posting this archive publicly.
