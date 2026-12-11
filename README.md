# RS Toolkit

RS Toolkit runs in the RuneScape development client and uses native RuneScape controls. It requires no extra plugin dependencies or permissions.

Enable **RS Toolkit** in the development client. Open **Plugins → RS Toolkit** and choose **Model Viewer**, **Font Viewer**, or **Audio Browser**. Each tool opens in its own movable window. You can use all three at once. Closing a tool and reopening it from the ribbon restores its window while the client keeps the interface loaded.

## View fonts

Choose **Font Viewer** from the RS Toolkit ribbon. This opens a separate window that reads font names and IDs from the active client; it does not use a saved catalog.

Search by exact ID or part of a name, then select a font in the scrollable list. Type your own preview text and press **Update sample** to see it in that font. The preview wraps words to fit its panel and breaks long unspaced strings such as the alphabet sample. Use the **Background** and **Font colour** swatches to change the preview colours; **Reset colours** restores both defaults. Some game fonts contain icons or special glyphs, so ordinary letters may appear blank. Close the window when finished; the ribbon button opens it again.

Scroll font results with the mouse wheel, the scrollbar arrows, or the thumb. Click the track above or below the thumb to page through the results.

In either viewer, click a swatch to open the colour editor. Move the red, green, and blue sliders or enter a six-digit hex colour such as `#1B1917`. Press **Apply** to use the colour. **Cancel** or the close button discards the edit.

## Find a model or animation

Choose an asset tab on the left and search by ID or name. The selected model appears in the center, with camera and rotation controls below it. On NPC, Models, and Locs, browse animations on the right above **Model information** and **World placement**. Each asset tab remembers its searches. Use the mouse wheel, scrollbar arrows, or thumb to scroll the current page. Clicking the track above or below the thumb moves one screenful. Use **Prev** and **Next** to change result pages.

On the **NPC** tab, choose **Default** to browse known animations from the selected NPC's base animation set. Selecting an NPC with a mapped idle starts that animation. Choose **All Seq** to try any Seq, or press **Clear animation** to return to the still pose. When the model is still, **Model information** shows its base animation set if it has one.

On **NPC** and **Models**, choose **Emotes** to preview available player emote animations, including emotes you have yet to unlock. Rows show the Seq ID and in-game emote name, such as `21982 Curtsy`. **Model information** shows the Seq config name. Search by ID, emote name, or config name. Emotes that share a Seq appear together in one row. Playback requires a compatible rig. Some emotes rely on props, effects, or a transformation in the game, while the viewer plays the body Seq.

The client API exposes the base set's name and ID. Model Viewer gets the member Seqs from a catalog generated from the RuneScape config cache. NPCs that share a BAS share its default list. The viewer checks each Seq ID against the active cache and skips missing animations. If a set supplies idle variants, the preview uses the first available one when the set has no available fixed idle.

To regenerate the catalog after a game update, run `python tools/exportNpcAnimationSets.py` from the plugin folder. The script uses the config cache in the default BETA plugin layout. If the live client has the update first, run `python tools/exportNpcAnimationSets.py --cache "C:\ProgramData\Jagex\RuneScape\js5-2.jcache"` with the live client's cache path. The default output is `src/model/catalog/npcAnimationSets.lua`. Use `--output` to write to another file. Reload the plugin to load the regenerated catalog.

On the **Models** tab, select a raw model from the left list and use **All Seq** to find and apply a Seq to it. **Clear animation** returns the model to its still pose. A raw model can be a chat head, body part, effect, or other single asset rather than a complete NPC. The API does not expose a model config lookup, so a listed asset may still appear blank if it is missing from the active cache.

On the **Locs** tab, search for scenery by Loc ID or config name. Results omit Locs with no direct model in any supported shape, such as invisible Locs and MultiLoc selectors without their own models. The list fills as the client checks Locs; a broad search may take a moment to finish. Select a Loc to preview its first shape with a model and play its default animation if it has one. Use the shape **Prev** and **Next** buttons below the list to see its other forms. Choose **Configured** to see the selected Loc's animations, or **All** to try a Seq from the full catalog. **Clear animation** stops playback while that Loc stays selected.

On the **Objs** tab, search for an item by Obj ID or config name. Select it to see its 3D model. **Obj information** shows the display name, ID, config name, membership, tradeability, stacking, and item values above **World placement**. Click the **Obj ID** or **Config name** field and press Ctrl+A, then Ctrl+C to copy it.

**Base value** is the item's configured coin value. **Shop sell est.** estimates what a general store pays for a tradeable item using 30% of its base value, rounded down. Individual shops can differ. **GE buy limit** is the configured four-hour limit. The native API does not expose a GE guide price or per-item weight for arbitrary Objs.

An Obj is an item definition, separate from a raw model asset; this preview shows its item model rather than its inventory icon. Use camera distance if an unusually small or large item needs a closer view.

