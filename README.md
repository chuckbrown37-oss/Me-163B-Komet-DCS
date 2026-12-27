# Messerschmitt Me 163B for DCS World

A free Me 163B "Komet" for DCS World, by PaleRider37 Studios: outside model, clickable cockpit, own flight model, sounds and three Instant Action missions. Early test version.

**Version 0.3.24.1 is version 0.3.24 with a corrected readme.** 0.3.24 was test flown once, on 27 December 2026 in DCS 2.9.34.31370. Testers are welcome: see [Help test it](#help-test-it).

**Known faults, to be repaired in the next version:**
1. Seen from the cockpit, the canopy vanishes when it is fully open.
2. The radio menu (\ key) does not open, so F8 and F10 can't be used, also not for rearming.
3. The ground crew can't be called, neither by click or key nor by radio menu. The engine does not need them.
4. The trim buttons on one tester's stick did nothing. The trim wheel on the left wall of the cockpit works.

![The Me 163B on its dolly, seen from the front](pictures/outside_front.jpg)

**THIS MATERIAL IS NOT MADE OR SUPPORTED BY TFC.** It is not affiliated with Eagle Dynamics.
Contact: PaleRider37 Studios, chuck.brown37@gmail.com

![Cockpit, view ahead](pictures/cockpit_front.jpg)

![The pilot in the aircraft, seen from outside](pictures/pilot.jpg)

<details><summary>More pictures</summary>

![The Me 163B from behind](pictures/outside_rear.jpg)

![Cockpit, left side](pictures/cockpit_left.jpg)

</details>

All pictures are renders of the mod's own model, not taken in DCS.

## You need
- DCS World on Windows. The aircraft needs no extra module.
- Two of the three missions need nothing else. Only the B-17 mission needs the WWII Assets Pack. The Caucasus map comes with DCS.
- About 750 MB of disk space.

## Install
1. Close DCS.
2. Download `Me-163B_0.3.24.1.zip` from Releases.
3. Updating? Move the old folder `Mods\aircraft\Me-163B` somewhere else first.
4. Unpack the zip into your DCS folder in Saved Games. You should then have `Saved Games\DCS\Mods\aircraft\Me-163B\entry.lua`.
5. Start DCS and assign pitch, roll, rudder, thrust and "Weapon Fire" under Controls, Me 163B.

To remove it, delete the folder `Mods\aircraft\Me-163B`.

## First flight
Instant Action, Me 163B, Caucasus. Best for a first flight: "Me163 C-130 Intercept (no extra modules)". You start on the runway at Mozdok with the engine running. The targets appear ahead of you when you climb past 4,000 m, heading 265 (west).

- "Me163 C-130 Intercept (no extra modules)": six unarmed C-130 transports.
- "Me163 B-17 Intercept (needs WWII Assets Pack)": nine B-17s that shoot back.
- "Me163 Ground crew start (engine off)": the C-130s again, but you start the engine yourself. The texts in this mission still tell you to call the ground crew first. Skip that: throttle to idle, then Right Shift + Home.

1. Flaps down (Left Shift + F), then open the throttle smoothly (hold Num +). Slammed open, the engine usually cuts out and sometimes explodes.
2. Ease the stick back at 260 km/h. The aircraft leaves the ground at about 270.
3. Drop the wheeled dolly at once: small cross handle on the left panel, or G.
4. Climb at about 500 km/h. Full throttle burns all the propellant in about 4 minutes.
5. Never push the stick forward hard: negative g cuts the engine. Stay below 900 km/h, and below 300 km/h with flaps down.
6. Glide home at about 350 km/h. Make sure the skid is down: if you dropped the dolly with G, the skid went up, so press G again. If you used the cross handle, it is still down unless you raised it since. Flaps down, approach at 200 to 220 km/h, touch down at 180 to 190.

The cockpit is in English. For German lettering: DCS options, Special, Me 163B.

## Cockpit systems
They follow period manuals. Where those give no answer, we chose.

- Engine start: throttle to idle, then the button in the throttle box, seen through the hole in the throttle arm, or Right Shift + Home. Nothing else has to be switched on. After a stop the engine needs 2 minutes before it starts again.
- Engine stop: throttle to idle, then click the plate "0 OFF", or Right Shift + End.
- Power: the round button on the diamond plate, left of the airspeed dial, or Right Ctrl + B. Lamps, speed warning and pitot heat flag need it, the engine does not. It is off after a cold start.
- Flaps: Left Shift + F down, Left Ctrl + F up, or F to change over, one press each. Or by hand: Right Ctrl + Right Shift + F chooses up, hold or down, Right Ctrl + F pumps, five strokes for full flaps. A thin rod on each wing shows them.
- Canopy: the round knob, or Left Ctrl + C. The long red handle throws it off: hold it for two seconds.
- Skid and dolly lamps: red means dolly still on or skid up, green means dolly gone or skid fully down.
- A buzzing tone warns from 850 km/h. A red lamp warns when 200 kg of T-Stoff or less are left.

## Good to know
- All levers are clicked where they are at that moment.
- Altimeter: the needle shows hundreds of meters. The white band shows whole kilometers and turns steadily with the needle.
- Landing skid: it gives way when it touches the ground.
- Weight: 4,100 kg at take-off plus 80 kg for the dolly, about 2,100 kg at landing.
- The pilot is seen from outside only. The right hand follows the stick.
- The guns fire from DCS's normal entry "Weapon Fire". The button on top of the stick moves with the trigger. The eight circuit breakers in the box on the right are looks only.
- Gunsight brightness: turn its knob with the mouse wheel, or assign keys or an axis under Controls, Me 163B cockpit.
- Smoke trail: all three missions have it. In your own missions choose the payload "Rocket trail"; it weighs nothing. "Me 163B (AI)" also needs the command "Smoke on/off" at its first waypoint.

## Known limits
- The four known faults at the top of this page.
- Worked in the flight with 0.3.24: restarting the engine in the air, trim wheel, altimeter, dolly release, throwing off the canopy (seen from inside and outside) and the landing. DCS's log showed no Me 163 errors.
- Not confirmed in DCS yet: starting the engine on the ground (no saved flight log shows one), the empty seat after bailing out, the simpler models for distance, the separate hit model and the frame rate.
- Not confirmed in DCS yet: the three other liveries, the German lettering and the version flown by the computer.
- The flight model is based on published figures and estimates.
- Nobody has tried a landing with the skid up.
- On the ground the gear lever and the dolly handle do nothing, on purpose. They work once you are in the air.
- While the canopy is open, its lever hangs in front of the gear lever and the dolly handle, so a click there may move the canopy. Close it first.
- The flap lever and the throttle have not been tried with the mouse in DCS yet. Keys and axes work.
- Damage to your own aircraft shows little so far. Flaps put out too fast do not break.
- The C-130s have appeared in a test flight, but no hit on one has been recorded yet.
- Not tested in multiplayer.
- That the button on top of the stick was the gun trigger is our assumption.
- The wheel brake control does nothing. The handles for T-Stoff dump and tow release are looks only.
- Servers with a strict integrity check may refuse the mod, because it has its own flight model DLL.
- The oxygen flow indicator only looks alive: there is no oxygen system behind it.
- The motor sound is a reconstruction. No recording of the real engine was used.
- Each flight is recorded in `Saved Games\DCS\Logs\Me163_flight.csv`, on your PC only.

## Help test it
Please look at these first: does the engine start on the ground in the engine-off mission, does the canopy go and come back when you open it, do your trim buttons work, does the radio menu open for you, does the aircraft jump or change when you zoom away, do hits on it count, is the seat empty after you bail out, and how is the frame rate?

Send a report to the contact address above, with:
- the version, 0.3.24.1, and your DCS version
- the mission, what you did and what happened
- the file `Saved Games\DCS\Logs\dcs.log`. Copy it before you start DCS again. It can contain your Windows user name and details of your PC, so do not post it in public without looking through it.

## Source
- `source/flight_model`: the flight model in C++ with tests. `build.bat` uses the header from your own DCS folder.
- `source/mod_scripts`: the mod's Lua and other text files.
- `source/mission`: the script, tables and tests of the missions, with the ground crew's menu in `ground_crew`. For reading and reuse: the builders expect the full project folder and do not run on their own. The finished missions are in the zip.

## License
Two parts: see [LICENSE](LICENSE) for the source code and [LICENSE-RELEASE.md](LICENSE-RELEASE.md) for the finished mod. Other people's work is listed in [CREDITS.md](CREDITS.md).
