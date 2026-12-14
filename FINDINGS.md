# FINDINGS

Rules left by root causes found in the game, one line each; libreloaded's own are in
`vendor/libreloaded/FINDINGS.md`.

* 2026-10-15 - a resource is never `ResourceLoader.load()`ed in a `WorkerThreadPool` task: there it
  goes through a task of its own, and in flight over Stary Sącz one terrain region came back null
  every time (the same file loaded at once on the main thread and on a `Thread`). Read on a thread
  of your own (`WorldTerrainStreamer`), and never call a method on what a load returned unchecked -
  in a release build a null there is a SIGSEGV in the engine, not a script error.

* 2026-12-13 - twilight flicker during time changes is visible in the game and in an editor.
  In a 30 fps recording, luma dips once every three frames, matching the 0.1 s
  `process_time()` interval also used by `GndSkydomeMaszynaEnvironment`. The shared
  `SkyEnvironment._apply_day_and_night()` and Skydome both write the same environment's
  ambient colour, ambient energy and fog colour with different blends. Keep one writer for those
  properties: the sky backend owns them (libreloaded's `SkyEnvironment`), and the game's Skydome
  environment sets Skydome's place, date and time only when they change - every set recalculates
  its ambient light and fog at once.
