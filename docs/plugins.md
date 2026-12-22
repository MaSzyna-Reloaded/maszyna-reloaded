---
layout: page
title: "Plugins"
---

A player can add a plugin to the game while it runs: a directory of `user://plugins/<name>/` holding
its `plugin.json`, its pack (`<name>.pck`), its extension (`<name>.gdextension` with its libraries
beside it), or both. libreloaded finds, validates and loads the plugins
(`RuntimePluginServer`, its `docs/architecture.md`, "Plugins taken at run time"); the game only
registers itself and shows them.

* **The component.** `game_component.gd` registers the game as `maszyna-reloaded` with its version,
  so a plugin can require it (`"requires": ["maszyna-reloaded >= 1.0.0"]`). It is an autoload before
  libreloaded's `RuntimePlugins`, which loads the plugins that are on, before the main scene.
* **The switches.** Settings has a Plugins section: a switch per plugin found, with its name and
  version, and why it cannot be turned on when it cannot (an invalid manifest, a requirement not
  met, another platform or engine). A plugin found for the first time is off, and a switch takes effect
  at the next start - the settings ask to restart. The info button of a row shows everything the
  plugin says of itself in a notice: its description, version, author, directory, platforms, its status
  and what it requires.
* **The plugin's own settings.** A plugin that adds settings (`UserSettingsProvider`) gets its own
  sections in the settings, after the game's. A section's `repeat_group` repeats a group of settings
  for each thing the section counts (a monitor), up to the count's largest, the ones beyond the count
  set being unavailable.
* **The warning.** While a plugin of another author than the game's (`GameComponent.OFFICIAL_AUTHOR`,
  the `author` of its `plugin.json`) is running, the scenery selector shows a small notice in the top
  left naming it: plugins run the code of their authors, not the game's, so the player uses them at
  their own risk and no technical support is given for a modded game. The game's own plugins raise
  nothing. The author is the manifest's own word: it is no proof of origin.
* **The problem report** carries the state of the components and the plugins (`runtime_plugins`).
