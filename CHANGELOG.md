# Changelog

## 1.2.0

### Changes

- Sprite Viewer uses the same dark charcoal preview background as Model Viewer. Click the **Background** swatch to choose a colour, or use **Reset background** to restore dark charcoal.

### Additions

- Open **Sprite Viewer** from **Plugins → RS Toolkit** to browse a fixed grid of 50 sprites per page. Search by name or ID, or filter by categories such as **Bank**, **Panels**, or **Skills**. **All sprites** includes mobile icons and numbered variants.
- Select a sprite to see its original dimensions when available. The preview starts in **Fit**. Use the mouse wheel or **+** and **-** to zoom, **100%** to show its original size, or drag to pan. Sprites with unknown dimensions still show a scaled preview. Click the **Sprite name** field and press **Ctrl+A**, then **Ctrl+C** to copy the name.
- The shared window styles now support windows without a title bar and windows with an optional close button.

## 1.0.2

### Changes

- Renamed to RS Toolkit.
- Added a RS Toolkit ribbon icon.
- The **Objs** tab now shows **Obj information**. Select an item to see its ID, config name, membership, tradeability, stacking, and base coin value on separate rows. The panel also shows an estimated general-store sell value and the four-hour Grand Exchange buy limit when available.
- Audio Browser and its Settings dialog now use the same movable stone frames as Model Viewer and Font Viewer.
- Open **Model Viewer**, **Font Viewer**, and **Audio Browser** from **Plugins → RS Toolkit**. Each tool has its own window, and all three can stay open at once.
- Colour editors and Audio Browser Settings now block input in their parent window while leaving the other tools usable.
- Model Viewer and Font Viewer now open from the Plugins ribbon without PrettyUI. The preview colour swatches open an editor with red, green, and blue sliders and a six-digit hex field. Press **Apply** to use the colour or **Cancel** to keep the current one.
- Model Viewer, Font Viewer, and the colour editor use stone window frames. Drag the title bar to move a window and use Model Viewer's bottom-right grip to resize it.
- The mouse wheel moves the asset, animation, and font lists one row per step for finer browsing. Use the scrollbar track to move through results a page at a time.
- The preview uses a dark charcoal background by default. **Reset background** restores that colour.
- Removed experimental mesh importing and its tile placement option from the development plugin.
- **All Seq** is the new name for **All animations**.
- Refreshed **NPC → Default** with 21 new base animation sets and updated animation lists for existing sets from the December 8 RuneScape cache.

### Additions

- Browse sound effects in **Audio Browser**. Search **Sounds** or **Favorites** by name or ID, copy the selected sound's API reference, and preview it through the game's Sound Effects volume. The gear button opens settings for stopping previews on tab change or close and remembering searches and selections.
- RS Toolkit saves audio favorites and preferences between sessions. If installed under a different plugin identity from standalone RS audio, it starts with defaults and an empty Favorites tab.
- The **NPC** tab lists base-set animations from the RuneScape cache under **Default** and starts an available idle automatically. NPCs that share a base set share its list. Choose **All Seq** to try other Seqs or **Clear animation** for a still pose.
- Open **Emotes** on **NPC** or **Models** to search player emotes by name and preview available body animations on compatible models, including emotes you have yet to unlock.
- Every placed NPC gets a soft, static shadow generated from its size and available picking bounds. Taller NPCs cast longer shadows, and the viewer needs no exported models or shadow files.

### Fixes

- Audio previews stop on logout or plugin unload even when **Stop playback when closing browser** is off.
- Selecting a model clears the previous model's pan and height adjustment. NPCs and Locs use available picking bounds for centering, and large Locs and player-owned house furniture start zoomed out when their estimated size calls for it. **Center** returns to the estimated center at the current zoom.
- Dragging a scrollbar in the asset and animation lists keeps scrolling after the pointer leaves the track. The lists use RuneScape-style arrows, page up or down when you click the track, and hide the scrollbar when every result on the page fits.
- Font Viewer uses the same RuneScape-style scrollbar, including arrow buttons, track paging, and thumb dragging beyond the track. The scrollbar hides when all matching fonts fit.
- The preview draws the chosen background colour directly, so it matches the **Background** swatch when you pick or reset a colour.
- Placement shadows follow uneven ground and raised ground decorations. Their shading preserves the area's colours and fades softly at the edges.
- **Emotes** rows show the body animation's Seq ID and in-game emote name. **Model information** shows the Seq config name, which is also searchable.

