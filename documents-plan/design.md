Harbor Design and UX/UI Plan
A cleaner harbor and a minimal, contextual UI that works on phones, tablets, and PC.
1. What the Current Build Shows
From the latest screenshot, the harbor already has a strong brick look. The problems are clutter and clarity:
• Too many floating labels at once: "Unclaimed Harbor," "Fish Market," "Boat Berth," and red "Sharks! Need a boat!" signs all compete for attention, and the far ones are unreadable.
• Repeated warnings: several identical shark signs along the dock edges.
• A very long, flat walkway: players run a long way with nothing guiding them to their plot or the shop.
• Danger is only told in text, not shown in the world.
The fix is one rule: show only what the player needs right now, and show it in the world before putting it on the screen.
2. Design Principles
1.  Three layers of UI. Always-on (very small), contextual (appears when relevant), on-demand (opened by the player).
2.  World first. Use color, shapes, glow, and arrows in the world before adding text or popups.
3.  One thing at a time. One toast, one prompt, one menu. Never stack.
4.  Thumb-friendly. Big buttons in the thumb zones, nothing important in the corners the phone covers.
5.  Never block the center. Menus slide in from the side so the player still sees the harbor.
6.  Quiet by default. Tutorial hints show once, then never again unless the player asks.
3. UI Layers
Layer
What it holds
When it shows
Always-on HUD
Money (and Pearls once unlocked), bag/boat fill bar, one action button, one menu button
Always, kept very small
Contextual
Interaction prompts, catch toast, net-ready badge, shark warning, next-goal line, reel bar
Only when the trigger happens, then fades
On-demand menus
Shop, Bag, Fish Index, Quests, Crew, Settings
Only when the player opens them
If an element does not fit one of these rows, it probably should not be on screen.
4. Screen Layout
Phone (landscape)
+------------------------------------------------------+
| [Roblox menu]      $ 12,450   Pearl 3        [Menu]  |   <- top: small money bar, one menu button
|                                                      |
|                                       (toast area)   |   <- short messages, auto-fade
|                                                      |
|                                                      |
|   (move stick)                                       |
|      ( o )                 [Reel bar, when fishing]  |
|                                    [ ACTION ] (jump) |   <- one action button, above jump
|  Bag 12/20 ====                     Next: Rowboat... |   <- small bag bar, collapsed goal line
+------------------------------------------------------+
Tablet
• Same layout with about 1.25x button sizes and wider side panels.
• Menus open as a right-side panel, about 35 percent of the screen width.
PC
• Same HUD, with key hints on prompts (E to interact) and hotkeys for the menus.
Safe areas
• Keep the top-left clear for Roblox's own buttons.
• Respect device safe insets (notches, rounded corners) with ScreenInsets = DeviceSafeInsets.
• Do not place a custom button over Roblox's jump button. Put the action button above or beside it.
5. Controls
One context-aware action button
One large button changes its label by situation, so the screen never fills with buttons.
Situation
Button shows
Near water, rod in hand
Cast
Fish biting
Reel
Near the market with fish
Sell
Near a full net
Haul
Near own boat berth, boat owned
Board
In the boat
Sail / Return Home
Nothing to do
Hidden
Fishing flow
1.  Cast: tap Action. A rod swing and a small bobber show in the world.
2.  Waiting: nothing on screen except a faint bobber indicator.
3.  Bite: a "!" above the bobber, a short vibration, and the reel bar slides up at the bottom center.
4.  Reel: a simple tap-and-hold bar, big enough for a thumb.
5.  Catch: a small toast shows the fish name, size, and mutation. Rare catches get a bigger moment.
Boats
• Default: a "Sail to Coral Bay" button, so the boat auto-travels and the player just rides.
• Optional: manual steering with a simple left and right control, switched in Settings.
• A Return Home button is always visible while on the island.
Auto-fishing
• A small toggle near the action button, with a tiny status icon when running.
• No popups while it runs. Only a small badge appears when storage is full.
Input support
• Touch: tap, large targets, no tiny close buttons.
• PC: E to interact, number keys or hotkeys for menus.
• Controller: A to interact, a simple radial or D-pad menu.
6. Contextual Rules (What Appears and When)
Trigger
What shows
Goes away when
Walk near an interactable (market, shop, berth)
A small prompt with an icon and verb
Player walks away
Bag nearly full
The bag bar pulses once
Player sells
Bag full
The action button switches to Sell hint, no popup
Player sells
Net ready
A badge above the net and a dot on the HUD
Player hauls
Approaching shark water without a boat
One short warning, then a visible fin in the water
Player steps back
First death by shark
A friendly popup with a Boat Shop button
Player closes it, shown once
Next upgrade affordable
The goal line glows once
Player buys or dismisses
New feature unlocked
A small badge on the Menu button
Player opens that menu
Notification limits:
• Show one toast at a time, queued, each 2 to 3 seconds.
• Merge repeats ("Sold 5 fish" instead of five toasts).
• Rare catches may interrupt the queue.
• Full-screen popups only for purchase confirmations and big rewards.
• Every tutorial hint shows once, with a way to reopen it from Settings.
7. World Labels (Fixing the Clutter)
• Set a max distance on every billboard label (for example 20 to 30 studs), so far labels disappear.
• Show icons instead of text at medium distance, and full text only up close.
• Show one prominent label at a time near the player.
• Use consistent size and style per label type, with color coding: blue for plots, red for danger, green for shops.
• Unclaimed plots: show a glowing Claim pad on the ground instead of a large sign. Once claimed, replace it with a small owner name tag.
• Other players' plots: show only the owner name tag when close, and hide the rest.
• Boat berth: show the marker only to the owner, as a floating ring on the water, not a text label for everyone.
• Shark warning: replace the repeated red signs with one sign per dock edge, and show danger with the water itself (see section 8).
8. Harbor Layout Improvements
Layout
          [ Harbor Shop ]  <- landmark: tall sign, colorful roof, beacon
                |
  plots  ---- main walkway ----  plots   ~~ shark water ~~  [ Coral Bay ]
                |
         [ Spawn Plaza ]  <- wide start area with a map board
