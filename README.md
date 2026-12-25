# Messerschmitt Me 163B for DCS World

A free Me 163B "Komet" for DCS World, by PaleRider37 Studios: outside model, clickable cockpit, own flight model, sounds and two Instant Action missions. Early test version.

![The Me 163B on its dolly, seen from the front](pictures/outside_front.jpg)

**Known fault in 0.3.15:** the altimeter's white kilometer band turns the wrong way and shows wrong numbers. The needle (hundreds of meters) is correct. A fix is coming in the next version.

**THIS MATERIAL IS NOT MADE OR SUPPORTED BY TFC.** It is not affiliated with Eagle Dynamics.
Contact: PaleRider37 Studios, chuck.brown37@gmail.com

![Cockpit, view ahead](pictures/cockpit_front.jpg)

<details><summary>More pictures</summary>

![The Me 163B from behind](pictures/outside_rear.jpg)

![Cockpit, left side](pictures/cockpit_left.jpg)

</details>

All pictures are renders of the mod's own model, not taken in DCS.

## You need
- DCS World on Windows. The aircraft needs no extra module.
- One of the two missions needs nothing else. Only the B-17 mission needs the WWII Assets Pack. The Caucasus map comes with DCS.
- About 450 MB of disk space.

## Install
1. Close DCS.
2. Download `Me-163B_0.3.15.zip` from Releases.
3. Updating? Move the old folder `Mods\aircraft\Me-163B` somewhere else first.
4. Unpack the zip into your DCS folder in Saved Games. You should then have `Saved Games\DCS\Mods\aircraft\Me-163B\entry.lua`.
5. Start DCS and assign pitch, roll, rudder, thrust and "Weapon Fire" under Controls, Me 163B.

To remove it, delete the folder `Mods\aircraft\Me-163B`.

## First flight
Instant Action, Me 163B, Caucasus. You start on the runway at Mozdok, and the targets appear ahead of you when you climb past 4,000 m, heading 265 (west).

- "Me163 C-130 Intercept (no extra modules)": six unarmed C-130 transports.
- "Me163 B-17 Intercept (needs WWII Assets Pack)": nine B-17s that shoot back.

1. Flaps down (Left Shift + F), then open the throttle smoothly (hold Num +). Slammed open, the engine usually cuts out and sometimes explodes.
2. Ease the stick back at 260 km/h.
3. Drop the wheeled dolly at once: button on the left panel, or G.
4. Climb at about 500 km/h. Full throttle burns all the propellant in about 4 minutes.
5. Never push the stick forward hard: negative g cuts the engine. Stay below 900 km/h, and below 300 km/h with flaps down.
6. Glide home at about 350 km/h. Make sure the skid is down: if you dropped the dolly with G, the skid went up, so press G again. If you used the button, it is still down unless you raised it since. Flaps down, touch down at about 260 km/h.

The cockpit is in English. For German lettering: DCS options, Special, Me 163B.

## Good to know
- Canopy: click the red lever at the top left of the panel. All levers are clicked where they are at that moment.
- The guns fire from DCS's normal entry "Weapon Fire". The button on top of the stick moves with the trigger. The circuit breakers on the right are looks only.
- Gunsight brightness: turn its knob with the mouse wheel, or assign keys or an axis under Controls, Me 163B cockpit.
- Smoke trail: both missions have it. In your own missions choose the payload "Rocket trail"; it weighs nothing. "Me 163B (AI)" also needs the command "Smoke on/off" at its first waypoint.

## Known limits
- Version 0.3.15 itself has not been flown. It is 0.3.14, which was flown in DCS 2.9.34.31370, with a corrected landing message in the two missions, the contact address on the opening screen, and changed text files. The new landing message was tested outside DCS only.
- Not confirmed in DCS yet: the three other liveries, the German lettering and the version flown by the computer.
- The flight model is based on published figures and estimates.
- Nobody has tried a landing with the skid up.
- No pilot figure yet.
- On the ground the gear lever and the dolly button do nothing, on purpose. They work once you are in the air.
- While the canopy is open, its lever hangs in front of the gear lever and the dolly button, so a click there may move the canopy. Close it first.
- The flap lever and the throttle have not been tried with the mouse in DCS yet. Keys and axes work.
- Damage to your own aircraft shows little so far. Flaps put out too fast do not break.
- The C-130s have appeared in a test flight, but nobody has attacked them yet.
- Not tested in multiplayer.
- That the button on top of the stick was the gun trigger is our assumption.
- The wheel brake control does nothing.
- Servers with a strict integrity check may refuse the mod, because it has its own flight model DLL.
- The oxygen flow indicator only looks alive: there is no oxygen system behind it.
- The motor sound is a reconstruction. No recording of the real engine was used.
- Each flight is recorded in `Saved Games\DCS\Logs\Me163_flight.csv`, on your PC only.

## Source
- `source/flight_model`: the flight model in C++ with tests. `build.bat` uses the header from your own DCS folder.
- `source/mod_scripts`: the mod's Lua and other text files.
- `source/mission`: the script, tables and tests of the two missions. For reading and reuse: the builder expects the full project folder and does not run on its own. The finished missions are in the zip.

## License
Two parts: see [LICENSE](LICENSE) for the source code and [LICENSE-RELEASE.md](LICENSE-RELEASE.md) for the finished mod. Other people's work is listed in [CREDITS.md](CREDITS.md).