On **Models** and **Objs**, open **Filters** and uncheck any groups you want to hide from name and exact-ID searches. An unchecked group hides its entries even if they also match a checked group. **Other** controls entries outside the named groups. All filters start checked. Search and placement status appears below the preview.

To define a filter in `src/model/catalog/catalogCategories.lua`, use literal config-name fragments. `prefixes = { "REWARD_" }` matches the start, `suffixes = { "_INV" }` matches the end, and `contains = { "_REWARD_" }` matches a fragment between underscores. `tokens = { "REWARD" }` matches a whole underscore-separated part at any position. A group matches when any of its rules match.

Asset rows show the in-game name when available and use the client name as a fallback. The selected asset's client name appears in the header above the preview. Searches still match IDs or client names.

To check the loaded list, clear a search box and press **Search**. The status line shows **Client catalog** and the number of names found. You can compare that count or a few IDs with the current `pan` output without waiting for a game update.

## Show an NPC, model, Loc, or Obj over a game tile

Under **World placement**, press **Place on tile...**. A cyan outline marks the tile under your cursor. Right-click that tile in the game view and choose **Place model here**. Repeat this to add more models, including different NPCs, raw models, Locs, and Objs. The button changes to **Cancel placement** while you are choosing a tile. **Remove last** removes the most recently placed model; **Clear all** removes every placed model. To remove one from the game view, right-click its original tile and choose **Remove model here**. If several models share a tile, repeat the action to remove them from newest to oldest.

Placed models are drawn as overlays sized to the game view when its bounds are available. Otherwise they use the full plugin layer. Scenery can appear behind them even when it would hide a model in the game world.

Every placed NPC gets a soft ground shadow generated from its tile size and height estimate. When the client provides custom picking bounds, the shadow uses those to estimate its width, depth, and height. The shadow starts at the model's base, stretches in a fixed light direction, and keeps the same shape during animations. It needs no model export or shadow file. Other assets get a soft contact shadow sized from their footprint where available. Raw models and Objs use a fixed footprint estimate.

The most recently added placement follows changes to the selected asset, Seq, shape, and model rotation on its tab while it remains placed. Earlier placements keep their appearance, so you can select another asset and place it without changing the ones already in the scene. A Loc is placed with all the model parts, scale, and offsets for its chosen shape. Shapes with no direct model cannot be placed; selecting one removes the active placement if it is a Loc.

## Adjust the view

- **Zoom:** Scroll over the model preview. Scroll up to move closer; scroll down to move back.
- **Camera distance:** Enter a positive number and press **Apply** for an exact view. Larger values move the camera back. **Fit model** adjusts the zoom for NPCs, Locs, and player-owned house furniture using their estimated size. For raw Models and other Objs, it restores the starting zoom.
- Drag the **Y** slider on the right edge of the preview to adjust the view center. Move it up to raise the center or down to lower it, from −1500 to +1500 in steps of 25. **+0** uses the estimated center. Switching tabs keeps this adjustment for the same asset. Selecting a different asset or Loc shape resets it.
- **Turn the model:** Drag across the preview. Left or right changes yaw; up or down changes pitch in the same screen direction even after a 180° turn. Rotation responds faster to mouse movement. **Lock pitch** starts checked; uncheck it to allow vertical rotation. The preview model and the active placed model from the same tab turn together. Earlier placements keep their angles. Each tab remembers its model angle while the viewer is open.
- **Exact rotation:** Enter model yaw and pitch in degrees and press **Apply**. The boxes update as you drag. **Lock pitch** also prevents typed pitch changes, so uncheck it before entering a new pitch.
- Press **Reset view** at the bottom of the preview to restore the current tab's starting model angle, zoom, center adjustment, and pan. If the active placed model came from the same tab, its rotation resets too. The selected asset and animation stay selected.
- **Position:** Hold **Shift** while dragging the preview to move the asset on screen. Pan follows the screen direction as the model turns. Press **Center** to reset pan and the **Y** adjustment at the current zoom.
- Click the **Background** swatch at the bottom of the preview to open the colour editor. **Reset background** restores the default charcoal background. The preview remembers the chosen colour when you close and reopen the window.
- **Move and resize the window** by dragging the title bar to move it or the bottom-right grip to resize it. Both lists grow vertically, and the center preview uses the extra width and height.

The preview uses picking bounds when RuneScape supplies them. Otherwise, it estimates the starting view from NPC overlay height, Loc footprint and offsets, or the furniture category. Raw Models and other Objs use a fixed starting center. The game API supplies no rendered mesh bounds, so unusual models and poses may still need manual zoom, pan, or a **Y** adjustment.

## Browse and preview sounds