## 1.0.1

### Changes

- Placed models follow the game view's position and size when its viewport bounds are available.
- **Inventory** matches model config names ending in `_INV`. **Chat Heads** matches whole `CHAT` and `CHATHEAD` tokens. Custom filters can match underscore-separated tokens at any position.
- Browse assets on the left and animations on the right, with a resizable model preview in the center. The preview shows the asset name and ID at the top and puts **Center**, **Fit model**, **Reset view**, and the background swatch along the bottom. Camera and rotation controls sit below the preview. Find animation details and world placement directly beneath the animation list.
- The model preview starts with a neutral grey background. Use the swatch to choose a different colour, or **Reset background** to return to grey.
- Use PrettyUI 1.3.0 to move and resize the model window in Classic mode, including while the game interface is locked.

### Additions

- Use **Filters** on Models and Objs to hide multiple catalog groups at once. Toggle **Other** to show or hide entries outside those groups.

### Fixes

- Fixed missing animations, model information, world placement controls, and the **Reset background** button when opening the redesigned viewer.
- Restore tile placement on the plugin layer after the experimental render-layer placement crashed the client.

## 1.0.0

- Locs play their configured default on selection. Browse the selected Loc's **Configured** animations or use **All** to try the full Seq catalog.
- Stationary NPC previews show the base animation set when available. Use **All animations** to apply a Seq manually.
- See a cyan outline around the tile under your cursor while choosing where to place a model.
- Right-click a model's original tile and select **Remove model here** to remove the newest model on that tile.
- Filter Models by **Body parts**, **Worn gear**, or **Held equipment**, and Objs by **Player-owned house**. Choose **All** to clear the category filter.
- The Objs tab hides `CERT_`, `BOUGHT_`, and `MARKETPLACE_STORE_` entries, including when you search by exact ID.
- Status messages now appear beneath the model preview.
- Asset lists show in-game names when available.

## 0.1.0 (RS audio history)

### Changes

- RS audio now uses RuneScape's native interface and opens without PrettyUI. Use **Plugins → RS audio → Open Sounds** to open the floating browser and the gear button to open Settings. Existing favorites and preferences carry over.
- Renamed Audio Browser to RS audio in the Plugins ribbon and browser window.
- Removed the Music browser and its test button after music playback requests interrupted RuneScape's Music Player. Use Open Sounds to browse and preview sound effects.
- RS audio starts with default settings and an empty Favorites tab. Reapply your preferences and add your favorite sounds again after updating.
- Search reuses matching results as you type. Favorites looks up saved sounds directly and keeps them in alphabetical order.
- Selecting a sound or changing playback status updates the affected rows without redrawing the whole list.
- Removed the separate Mute preview button. Use the corresponding in-game audio setting to adjust or mute previews.
- Sounds filter as you type. Results show names and numeric IDs in separate columns, with first and last page controls. Browsing pages and editing search text preserve the selection without starting audio.
- The Preview panel shows which sound is playing separately from the selected row and its API reference. Use Play/Pause to control playback and Previous or Next to preview neighboring results across pages.

### Additions

- Enter a page number in Go to page below the results and press Enter to jump directly to that page in the current search.
- Added a right-side scrollbar to overflowing results. You can drag its thumb past the window edges in Classic mode and release it anywhere on the game screen.
- Save sound effects with Add favorite beside the API reference. The Favorites tab keeps your saved sounds between sessions and supports searching, previewing, and removing entries.
- Open RS audio from the Plugins ribbon to browse the client's sound effects. Search by display name, full audio ID name, or numeric ID.
- Select an entry to play, pause, resume, stop, restart, or loop its preview. The field below the playback controls contains the full audio ID name for selection and copying.
- Turn off Auto-play beside the results to select entries silently. Double-click a row or use Play to start its preview.
- Open RS audio Settings to choose when previews stop and whether the browser remembers the selected resource and search text for each tab.

### Fixes

- RS audio uses PrettyUI's automatic component ID allocation for its ribbon, windows, and scrolling lists to address the legacy allocation warning.
- The Go to page label displays in full. At narrow window sizes, the field moves below the page buttons.
- Previews use the corresponding in-game volume to avoid a client issue that silenced playback below 100%.
- Fixed an error when closing RS audio after opening its settings on older PrettyUI versions.
