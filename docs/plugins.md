---
layout: page
title: "Plugins"
---

A player can add a plugin to the game while it runs: a directory of `plugins/<name>/` beside the game,
of `user://plugins/<name>/` or of `res://plugins/<name>/` - searched in that order, the first directory
of a name being the plugin of that name - holding its `plugin.json`, its pack (`<name>.pck`), its extension (`<name>.gdextension` with its libraries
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
  plugin says of itself in a notice: its description, version, author, directory
  and what it requires.
* **The plugin's own settings.** A plugin that adds settings (`UserSettingsProvider`) gets its own
  sections in the settings, after the game's. A section's `repeat_group` repeats a group of settings
  for each thing the section counts (a monitor), up to the count's largest, the ones beyond the count
  set being unavailable.
* **The warning.** While a plugin that `RuntimePluginServer.plugin_is_signed()` does not vouch for is
  running, the scenery selector shows a small notice at the top, in the middle: the enabled plugins are
  not certified by MaSzyna: Reloaded, so the player uses them at their own risk and no technical
  support is given for a modded game. The plugins found, with their version, whether they are
  enabled and certified, are printed in the game's log as it starts. Nothing but the server's answer decides it - not the
  manifest's `author`. No signature is verified yet, so every running plugin raises the notice.
* **The problem report** carries the state of the components and the plugins (`runtime_plugins`).
