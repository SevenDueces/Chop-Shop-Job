# Chop Shop - Job (Official Release) — Credits & source acknowledgements

Chop Shop - Job (Official Release) is an independent GTA VI single-player Luau side-job mod. Special thanks to the community developers whose tools, open-source projects, technical documentation and research made it possible to develop and test this release. The following credits identify the references consulted during development; they do not imply endorsement or that each project is a runtime dependency.

## Core runtime and native research

### VIModLoader — flashierpeak and contributors

Project: https://github.com/flashierpeak/VIModLoader

The PS5 loader used for testing (beta 0.36.1). Its published native mappings and runtime implementation helped verify native signatures, tracked ped spawning, interactions, text labels, script placement and loader behaviour. Specific source files consulted include:

- `game/01.003.001/vise_natives.h` — PS5 native catalogue.
- `port/pe/vise_own.cpp` — native helper implementation, tracked actor creation and interaction prompt text.
- `port/pe/pc_text.cpp` — native prompt text handling.
- `port/pe/vise_core.cpp` and `port/pe/vise_draw.cpp` — Luau discovery, runtime and HUD bridge.
- `payload/loader.c` — loading notification timing.
- `payload/modfolder.h`, `payload/modneeds.h`, `payload/manage/catalog.cpp`, `payload/manage/plan.cpp`, `payload/manage/ingame.cpp` — mod discovery, requirements, archive layout and loader menu naming.
- Upstream `README.md` — compatible installation layout and documented loader behaviour.

VIModLoader and its native bridge are external projects. Their source, modified loader patches and ELF binaries are not included in Chop Shop.

### VISE — letilav0 and contributors

Project: https://github.com/letilav0/VISE

The Luau runtime used by Chop Shop (vise-luau 0.2.0 in the author's PS5 logs). Its native API documentation and example scripts were reference materials for entity and controller calls, HUD, wallet/BuckMe APIs, tracked actor creation, interaction registration and waypoints.

- `docs/re-deep/vehicle-physics-controls-1.0.2.1.md` — vehicle native ABI reference.
- `scripts/lib/world_nav.luau` — waypoint/route helper reference.
- VISE Luau API/cookbook and standalone interaction documentation — tracked spawns, native Triangle interaction, interaction text, registration and cleanup.
- VISE SDK/native declaration material — argument and return types.

VISE is required separately at runtime. Chop Shop does not bundle a copy of its SDK, runtime, or example scripts.

### Kerosene — ACDevkit and contributors

Project: https://github.com/ACDevkit/Kerosene

The supplied **Kerosene 0.15.0-alpha source/SDK** and its native/ped model catalogue were consulted for native identifiers, model selection and ABI corroboration during mechanic-spawn and vehicle work. Kerosene was also present in the author's PS5 test sessions. It is not required by the final Chop Shop script.

### ViceHook — 0x000NULL and contributors

Project: https://github.com/0x000NULL/vicehook

The ViceHook SDK/native reference material supplied during development helped corroborate entity, vehicle, inventory and interaction native signatures. The PS5 loader provides its own compatible bridge. The PC ViceHook DLL is not bundled or an additional Chop Shop installation requirement.

## Property and vehicle-sale research

### Homestead — seven and contributors

Project: https://git.gtahub.st/seven/homestead

Homestead 0.5.3 and the author's supplied catalogue/log files were useful references for identifying standalone garage locations and property keys, investigating saved-vehicle and parking records, and moving the project toward reliable live ownership checks. The development inputs included:

- `listings.tsv`, `lots.tsv`, `parking.tsv`, `doors.tsv`, `safehouses.tsv`, `chop-areas.tsv`, `natives.tsv` — property, location and reference data supplied for investigation.
- `homestead-owned.tsv`, `homestead-layout.tsv`, `homestead-settings.tsv`, `homestead-chop.tsv` and Homestead logs — local test configuration, ownership and persistence diagnostics.
- The supplied Homestead binaries were examined as reference materials during the storage/persistence investigation, not incorporated into Chop Shop.

The final release independently checks live game inventory/property ownership, and was tested using the **vanilla GTA VI in-game Real Estate app**. It does not require Homestead or its configuration files, nor does it distribute the original Homestead data files, binaries or private saves.

### Palmshift 2.0.0 — Piixell / Marco Morra and contributors

Project: https://github.com/Piixell/Palmshift

The supplied `Palmshift-2.0.0.zip` source workspace was consulted when investigating proper car resale, safe payment and persistent garage records. Relevant source references included:

- `src/scripts/registration.luau` — transaction/request shapes used during the experimental resale investigation.
- The workspace's `src/scripts/inventory.luau`, `src/scripts/ownership.luau`, `src/scripts/bank.luau`, `src/scripts/local_garage.luau` and `src/scripts/delivery.luau` — related inventory, ownership, bank and delivery implementation available as reference context.
- `src/native/vise.h` and `src/native/Registration.cpp` — related native/registration reference material.

Palmshift's own credits acknowledge **vise-trailer by bagelshootingvertigo** (https://github.com/bagelshootingvertigo/vise-trailer) and upstream SDK and inventory reference projects. We respect those upstream acknowledgements; those projects are indirect references, not claimed as direct Chop Shop dependencies. The final exterior-only sale flow is a separate implementation. Palmshift's source, plugin and assets are not shipped in Chop Shop. Its source workspace identifies its own licenses and attribution requirements in LICENSE and NOTICE.

## Original Chop Shop development and testing

Thanks to the mod's author and tester for the original Chop Shop Luau scripts, controller design, real estate app testing, garage/room/entrance and mechanic coordinates, repeated gameplay verification, screenshots and logs, and the original `chop_job_start.wav`. The recorded location workflow and the following project-specific source files guided the final release:

- `chop_job.luau` — original job script and its iterative development versions, including the user-confirmed V1.8.2 Beta and the user-confirmed v1.0.3 dialogue update.
- `property_recorder.luau` and `property_recorder_v1_1_ground.luau` — garage and mechanic positions, including ground placement.
- `chop_record_probe_v2.luau`, `chop_record_probe_v3.luau` — read-only diagnostics used while investigating vehicle persistence and inventory links.
- VIModLoader logs, screenshots and recordings supplied by the tester — evidence for fixes and stability.
- Host-side Lua regression fixtures and archive-name planning test — local validation, not hardware emulation.

The authored mod includes the script and user-provided start sound only, plus its release documentation. Earlier diagnostic scripts, logs, test environment mods, source snapshots, and personal information are not part of the public install package.

## Respect for creators

All third-party names, projects and trademarks belong to their respective owners. This credits file is an acknowledgement of development references, not a transfer of their licenses or a claim that Chop Shop is an official fork or supported by their creators. Please support the upstream developers and retain relevant upstream notices if incorporating any of their source in future work. Confirm permission to redistribute any custom audio or assets before publishing a public download.

GTA VI and its vanilla in-game Real Estate app belong to Rockstar Games and Take-Two Interactive. Chop Shop is an independent fan-made mod and is not affiliated with or endorsed by them, VIModLoader, VISE, or the other projects acknowledged above.