• Spawn plaza: a wide, open start area with a simple map board, instead of dropping players onto a long strip.
• Shorter walks: add a Go to My Plot button in the menu, and a faint guide line from the walkway to the player's plot.
• Own-plot highlight: a soft glow and arrow, visible only to the owner. Plots also show numbers so friends can find each other.
• Landmarks: a tall harbor shop with a beacon, a lighthouse near Coral Bay, and a visible island silhouette on the right, so players always know where things are.
• Rest points: benches, lamps, and small decorations along the walkway to break up the long straight line.
Showing danger in the world
• Shark water looks different: darker water with a foam line at the safe edge, so the boundary is clear without text.
• Visible fin circling in the shark water.
• Dock edge railings with a gap only at the boat berth.
• One warning sign per dock edge, instead of many.
Plot visuals
• Upgrades change the look: wood dock, then stone, then golden, so progress is visible.
• Market stall icon above each stall, only when the player is near.
• Consistent module sizes so pieces snap together and the harbor stays tidy.
9. Menus (On-Demand Screens)
Opening and closing
• One Menu button opens a small icon dock with Shop, Bag, Index, Quests, Crew, and Settings.
• Each menu opens as a side panel, so the harbor stays visible.
• A large X and tapping outside both close it.
• Opening a menu fades the HUD down so nothing overlaps.
Shop
• Tabs: Rods, Boats, Nets, Upgrades.
• One scrolling list with a big item card. Select an item to see stats and the price.
• Locked items show exactly what is missing ("Needs 3 Pearls and 10 Index entries"), not just a lock icon.
• One large Buy button, with a confirm only for expensive items.
Bag
• Grid of fish, sorted by value, with Sell All and Sell Held at the bottom.
• Rarity colors and mutation icons on each fish.
Fish Index
• Grid view with rarity colors. Unknown fish appear as silhouettes.
• Tap a fish for details. Completed rows show their reward and a Claim button.
Next-goal tracker
• A single small line, such as "Next: Rowboat, $600 + 1 Pearl."
• Tap to expand details or hide it. It is hidden by default after the player has seen it a few times.
10. Mobile and Tablet Rules
• Touch targets: at least 48 by 48 pixels, and larger for the action button.
• Text size: body at least 16 px, labels at least 14 px, with a bold chunky font.
• Scaling: use UIScale or scale-based sizes and UISizeConstraint so layouts adapt from small phones to tablets.
• Corners: keep the top-left clear for Roblox's own menu.
• Thumb zones: frequent actions on the lower right, movement on the lower left, and rarely used buttons at the top.
• Orientation: design for landscape first, and test portrait on tablets.
• Performance: reuse list items instead of creating new ones, update the money counter about 10 times a second, and avoid constant tweens on many elements.
• Test devices: a small phone, a mid-range Android, and an iPad.
11. Visual Style for UI
• Rounded rectangles with a corner radius around 12 to 16 px.
• A thick dark outline with a bright fill, and a small glossy highlight on buttons.
• Bold cartoon font (Fredoka One, Luckiest Guy, or Bangers).
• Rarity colors from the design plan on every item.
• Icon-first buttons with a short label, so they stay small and readable.
• A bounce animation on press, short and quiet, so it never delays input.
12. Implementation Notes
• ScreenGui layers with clear DisplayOrder: HUD, Prompts, Toasts, Menus, Overlays.
• One UIState module that decides what is visible: for example, hide the HUD while a menu is open, show only the reel bar while fishing, and hide labels during cutscenes.
• Toast queue module: one message at a time, with merging of repeats.
• Custom proximity prompts in the chunky style, with a short range, instead of default prompts.
• Billboard labels use MaxDistance and are built from reusable templates.
• UI library: regular Instances for the MVP HUD, and Vide or React-Lua once the menus grow, as discussed earlier.
• Server-authoritative: the UI only displays state. The server decides prices, ownership, and catches.
13. Test Checklist
• ☐ No more than one toast and one prompt visible at the same time
• ☐ Every label disappears when the player is far away
• ☐ Action button never overlaps the jump button
• ☐ All buttons are at least 48 px and usable with thumbs on a small phone
• ☐ Menus open as side panels and close with X or a tap outside
• ☐ HUD fades while a menu is open
• ☐ First-time hints appear once and can be reopened from Settings
• ☐ Shark danger is visible in the water without reading text
• ☐ Tested on small phone, tablet, and PC
• ☐ No dropped frames while many fish, toasts, and labels are active
14. Build Order
1.  Strip the HUD to money, bag bar, action button, and menu button.
2.  Build the context-aware action button and the proximity prompt style.
3.  Add the toast queue.
4.  Apply max distance and the icon-or-text rule to every world label.
5.  Replace the repeated shark signs with the water tint, the fin, and one sign per edge.
6.  Add the spawn plaza, own-plot highlight, and Go to My Plot.
7.  Build the Shop, Bag, and Fish Index as side panels.
8.  Add the next-goal line and the unlock badges.
9.  Test on small phones and tablets, and adjust sizes.
10.  Run a clutter pass before launch to remove anything not needed.

