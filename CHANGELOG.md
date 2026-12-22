# Changelog

## 0.13.1 (2026-12-23)

- Small changes behind the scenes. Normal runs play the same as in 0.13.0.

## 0.13.0 (2026-11-18)

- Thousand Needles: the crosswind now carries you a whole lane over whenever you're in the air: on a jump, off a ramp, and on the drop after a Wind Rider. It blows you the way the streaks and the gauge show, slowly at first, so you're still over what you jumped, and you land in the next lane. At the road's edge it has nowhere to take you. Lane changes still work in the air, so you can steer against it. Hazards there are only ever laid so that there's a way through with the wind as it is, and nothing to jump, and no ramp, arrives just after the wind turns. Coins over a pit follow the way you'll be blown.
- Wind Rider: the wyvern flies right under you, where it used to hang about two yards below. You sit at its wing roots, with its body and tail behind you, and the camera looks a little lower in flight so the wyvern is in view.
- Winterspring: the icy road looks and feels like ice. A lane change on the ground slides about a quarter of a lane past the middle of the lane and comes back, throwing up a spray of ice and leaving scraped lines on the road, and the road has glints of ice on it. The slide stops short of anything in the next lane, so it doesn't change what you hit or pick up. A lane change made in the air lands without a slide, and one you turn back from partway slides only a little.
- Your character's lean into a lane change is the same at any frame rate. It used to lean further at low frame rates and could twitch above 120 frames a second.
- The top speed is 48 yards a second, up from 38. With 25-second zones and the Normal start you now keep speeding up until zone 14; it used to stop in zone 10.
- Twelve new layouts for the later zones, two unlocking in each of zones 6 to 10 and two more in zone 12: tight weaves between blocks and walls with coins showing the way through, waves of chargers, and runs that string jumps, ducks and lane changes together. Four of them need ducking; with ducking off there's still a new one in each of those zones. A boss that falls behind on spears throws only layouts that leave room for one, so a late fight still offers enough to drive it off.
- The easiest layouts turn up a third as often from zone 7, and the next easiest from zone 9, so the later zones are mostly the harder ones.
- From zone 8, the gap after a group of hazards sometimes holds one more obstacle on its own, to jump, duck or step round: one gap in five in zone 8, rising to one in two by zone 14. There's always time to step out of its lane, and clear road after it.
- Once you're running faster than 38 yards a second, bosses stand further up the road and the Horde leaders run further ahead, so a boss's throws and a leader's gifts land as long before they reach you as they did at 38.
- Silithus: at those speeds a sandstorm gust pulls the fog in less, so there's always more than a second of road in sight.

## 0.12.2 (2026-11-13)

0.12.1 was tagged but never released, so its changes are all here.

- Thousand Needles: the crosswind can be seen. Streaks blow across the road the way it's blowing, and a gauge under the tokens shows its direction and counts down to when it turns, saying "Turning!" in the last second. The drift itself is unchanged.
- Charging creatures are centred on their lane by how they look while running. Un'Goro's devilsaur ran a little to one side. Every charger was measured in game afterwards and all are centred.
- Winterspring: a backup yeti that isn't in Forever is no longer offered in the Options model picker.
- Horde capitals: Cairne, Thrall and Sylvanas only turn up in place of a boss. Bosses still come every 3 to 6 zones, and when one is due in Thunder Bluff, Orgrimmar or Undercity, that zone's leader comes instead (bosses due there used to wait for the next zone with a boss). They arrive with a "Here to help" banner, run ahead for the rest of the zone, and a green bar at the top shows who it is, what they throw, how many gifts you've caught of those thrown and how long until they leave. They shout encouragement as they go, and cheer when you catch a gift.
- Wind Rider: you sit on the wyvern's back facing up the road. You used to stay apart from it, facing the camera, and the wyvern could show below the view.
- Combos: a timer bar under the combo shows how long you have before it starts to run down, which is now five seconds, not six.
- Pits differ by zone: fire in Burning Steppes, Ironforge and Orgrimmar, water in Ashenvale, Westfall, Moonglade, Stormwind and Darnassus, ice in Winterspring, tar in Un'Goro, slime in Undercity, a silithid burrow in Silithus and a rocky chasm elsewhere, each with the zone's own ground at the bottom. Game over says what you fell into.
- Arnak Grimtotem, the Thousand Needles boss, never turned up: his model isn't in Forever. He now has backups, and a boss whose model doesn't load is swapped for its backup after 3 seconds, not 10.

## 0.12.0 (2026-11-12)

