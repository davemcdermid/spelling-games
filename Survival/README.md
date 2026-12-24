# Spell to Survive

Open the app on an Apple silicon Mac and press Return. Survive as long as possible. Follow the main road past the fountains and traffic lights to the northern lighthouse. The southern road ends at a fishing pier. Look for fruit stalls between the village cottages on both sides of the island. The camera pulls in near obstacles and temporarily switches to first person in tight spaces. The radar rotates with you. Red dots show nearby zombies.

Each run starts at sunrise. A full day and night lasts 5 minutes of active play, with sunset at 2:30. Windows light up at dusk and your headtorch comes on automatically. Aim with the scope to direct the beam.

Look for mint exclamation marks and walk up to a guide for a tip. Mia waits near the start, Zoe in the northern city and Finn by the fishing pier. Find Kai at the western market and Ivy at the eastern market.

Each run generates a new island, roughly three times the previous area. The main road, lighthouse and pier stay aligned to help you navigate. Side streets, villages, the city skyline, forests, beaches and mystery box locations vary. Enter buildings beneath striped awnings. Follow the green arrows to the stairs on the right. At the top of each flight, walk around the stairwell to the next flight. Zombies can follow you up stairs or climb exterior walls to reach the roof.

Look for carved stone owls, crystal clusters, swords in boulders and walk-through arches among the birches, pines and tall broadleaf trees. These landmarks are decorative. The plaza fountains and traffic lights pause while you spell or shop.

Your pace follows a minute of movement. You accelerate from walking to running over four seconds. At 30 seconds you slow back to a walk over four seconds. At 60 seconds the cycle repeats. Standing still pauses the timer. Starting again from rest builds speed gradually.

Gold platforms on the back corners of city roofs mark zip lines across the main road. Stand on the higher platform and press **Z** or tap **Ride zip line** to ride downhill. Jump over a roof railing to leave the building. A parachute opens automatically when you start falling from height. Steer with the movement controls until you land.

## iPad

Open `Survival/Spell to Survive.xcodeproj` in Xcode with iOS platform support. Choose an iPad simulator and press Run. For a physical iPad, choose your team under Signing & Capabilities, select the connected iPad and press Run. The iPad target uses the same Metal renderer, gameplay and CSV files as the Mac. The leaderboard and spelling progress stay local to each device.

Play in landscape. Move with the lower-left stick and drag the view to turn. Tap Scope for vertical aiming and Level aim to centre it. Hold Fire to shoot. Tap your current weapon to cycle unlocked guns. Spell and Shops pause play. Tap the list name on the title or pause screen to switch languages. The spelling keyboard includes Spanish accents. Tap Spelling progress to review results or share the CSV.

## Mac gameplay

Each run starts with one zombie. The next one can appear after 12 seconds. The interval halves every minute of active play down to 0.85 seconds. Zombies also gradually move faster and the crowd limit grows to 50. Pausing, spelling and shopping freeze the difficulty timer.

- Use ↑ and ↓ to move forward and backward, ← and → to step sideways, and Q and E to turn. Move the mouse or slide one finger on the trackpad to turn. The pointer hides during play and returns in menus or when you press Esc to pause. Choose Resume to continue or Restart to begin a fresh run on a new island.
- Press J or left-click during play to jump. You can leap over the low rooftop walls.
- Tab cycles through unlocked weapons. Shift-Tab cycles backwards. Keys 2–8 equip an unlocked weapon directly using the numbers in Ammo & Weapons. Switching keeps the shared ammo and remaining firing cooldown.
- Hold F to use the scope (4× on the sniper rifle, 2× on other guns). In the scope, move the mouse or slide one finger in any direction or use W/S to aim up/down and Q/E to turn. R levels the scope. Release F to leave the scope and reset its tilt. The red sight dot grows when a zombie is on target. The scope slows turning for precision and only hits targets under the crosshair.
- Hold Space to shoot. A red health bar marks your target and amber bars show other injured zombies. Each zombie starts with 10 HP. The pistol deals 1 damage per shot, the carbine deals 3 and the blaster deals 5 to each of up to three distinct targets. A narrow aiming margin helps with unscoped shots. The shotgun has a wider spread. Turn to face nearby zombies before firing. Shots use one round, even if they miss.
- Press T to freeze time and practise spelling. Listen, type and press Return. Space replays the prompt and 1 shows the spelling. Press → to skip to a different word. Skipping earns no coins and adds no attempt. Earlier submissions still count. Mystery boxes cannot be skipped. A correct first attempt earns 3, 5 or 8 coins by difficulty. After a wrong answer, solving that word earns 1 coin, however many retries you need. Esc resumes survival.
- Press B for shops. Switch with the arrow keys and press the number beside an item to buy or equip it. Each health purchase costs 5 coins and restores 10 HP, capped at 50. At full health you pay nothing. All weapons share ammunition. The carbine fires faster and the blaster hits up to three targets.
- Esc pauses or resumes. Command-Q quits.

