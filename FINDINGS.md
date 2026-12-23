# FINDINGS

Rules left by root causes found in the game, one line each; libreloaded's own are in
`vendor/libreloaded/FINDINGS.md`.

* 2026-12-23 - a HUD shader never reads the screen through a mipmapped sampler
  (`filter_linear_mipmap`): the canvas then copies the whole screen and builds its mipmaps every
  frame for a few small tiles - 1.6 ms of the iGPU on Wrzosy. A softened background is averaged from
  a few taps of the plain copy (`ui/screen_average.gdshaderinc`).

* 2026-10-15 - a resource is never `ResourceLoader.load()`ed in a `WorkerThreadPool` task: there it
  goes through a task of its own, and in flight over Stary Sącz one terrain region came back null
  every time (the same file loaded at once on the main thread and on a `Thread`). Read on a thread
  of your own (`WorldTerrainStreamer`), and never call a method on what a load returned unchecked -
  in a release build a null there is a SIGSEGV in the engine, not a script error.
