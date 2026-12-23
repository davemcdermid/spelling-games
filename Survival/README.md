# Spell to Survive

Open the app on an Apple silicon Mac and press Return. Survive as long as possible. Follow the main road past the fountains and traffic lights to the northern lighthouse. The southern road ends at a fishing pier. Look for fruit stalls between the village cottages on both sides of the island. The camera pulls in near obstacles and temporarily switches to first person in tight spaces. The radar rotates with you. Red dots show nearby zombies.

Each run generates a new island, roughly three times the previous area. The main road, lighthouse and pier stay aligned to help you navigate. Side streets, villages, the city skyline, forests, beaches and mystery box locations vary. Enter buildings beneath striped awnings. Follow the green arrows to the stairs on the right. At the top of each flight, walk around the stairwell to the next flight. Zombies can climb stairs too.

Each run starts with one zombie. The next one can appear after 12 seconds. The interval halves every minute of active play down to 0.85 seconds. Zombies also gradually move faster and the crowd limit grows to 45. Pausing, spelling and shopping freeze the difficulty timer.

- Use ↑ and ↓ to move forward and backward, ← and → to step sideways, and Q and E to turn. You can also swipe horizontally with two fingers on the trackpad.
- Press J or click Jump to jump. You can leap over the low rooftop walls.
- Tab cycles through unlocked weapons. Shift-Tab cycles backwards. Keys 2–8 equip an unlocked weapon directly using the numbers in Ammo & Weapons. Switching keeps the shared ammo and remaining firing cooldown.
- Press F to toggle the scope (4× on the sniper rifle, 2× on other guns). Turn to line up the crosshair. The red sight dot grows when a zombie is on target. Turn to aim left and right. The game adjusts for height and distance. The scope slows turning for precision and only hits targets under the crosshair.
- Hold Space to shoot. A red health bar marks your target and amber bars show other injured zombies. Each zombie starts with 10 HP. The pistol deals 1 damage per shot, the carbine deals 3 and the blaster deals 5 to each of up to three distinct targets. A narrow aiming margin helps with unscoped shots. The shotgun has a wider spread. Turn to face nearby zombies before firing. Shots use one round, even if they miss.
- Press T to freeze time and practise spelling. Listen, type and press Return. Space repeats the word, its example sentence and the word again and 1 shows it. A correct first attempt earns 3, 5 or 8 coins by difficulty. After a wrong answer, solving that word earns 1 coin, however many retries you need. Esc resumes survival.
- Press B for shops. Switch with the arrow keys and press the number beside an item to buy or equip it. Each health purchase costs 5 coins and restores 10 HP, capped at 50. At full health you pay nothing. All weapons share ammunition. The carbine fires faster and the blaster hits up to three targets.
- Esc pauses or resumes. Command-Q quits.

A new profile starts with a pistol and 20 rounds. Coins, remaining ammunition, unlocked gear and equipped items persist in macOS user defaults. Each run starts at 5/50 HP. The bottom-right heart and bar show your remaining health. Each hit costs 3 HP. If you run out of ammo, earn coins with T and buy more in the Ammo & Weapons menu.

Correct spellings play a rising chime. Incorrect spellings play two soft descending notes. Both cues work in practice and mystery boxes.

## Spelling progress

Press P from the title screen, during play, while paused or after game over. The game pauses for review. Use ↑ and ↓ to filter, ← and → to change pages, and type part of a word to search. Backspace removes a letter. Press Return to save a CSV of all words or Esc to go back.

Each correct answer in practice or a mystery box adds one completion. Seeing the written answer through a hint, an automatic reveal after an error or an audio fallback makes it a completion with a hint. Replaying speech alone does not. Every wrong submission is counted separately. Skipping a word adds no attempt.

History starts with this update and is shared by players on this Mac account. It is stored locally by word across games and rebuilds. The CSV includes the most recent submission time in UTC and retains previously attempted words removed from the word list.

## Mystery boxes and weapons

Look for purple and gold boxes across the island. Nearby boxes show up as gold question marks on the radar. Walk close and press X to pause and open one. Space replays the word, example sentence and word again. Type your answer and press Return. There are no hints or retries. A wrong answer or Esc uses up that box for this run. The 16 boxes reset on the next run unless your collection is complete.

A correct answer unlocks and equips a random weapon you do not own. Weapons stay unlocked between runs. Coins can only buy ammo, health or skins.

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

Ocean is free. Ember and Orchid cost 10 coins each. Moon Rabbit costs 25, Neon Pilot costs 40, Sun King costs 60 and Star Dragon costs 90. Skins are cosmetic, stay unlocked and can be equipped again for free.

## Build

Run `sh Survival/build.sh` from the project root with Swift command line tools installed. To select a different word list run `sh Survival/build.sh "/path/to/words.csv"`. The existing spellings.awk validates and embeds the list. Use the header `word,grade,phrase`. Each example should contain its target word and fit on one line without commas, double quotes or backslashes. Older two-column lists still work with word-only speech. Use unique words of 2–14 English letters, and grades easy, medium or hard. Include at least two easy, two medium and one hard word. Rebuild after changes.

The build runs gameplay tests. Run `"./Spell to Survive.app/Contents/MacOS/Survival" --smoke` in a graphical session to check Metal rendering. The Metal shader compiles at launch.