Each round starts with a pistol, 5 rounds of ammunition, 5/50 HP, the default skin and no coins. Spelling history and the five longest survival times are saved locally. Only active play counts towards your time. The bottom-right heart and bar show your remaining health. Each hit costs 3 HP. If you run out of ammo, earn coins with T and buy more in the Ammo & Weapons menu.

Correct spellings play a rising chime. Incorrect spellings play two soft descending notes. Both cues work in practice and mystery boxes.

## Word lists

Open **Word List** in the Mac menu bar, or press **L** on the title, pause or game over screen. The game remembers the last selection and starts with English Y5. Finish or leave an active spelling before switching. The same selection applies to practice and mystery boxes. Inventory and coins are shared across lists.

- **English Y4** uses the 108 words in `EnglishY4.csv`, each with a difficulty rating and example sentence.
- **English Y5** has 104 spellings rated easy, medium or hard, each with a short example sentence.
- **Spanish Y7** uses 120 beginner words. Read the English clue, listen to the Spanish word and sentence, then type the Spanish word. Press Space to hear it again. If the Mac has no Spanish voice, use the English clue to translate the word.

Accents count. Press Tab after a vowel or N to change the last letter. For example, type A, N, Tab, O, S to enter *años*. Tab cycles through u, ú and ü. In progress search, plain letters also match accented letters.

## Spelling progress

Press P from the title screen, during play, while paused or after game over. The game pauses for review. Use ↑ and ↓ to filter, ← and → to change pages, and type part of a word to search. Backspace removes a letter. Press Return to save a CSV of all words or Esc to go back.

Each correct answer in practice or a mystery box adds one completion. Seeing the written answer through a hint, an automatic reveal after an error or an audio fallback makes it a completion with a hint. Replaying speech alone does not. Every wrong submission is counted separately. Skipping a word adds no attempt.

Each list has separate history and CSV exports, shared by players on this Mac account. Existing English progress stays with English Y5. It is stored locally by word across games and rebuilds. The CSV includes the most recent submission time in UTC and retains previously attempted words removed from the word list.

## Mystery boxes and weapons

Look for purple and gold boxes across the island. Nearby boxes show up as gold question marks on the radar. Walk close and press X to pause and open one. Space replays the word, example sentence and word again. Type your answer and press Return. There are no hints or retries. A wrong answer or Esc uses up that box for this run. A parachute brings one new box every 30 seconds of active play, starting at 0:30. Wait eight seconds for it to land. Unopened boxes stay until the run ends or all weapons are unlocked.

A correct answer unlocks and equips a random weapon you do not own. Weapons reset at the start of each round. Coins can only buy ammo, health or skins.

Press B and use the arrows to select Ammo & Weapons. Press 1 for 20 shared rounds at 4 coins. Use keys 2–8 to equip unlocked weapons for free.

| Key | Gun | Damage per target | Max targets | Range |
| --- | --- | ---: | ---: | ---: |
| 2 | Pistol | 1 | 1 | 32 |
| 3 | Carbine | 3 | 1 | 32 |
| 4 | Blaster | 5 | 3 | 32 |
| 5 | SMG | 2 | 1 | 21 |
| 6 | Shotgun | 7 | 4 | 10 |
| 7 | Sniper rifle | 10 | 1 | 55 |
| 8 | Arc cannon | 4 | 5 | 25 |

## Skin shop

Ocean is free. Ember and Orchid cost 10 coins each. Moon Rabbit costs 25, Neon Pilot costs 40, Sun King costs 60 and Star Dragon costs 90. Skins are cosmetic, stay unlocked for the current round and can be equipped again for free.

## Build

Run `sh Survival/build.sh` from the project root with Swift command line tools installed. To replace the English list at build time run `sh Survival/build.sh "/path/to/words.csv"`. The existing spellings.awk validates and embeds the list. Use the header `word,grade,phrase`. Each example should contain its target word and fit on one line without commas, double quotes or backslashes. Older two-column lists still work with word-only speech. Use unique words of 2–14 English letters, and grades easy, medium or hard. Include at least two easy, two medium and one hard word. Spanish Y7 is built from UTF-8 `Survival/SpanishY7.csv`, which adds a fourth column named `meaning` for the English clue. Rebuild after changes.

After the gameplay tests pass, the build copies the app to `/Applications/Spell to Survive.app` and keeps the project copy. Run `"./Spell to Survive.app/Contents/MacOS/Survival" --smoke` in a graphical session to check Metal rendering. The Metal shader compiles at launch.
