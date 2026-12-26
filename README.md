# Spelling games for Mac and iPad

Both games use spoken prompts and include **English Year 4**, **English Year 5** and **Spanish Year 7** word lists. Choose Fox Quest for a five-word round or Spell to Survive for an open-ended survival challenge.

## [Fox Quest](Fox%20Quest/)

Help a fox cross a bridge to a treasure chest. Each correct spelling takes the fox one step closer. Finish five words to open the chest and choose your next challenge.

- **Tiles** gives you scrambled letter blocks to put in order.
- **Memory** asks you to listen and type the word from memory for more points.

Build a streak for bonus points, level up and spend points in the skin shop to change your fox’s appearance.

![Fox Quest in Tiles mode with the fox facing a treasure chest across a gap and scrambled letters below](docs/screenshots/fox-quest.png)

## [Spell to Survive](Survival/)

Explore a new island each run while a growing crowd of zombies hunts you. Search buildings for mystery boxes, ride zip lines between rooftops and see how long you can survive.

When supplies run low, press **T** on Mac or tap **Spell** on iPad. Time stops while you listen and type. Correct answers earn coins for ammunition, weapons and healing supplies. Open the shops with **B** on Mac or **Shops** on iPad.

![Spell to Survive opening screen with the English Y5 word list, settings and controls](docs/screenshots/spell-to-survive.png)

See the [game guide](Survival/README.md) for controls, difficulty settings, spelling progress and island landmarks.

## Build and play

Use Xcode on a Mac. Run the following commands from the repository root.

### Mac

For Fox Quest, run

```sh
sh "Fox Quest/build.sh"
open "Fox Quest/Fox Quest.app"
```

For Spell to Survive, use an Apple silicon Mac. The build script builds and tests the Mac app first, then builds a signed iPad release. The iPad step requires iOS platform support and signing configured in Xcode. If only that step fails, you can still open the Mac app.

```sh
sh Survival/build.sh
open "Spell to Survive.app"
```

### iPad

Open `Fox Quest/Fox Quest.xcodeproj` or `Survival/Spell to Survive.xcodeproj` in Xcode. Select an iPad simulator and press **Run**. To play on a connected iPad, select your team under **Signing & Capabilities** and choose the device as the run destination.

## Licence

[MIT](LICENSE)