- Combos: jumps, ducks, ramps and Alliance knocks in a row build a combo. Every five raise what a move pays (x1.5, x2, up to x3). Thick Hide breaking ends it. If you go six seconds without a move while there's something to do, it starts to run down by two every two seconds. The score panel shows it, and game over shows your best.
- Pits: a new hazard from zone 2. A pit runs right across the road, two or three tiles long, with fire at the bottom and a wooden ramp at its edge in one or two lanes. Get to a ramp and it throws you over, through a line of coins; any other lane drops you in. Green arrows run up each ramp.
- Zone twists: every zone but Mulgore now has a rule of its own, named on the zone banner.
  - The Barrens: stampede country. Charging creatures turn up a zone sooner and more often, sometimes two abreast.
  - Ashenvale: a trail of wisps shows one safe way through each group of hazards. They're worth a point each.
  - Burning Steppes: lava vents on a glowing patch between hazards. Keep out of their lane.
  - Silithus: sandstorm gusts that hide the road ahead for a few seconds.
  - Un'Goro Crater: power-ups turn up about twice as often.
  - Thousand Needles: a crosswind that drifts you sideways in the air.
  - Winterspring: an icy road, where lane changes slide. Hazards are spaced further apart to allow for it.
  - Westfall: Defias loot. More coin lines, and some coins are gems.
  - Moonglade: jumps float higher and longer by moonlight. Hazards are spaced further apart to allow for it.
  - Stormwind: crowded streets, with far more Alliance joggers to knock over.
  - Darnassus: you're given Thick Hide on the way in.
  - Ironforge: steam vents between hazards. Keep out of the steam.
  - Thunder Bluff, Orgrimmar and Undercity: Cairne, Thrall or Sylvanas runs ahead of you beside the road and throws gifts back into your lanes, with a green mark where each will land: coins, and Stampede, Gold Rush or Thick Hide.

## 0.11.1 (2026-11-11)

- Hazard markers: an Options setting (or `/schmoove markers`), off by default, that puts a coloured mark on the road under each hazard: amber to jump, blue to duck, red to keep clear.
- Charging creatures and bosses stand in the middle of their lane. Some, in Un'Goro, Ashenvale and the Barrens, ran off to one side.
- Game over now names what charged you in every zone, such as "Charged by a City guard", using the model that was on screen. The eight newer zones used to say "a beast".
- A run that has just crashed is saved if you close the window or enter combat in the moment before the game-over screen. It used to pause, and Restart or Quit then lost the score.
- `/schmoove zones` and `/schmoove speed` with a missing or wrong number now leave the setting alone and list the choices, instead of putting it back to Normal.
- The first hazards after a zone change use the new zone's models, not the old zone's.
- Guild board: a character's own best is shared even when your other characters hold all ten personal places.
- Guild board: a score waiting to be sent is dropped if you leave the guild, instead of being retried for the rest of the session.
- Alliance joggers no longer jog in a lane a charging creature is coming down.
- The camera follows lane changes and flights at the same pace at any frame rate.
- Less memory churn while running.

## 0.11.0 (2026-11-09)

- Options: a settings screen in the game window, opened from the start and pause screens, the minimap menu or `/schmoove options`. It covers sound, ducking, zone length, starting speed, window size and the resume countdown. Opening it mid-run pauses the run.
- Starting speed: start slow (8 yd/s, score x0.75), normal (11) or fast (14, score x1.25). Choose it on the start screen, in Options, in the minimap menu or with `/schmoove speed 8`, `11` or `14`. The game-over total shows the multiplier.
- Easier to see: swap any hazard, charger, coin or gem that's hard to see in a zone for another, in Options, with a turning preview. Brighter extras include powder kegs, a barricade, red and blue jewels and a large gold pile. "Reset to Default" puts a zone's usual models back.
- Resuming a paused run counts down 3, 2, 1 first, so nothing hits you straight away. It can be turned off in Options.
- A new run's camera starts in place, instead of drifting down from the last run's Wind Rider flight.
- Fixed the camera staying in its boss-fight view, with the fog drawn back, for the rest of a run if a boss's model couldn't load.

## 0.10.0 (2026-11-08)

- Bosses: every few zones a boss blocks the road and throws hazards into your lanes, with a red mark where each will land. Grab the spears that turn up to throw them at it: enough hits drive it off for +500 (and +50 a spear), or survive 25 seconds until it gives up for +150. The first comes in zone 3 to 6 and the next 3 to 6 zones after each fight. Spears needed start at 3 and rise by one every 2 zones. The zone clock stops while a boss is out.
- Twelve bosses, one for each zone outside the Horde capitals: Verog the Dervish, Arnak Grimtotem, Ursangous, Volchan, Krellack, King Mosh, Rak'shiri, Edwin VanCleef, Omen, Highlord Bolvar Fordragon, Tyrande Whisperwind and King Magni Bronzebeard.
- Game over shows bosses driven off and outlasted, with their points.
- In a boss fight the camera drops a little, levels out and widens so you can see the boss up the road, under the boss bar, and the fog draws back from it. Before, bosses stood above the top of the view, and Volchan, the Burning Steppes fire elemental, was lost in the fog as well.
- Roadside scenery no longer reaches onto the road: big pieces, such as the trees in Un'Goro Crater, stand further out so it's clear where you can run.
- The pause button in the title bar now says "Pause" (or "Resume"), sits at the left end away from the size and close buttons, and is greyed out outside a run.
- The HUD keeps the road clear: run time, zone, speed and the next-zone bar moved into the score panel, and the top middle now holds only banners (zone, boss) and the boss bar during a fight.

