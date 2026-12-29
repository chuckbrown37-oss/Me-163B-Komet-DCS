# Messerschmitt Me 163B for DCS World

A free Me 163B "Komet" for DCS World, by PaleRider37 Studios: outside model, clickable cockpit, own flight model, sounds, ground crew and four Instant Action missions. Early test version.

**Version 0.3.36 has no recorded test flight yet.** It is tested outside DCS only. Testers are welcome: see [Help test it](#help-test-it).

**New since 0.3.26:**
1. Less drag: the clean aircraft follows Messerschmitt's drag chart of April 1944. It glides much farther and climbs a little quicker. Before, it had 15 to 29 % too much drag at normal speeds.
2. Spins and tumbles end when you let go of stick and pedals.
3. Above Mach 0.84 the nose drops hard by itself. The warning horn also sounds from Mach 0.80.
4. Flaps wear, bend and tear off above 310 km/h.
5. The dolly falls, bounces and rolls away. Dropped too low, it hits the aircraft.
6. The ground crew drives and walks up to you. You can call it in every mission, under F8 or F10 in the radio menu.
7. "Hints" switch for the help texts, better computer-flown Me 163s, seat belts, and many reworked parts inside and outside.

![The Me 163B on its dolly, seen from the front](pictures/outside_front.jpg)

**THIS MATERIAL IS NOT MADE OR SUPPORTED BY TFC.** It is not affiliated with Eagle Dynamics.
Contact: PaleRider37 Studios, chuck.brown37@gmail.com

![Cockpit, view ahead](pictures/cockpit_front.jpg)

![The pilot in the aircraft, seen from outside](pictures/pilot.jpg)

<details><summary>More pictures</summary>

![The Me 163B from behind](pictures/outside_rear.jpg)

![Cockpit, left side](pictures/cockpit_left.jpg)

![Cockpit, right side](pictures/cockpit_right.jpg)

</details>

All pictures are renders of the mod's own model, not taken in DCS. They still show the paint and cockpit of an older version.

## You need
- DCS World on Windows. The aircraft needs no extra module.
- Three of the four missions need nothing else. Only the B-17 mission needs the WWII Assets Pack. The Caucasus map comes with DCS.
- About 900 MB of disk space.

## Install
1. Close DCS.
2. Download `Me-163B_0.3.36.zip` from Releases.
3. Updating? Move the old folder `Mods\aircraft\Me-163B` somewhere else first.
4. Unpack the zip into your DCS folder in Saved Games. You should then have `Saved Games\DCS\Mods\aircraft\Me-163B\entry.lua`.
5. Start DCS and assign pitch, roll, rudder, thrust and "Weapon Fire" under Controls, Me 163B.

To remove it, delete the folder `Mods\aircraft\Me-163B`.

## First flight
Instant Action, Me 163B, Caucasus. Best for a first flight: "Me163 C-130 Intercept (no extra modules)". You start on the runway at Mozdok with the engine running. The targets appear ahead of you when you climb past 4,000 m, heading 265 (west).

- "Me163 C-130 Intercept (no extra modules)": six unarmed C-130 transports.
- "Me163 B-17 Intercept (needs WWII Assets Pack)": nine B-17s that shoot back.
- "Me163 Ground crew start (engine off)": the C-130s again, but you call the ground crew and start the engine yourself.
- "Me163 Test of the AI pilots": you start on the runway at Mozdok and can watch with F2. Of three Me 163s flown by the computer, one attacks a C-130, one takes off and attacks, one lands. The result comes as text.

1. Flaps down (Left Shift + F), then open the throttle smoothly (hold Num +). Slammed open, the engine usually cuts out and sometimes explodes.
2. Ease the stick back at 260 km/h. The aircraft leaves the ground at about 270.
3. Drop the wheeled dolly at 6 to 9 m (20 to 30 ft): small cross handle on the left panel, or G. Below 5 m it bounces back up and the aircraft explodes.
4. Climb at about 500 km/h. Full throttle burns all the propellant in about 4 minutes.
5. Never push the stick forward hard: negative g cuts the engine. Stay below 850 km/h, where the horn starts, and below 300 km/h with flaps down. If the nose drops by itself, you are too fast: close the throttle and pull at once.
6. If it spins, close the throttle, let go of stick and pedals, and wait until it flies again.
7. Glide home at 300 to 350 km/h with skid and flaps up: 13 to 15 km for every 1,000 m of height. For the landing the skid must be down: if you dropped the dolly with G, the skid went up, so press G again. If you used the cross handle, it is still down unless you raised it since. Flaps down, approach at 200 to 220 km/h, touch down at 180 to 190.

The cockpit is in English. For German lettering, or to turn the help texts ("Hints") off: DCS options, Special, Me 163B.

## Ground crew
Calling them works in DCS, from the cockpit and from the radio menu. They only come to an aircraft that stands still on its dolly.

1. Click the helmet plug at your right hip, or press J or Right Ctrl + G. Or open the radio menu (\\ key), then F10 Other, "Request ground crew".
2. Wait for "Clear to start", about 28 seconds after the call. If you start or roll earlier, they vanish. Then start the engine: throttle to idle, Right Shift + Home.
3. Send them away: click the plug or press J again, or press Right Ctrl + Right Shift + G. Or use F10 Other, "Disconnect ground crew". They also go when you start the engine and roll.

If nobody comes, the engine should start without them. No saved flight log shows a start without them yet. For fuel and ammunition: radio menu, F10 Other, "Rearm and refuel", or F8.
For the radio menu on your stick, assign "Communication menu" under Controls, Me 163B.

## Cockpit systems
They follow period manuals. Where those give no answer, we chose.

- Engine start: throttle to idle, then the button in the throttle box, seen through the hole in the throttle arm, or Right Shift + Home. Nothing else has to be switched on. After a stop the engine needs 2 minutes before it starts again.
- Engine stop: throttle to idle, then click the plate "0 OFF", or Right Shift + End.
- Power: the round button on the diamond plate, left of the airspeed dial, or Right Ctrl + B. Lamps, speed warning and pitot heat flag need it, the engine does not. It is off after a cold start, and on when a mission starts with the engine running.
- Flaps: Left Shift + F down, Left Ctrl + F up, or F to change over, one press each. Or by hand: Right Ctrl + Right Shift + F chooses up, hold or down, Right Ctrl + F pumps, five strokes for full flaps. A thin rod on each wing shows them.
- Canopy: the round knob, or Left Ctrl + C. The long red handle throws it off: hold it for two seconds.
- Skid and dolly lamps: red means dolly still on or skid up, green means dolly gone or skid fully down.
- A buzzing tone warns from 850 km/h or Mach 0.80. A red lamp warns when 200 kg of T-Stoff or less are left.

## Good to know
- All levers are clicked where they are at that moment.
- Altimeter: the needle shows hundreds of meters. The white band shows whole kilometers and turns steadily with the needle.
- Landing skid: it gives way when it touches the ground.
- Weight: 4,100 kg at take-off plus 80 kg for the dolly, about 2,100 kg at landing.
- The pilot is seen from outside only. The right hand follows the stick.
- The guns fire from DCS's normal entry "Weapon Fire". The button on top of the stick moves with the trigger. The eight circuit breakers in the box on the right are looks only.
- Gunsight brightness: turn its knob with the mouse wheel, or assign keys or an axis under Controls, Me 163B cockpit.
- Smoke trail: your aircraft has it in all four missions. The computer-flown ones in the AI mission show only thin smoke. In your own missions choose the payload "Rocket trail"; it weighs nothing. "Me 163B (AI)" also needs the command "Smoke on/off" at its first waypoint.

## Known limits
- Not confirmed in DCS yet: the end of a spin, the nose drop, flaps tearing off, rearming, the open canopy seen from inside, trim buttons on the stick, the repaired AI mission and the "Hints" switch.
- Worked in the flight with 0.3.24: restarting the engine in the air, trim wheel, altimeter, dolly release, throwing off the canopy and the landing. The canopy was changed after that, so throwing it off needs a new look.
- Not confirmed in DCS yet: the empty seat after bailing out, the simpler models for distance, the separate hit model and the frame rate.
- Not confirmed in DCS yet: the three other liveries, the German lettering and the version flown by the computer.
- The flight model is based on published figures and estimates. The new drag has not been checked in DCS yet.
- On the ground the tires stand several centimeters too deep.
- Nobody has tried a landing with the skid up.
- On the ground the gear lever and the dolly handle do nothing, on purpose. They work once you are in the air.
- While the canopy is open, its lever hangs in front of the gear lever and the dolly handle, so a click there may move the canopy. Close it first.
- With the canopy open and your head far to the left, the red canopy handle covers the plate "0 OFF". Lean back to the middle.
- The flap lever and the throttle have not been tried with the mouse in DCS yet. Keys and axes work.
- Damage to your own aircraft shows little so far.
- The C-130s have appeared in a test flight, but no hit by a player has been recorded yet.
- Nobody sits in the trucks while they drive, and the arrival can only be seen from up to about 200 m away.
- Not tested in multiplayer.
- That the button on top of the stick was the gun trigger is our assumption.
- The wheel brake control does nothing. The handles for T-Stoff dump and tow release are looks only.
- Servers with a strict integrity check may refuse the mod, because it has its own flight model DLL.
- The oxygen flow indicator only looks alive: there is no oxygen system behind it.
- The motor sound is a reconstruction. No recording of the real engine was used.
- Each flight is recorded in `Saved Games\DCS\Logs\Me163_flight.csv`, on your PC only.

## Help test it
Please look at these first: does it leave a spin when you let go, is the nose drop too strong or too weak, how does it glide and land, does "Rearm and refuel" open DCS's window, does the canopy stay visible from inside when open, do your trim buttons work, and what do the three computer-flown aircraft do?

Send a report to the contact address above, with:
- the version, 0.3.36, and your DCS version
- the mission, what you did and what happened
- the file `Saved Games\DCS\Logs\dcs.log`. Copy it before you start DCS again. It can contain your Windows user name and details of your PC, so do not post it in public without looking through it.

## Source
- `source/flight_model`: the flight model in C++ with tests. `build.bat` uses the header from your own DCS folder.
- `source/mod_scripts`: the mod's Lua and other text files.
- `source/mission`: the script, tables and tests of the missions, with the ground crew's menu in `ground_crew` and the test of the AI pilots in `ai_test`. For reading and reuse: the builders expect the full project folder and do not run on their own. The finished missions are in the zip.

## License
Two parts: see [LICENSE](LICENSE) for the source code and [LICENSE-RELEASE.md](LICENSE-RELEASE.md) for the finished mod. Other people's work is listed in [CREDITS.md](CREDITS.md).