1. Choose **Audio Browser** from the RS Toolkit ribbon.
2. Browse **SOUNDS** or choose **FAVORITES**. Type a display name, full ID name, or numeric ID to filter the list. Use the mouse wheel or the scrollbar on the right to scroll within a page. Use the buttons below the results to change pages, or type a page number into **Go to page** and press Enter.
3. Select a row to preview it. Turn off **Auto-play** to browse silently, then double-click a row or use **Play**. The highlighted row is the selection. The playback indicator and **Preview** panel identify the active preview.
4. Use **Pause** and **Resume** to hold your place, **Restart** to play from the beginning, and **Stop** to end playback. The **Previous** and **Next** player buttons play neighboring filtered results across pages. **Loop** repeats the active preview.
5. Click the **Selected API reference** field and press Ctrl+A, then Ctrl+C to copy the highlighted row's full ID name.
6. Use **Add favorite** beside the reference field to save the selected sound. Find saved sounds in **FAVORITES**. Select a sound and use **Remove favorite** to take it off the list. Favorites are saved between sessions.

Audio Browser and its Settings dialog use the same stone frame as the other tools. Drag either window by its title bar.

Audio Browser reads sound effects directly from the active client. It displays readable forms of their ID names and uses the game's **Sound Effects** volume.

Use the gear button to set whether switching tabs or closing the browser stops a preview and whether the browser remembers each tab's last selection and search text. Auto-play and Loop are also saved between sessions.

### Saved audio settings

Audio Browser saves settings and favorites under `rsAudioPreferences` in the same format as standalone RS audio. The RuneScape client isolates records by plugin identity. A suite installed under a different identity starts with defaults and empty Favorites. Reapply your settings and add your favorites in RS Toolkit in that case. [Jagex PersistentDB documentation](https://developer.runescape.com/rs/core/persistentdb.html)

Closing the browser leaves playback running when **Stop playback when closing browser** is off. Logging out and unloading the plugin always stop its previews.

## Source and packaging

- `main.lua` registers the tools and coordinates the ribbon, native input, game state, and shutdown.
- `src/model/` owns asset selection, search and animation panels, catalog data, preview framing, and world placement. `src/fonts/fontViewer.lua` owns font browsing and the sample preview. Both use `src/search.lua` to load and search sparse client name tables.
- `src/audio/` keeps the sound catalog, playback, settings, and browser interface together. Playback and selection have independent state.
- `src/ui/` owns the ribbon, colour picker, and shared native controls, windows, dialogs, scroll views, tooltips, and drag capture.

Resource Tracker is the upstream source for `src/ui/components/attachment.lua`, `controls.lua`, `dragCapture.lua`, `modal.lua`, `scrollView.lua`, and `compactTooltip.lua`. The bundled snapshot follows Resource Tracker commit `24174df`. The toolkit extends these modules for owned dialogs, simultaneous-window drag cleanup, and Audio Browser scrolling. Its `window.lua` and `rowScroll.lua` adapt the shared components to the toolkit's view lifecycles. The upstream GPL-3.0 license is in `licenses/ResourceTracker-GPL-3.0.txt`. [Resource Tracker source](https://github.com/plaguedplatypus/ResourceTracker)

For a local install archive, place `main.lua`, `plugin.json`, `LICENSE`, `README.md`, `src/`, `resources/`, and `licenses/` at the ZIP root. Include `resources/ribbon.png` and the generated Lua catalogs. The client supplies initials when custom ribbon artwork is unavailable. Keep Git data and `tools/` out of the archive. [Jagex plugin structure](https://developer.runescape.com/rs/structure.html)

From the plugin folder, run:

```powershell
python -m zipfile -c ../rs-toolkit.zip main.lua plugin.json LICENSE README.md src resources licenses
```

The development manifest uses the working name **RS Toolkit**, Model Viewer's version `1.0.2`, and its existing contact address. Confirm the final name, contact, version, and whether to reuse an existing Mod.io listing before publishing.

Model Viewer includes the MIT notice in `LICENSE`. The standalone Audio Browser folder supplies no license notice. Confirm the Audio Browser license and include any required notices before distributing the suite. Review the merged source before submission. [Jagex plugin guidelines](https://developer.runescape.com/rs/submission/guidelines.html)

## In-client verification

- Open all three tools in Classic and Modern mode, switch the Plugin Hub between pages, and reopen each tool. Check for state retention and duplicate launchers.
- Move each window, resize Model Viewer, and drag scrollbar thumbs outside each window. Release over another tool and repeat while changing client focus. Check that game input returns and the wheel scrolls only the list under the pointer.
- Open the colour editors and audio settings while the other tools are open. Check that the dialog blocks its owner, leaves the other tools usable, and closes with its owner. Check tooltip dismissal on tab switch, close, and interface reload.
- Search NPCs, Locs, Objs, Models, and Seqs. Check configured animations and emotes, camera and colour controls, model placement and removal, placed shadows, and cleanup on logout or reload.
- Search for fonts by name and ID, change the sample and both colours, and reset the colours. Check wrapping and window reopen.
- With Auto-play off, select another result during playback. Check that the copied API reference follows the selection and the preview panel follows the sound. Exercise playback controls, double-click, pagination, Favorites, Stop on tab change, and Stop on close in both settings. Reload to check saved preferences, then log out during playback and check that the preview stops.
