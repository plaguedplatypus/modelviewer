# Changelog

## Unreleased

### Changes

- Moved the viewer window and scrolling row layouts out of the shared UI library so their behavior can be maintained with the viewer tools.
- Aligned the shared UI components with the other plugins while retaining the viewer textures, focus cleanup, and list input behavior.

## 1.2.1

### Additions

- Copy the selected font's name in Font Viewer by clicking **Font name** and pressing **Ctrl+A**, then **Ctrl+C**.
- Added an API stylesheet viewer with most of the styles available, some still need setup.
- StyleSheet Viewer shows one sample per available style.

## 1.2.0

### Changes

- Sprite Viewer uses RuneScape’s large inventory slot artwork behind each grid thumbnail. A gold outline marks the selected sprite.

### Additions

- Open **StyleSheet Viewer** to search built-in UI styles by name or ID, filter by component type, and try them on interactive native controls. Adjust the sample size, text, background, or other controls where available.
- Open **Sprite Viewer** to browse a fixed grid of 50 sprites per page.
- Select a sprite to see its original dimensions. 
- The shared window styles now support windows without a title bar and windows with an optional close button.

### Fixes

- Previews keep their proportions when sprite IDs differ between Live and Beta. Sprites with no matching dimensions appear under **Unknown size**.

## 1.0.2

### Changes

- Added a ribbon icon.
- The **Objs** tab now shows **Obj information**. Select an item to see its ID, config name, membership, tradeability, stacking, and base coin value on separate rows. The panel also shows an estimated general-store sell value and the four-hour Grand Exchange buy limit when available.
- Audio Browser and its Settings dialog now use the same movable stone frames as Model Viewer and Font Viewer.
- Colour editors and Audio Browser Settings now block input in their parent window while leaving the other tools usable.
- Model Viewer and Font Viewer now open from the Plugins ribbon without PrettyUI.
- Model Viewer, Font Viewer, and the colour editor use stone window frames. Drag the title bar to move a window and use Model Viewer's bottom-right grip to resize it.
- The mouse wheel moves the asset, animation, and font lists one row per step for finer browsing. Use the scrollbar track to move through results a page at a time.
- The preview uses a dark charcoal background by default.
- **All Seq** is the new name for **All animations**.
- Refreshed **NPC → Default** with 21 new base animation sets and updated animation lists for existing sets from the December 8 RuneScape cache.

### Additions

- Browse sound effects in **Audio Browser**. Search **Sounds** or **Favorites** by name or ID, copy the selected sound's API reference, and preview it through the game's Sound Effects volume.
- The **NPC** tab lists base-set animations from the RuneScape cache under **Default** and starts an available idle automatically.
- Open **Emotes** on **NPC** or **Models** to search player emotes by name and preview available body animations on compatible models.
- Every placed NPC gets a soft, static shadow generated from its size and available picking bounds.

### Fixes

- Audio previews stop on logout or plugin unload even when **Stop playback when closing browser** is off.
- Selecting a model clears the previous model's pan and height adjustment.
- Dragging a scrollbar in the asset and animation lists keeps scrolling after the pointer leaves the track.
- **Emotes** rows show the body animation's Seq ID and in-game emote name.

## 1.0.1

### Changes

- Placed models follow the game view's position and size when its viewport bounds are available.
- Browse assets on the left and animations on the right, with a resizable model preview in the center.
- The model preview starts with a neutral grey background. Use the swatch to choose a different colour, or **Reset background** to return to grey.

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
- Filter Objs by **Player-owned house**.
- The Objs tab hides `CERT_`, `BOUGHT_`, and `MARKETPLACE_STORE_` entries.
- Status messages now appear beneath the model preview.
- Asset lists show in-game names when available.

## 0.1.0 (RS audio history)

### Changes

- RS audio now opens without PrettyUI.
- Renamed Audio Browser to RS audio in the Plugins ribbon and browser window.
- Search reuses matching results as you type.
- Selecting a sound or changing playback status updates the affected rows without redrawing the whole list.
- The Preview panel shows which sound is playing separately from the selected row and its API reference.

### Additions

- Enter a page number in Go to page below the results and press Enter to jump directly to that page in the current search.
- Added a right-side scrollbar to overflowing results.
- Save sound effects with Add favorite beside the API reference.
- Open RS audio from the Plugins ribbon to browse the client's sound effects. Search by display name, full audio ID name, or numeric ID.
- Select an entry to play, pause, resume, stop, restart, or loop its preview.
- Turn off Auto-play beside the results to select entries silently.
- Open RS audio Settings to choose when previews stop and whether the browser remembers the selected resource and search text for each tab.

### Fixes

- Fixed an error when closing RS audio after opening its settings.