## 0.9.1 (2026-11-07)

- Fixed the runner staying giant after a Wind Rider flight, for the rest of the session.
- The runner now loads its Classic look straight away, without the "3 model(s) didn't load" message.

## 0.9.0 (2026-11-06)

- Eight new zones: Westfall, Moonglade, and the capitals Stormwind City, Darnassus, Ironforge, Thunder Bluff, Orgrimmar and Undercity. Each has its own ground, sky, scenery, hazards and charging creature. Runs still start in Mulgore.
- Famous Horde joggers: Thrall, Cairne Bloodhoof, Vol'jin, Sylvanas, Varimathras, Eitrigg, Magatha, Hamuul, Drek'Thar and Saurfang now and then jog by the road. Your Tauren greets each in their own words, and they answer back.
- The game-over guild badge only shows when the run is your character's new best, with the place it now holds. Before, every run showed where its score would rank, so a short run could read "#3 in guild" while you held #1.
- Fixed a female troll jogger appearance that isn't in Forever ("didn't load" message).
- Alliance joggers on the track: run into them to knock them flying, for +5 points and a one-liner. They never end your run, and they never jog through a hazard. Game over shows your knocks next to jumps and ducks.

## 0.8.2 (2026-11-06)

- Fixed characters with a surname, such as "Ants Man", being saved as just "Ants". Your own guild messages came back under the full name, so you showed up twice on the guild board, and the game-over guild rank counted you against yourself. Runs and board entries saved under the first name move to the full name the first time you log in.

## 0.8.1 (2026-11-06)

- Winterspring's charging yeti now uses Classic yeti models. The old one isn't in Forever, so it was swapped for a backup with a "didn't load" message.
- Fewer Tauren joggers: about one in six, down from one in three.

## 0.8.0 (2026-11-06)

- Jump and duck points: +2 for every obstacle you jump over and +3 for every bar you duck under, when it's in your path. Shown on the game-over screen as "Jumps and ducks".
- Right-click the minimap button for a menu:
  - **Start a run**: opens the game straight into a run, or brings back a paused one.
  - Zone length, window size, ducking and sound.
- `/schmoove start` does the same quick launch.

## 0.7.2 (2026-11-06)

- Fixed invisible hazards, coins and scenery introduced in 0.7.1: models waited for a "geometry ready" signal that Forever never sends for props, so they stayed hidden (while hazards could still hit you) and were then reported as failed. Models now show as soon as they load; that signal only causes a 1-second wait.
- The runner's usual appearances load again instead of falling back to the Orgrimmar Brave.
- A model that fails to load is reported once, not once per copy.

## 0.7.1 (2026-11-06)

- Fixed the runner (and joggers) sometimes showing tiny, seen by a player on a first run:
  - Models are measured only once their geometry has loaded.
  - Characters are measured by their own size, not the extra room the game reserves for animations.
  - A character's size is kept within sensible limits.
- Models get 10 seconds to stream in before a backup is used (was 3).
- Settings changed during a run (`/schmoove duck`, `/schmoove zones`) now wait for the next run, as the messages say.
- Guild board: each character shares only its own best, not the account's.
- The window refits if your screen resolution or UI scale changes.
- Less memory churn while running.

## 0.7.0 (2026-11-06)

- New multi-lane hazards:
  - Logs to jump across the whole road.
  - Two-lane walls with a jump in the third lane.
  - Full-width bars to duck under.
  - Two-lane underpasses.
  - Hurdle runs.
- Hazards side by side are drawn as one barrier, so it's clear they block those lanes together.
- With ducking turned off, the full-width duck patterns never appear.

## 0.6.x

- Classic WoW look: dialog-box frames, tooltip-edged HUD, red panel buttons, the round close button and real chat bubbles.
- Passing a fellow Tauren is a two-way exchange: you compliment them, they answer.
- New lines for overtaking orcs and trolls.
- High bars stand on posts.
- Hazards are measured and centred properly and made smaller, so they no longer hide the road or spill across lanes.

## 0.5.0

- Orc, Troll and Tauren joggers along the roadside, and a speech bubble when you pass them.

## 0.4.0

- Zones last 25 seconds by default, with a choice of 15, 25, 35 or 45 on the start screen or with `/schmoove zones`.
- A calmer, paler road in Mulgore.

## 0.3.0

- Camera re-aimed, wider road, lighter centre tracker, bigger coins.

## 0.2.0

- Smaller coins, camera further back, four window sizes, lane markings, cleaner ground.

## 0.1.0

- First release: the run, eight zones, five power-ups, personal and guild scores.