15. MagicaVoxel Stepped Pixel UI, Mobile Helm, Natural Waves & NPC Dialogue
• PixelChrome Standard (`ChunkyUI.applyPixelChrome`): 2-step stair-stepped corners (`p = 2px`/`3px`) on Modals, Cards, Nav Tabs, Buttons (`2px` top highlight / `3px` bottom shadow lip, inverting on press), HUD Glass Pills, Bottom Dock Tiles, Search Bars & Hotbar Tray; 1-step compact pixel notches on dense grid tiles, Hotbar Slots, Badges, Keycaps, Progress Tracks, Toggle Switches & Eye toggle; `Enum.LineJoinMode.Miter` throughout.
• Mobile Boat Steering: Continuous multi-turn circular helm (`±540°`) + progressive hold-to-turn sensitivity (`MobileSteerSens`), `±6°` center detent click, turn-intensity ring glow, rudder degree readout, `SENS` quick chip & 3D `SolarSurgeBolt` boost gauge.
• Natural World-Space Waves & Buoyancy: World-space travelling swell grid (`DioramaMotionController`) + 3-point Bow/Stern/Beam wave buoyancy with organic cross-swell & calm Harbor masking (`BoatMotionController`).
• Paginated NPC Dialogue (`NpcDialogueController`): Wood-and-Brass stepped pixel card with live 3D NPC portrait, sentence-aware `paginateDialogue` + `NEXT ▶` / `◀` / `DONE` buttons, and one-tap `📍 TRACK` waypoint button.