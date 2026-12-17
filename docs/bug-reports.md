---
layout: page
title: "Problem Reports"
---

The game lets a player report a problem or a suggestion from the scenery selector (the bug
button at the right edge of the screen, always shown until the game is stable) and from a running
scenery (the same button, or "Report a
problem or suggestion" in the top bar). The form pauses the simulation, takes a screenshot the
player can mark with red rectangles, collects a snapshot of the game's state and - once the player
has agreed to publish it - hands it to the **reporting endpoint**. The endpoint is a small server,
not part of this repository, that opens a GitHub issue from it: a Cloudflare Worker in the
`MaSzyna-Reloaded/reports` repository (`worker/`), which opens the issue in that repository and
keeps `report.zip` and the screenshot as assets of the month's release (`reports-YYYY-MM`), the
screenshot shown in the issue.

This page is the contract between the game (`bug_report/`) and that server.

## Where reports go

Project Setting `maszyna/bugtracking/endpoint` (`project.godot`, section `[maszyna]`):

| Value | What the game does |
|---|---|
| `http://...` or `https://...` | sends the report to the server - one `POST`, described below |
| anything else: `user://...`, `file:///...`, a plain path | saves the report into that directory |
| empty | opens no form: a notice says reporting is not available in this version |

The default is empty - until the server exists, the game does not pretend to send anything. For
testing, a directory (`user://bug_reports`) saves the reports locally; on Linux that is
`~/.local/share/MaSzyna-Reloaded/bug_reports/` (the project's custom user directory).

A saved report is a directory of its own, named by the local time it was made
(`2026-10-04T15-30-12/`), with what the server receives:

* `report.json` - the text parts, as one object, indented
* `hardware.json`, `settings.json` - the JSON parts, indented
* `report.zip` - the `attachments` part
* `screenshot.jpg` - the `screenshot` part, when attached

## The request

One `POST` to the endpoint URL, `multipart/form-data`, each part of the `Content-Type` of what
it holds: the report's texts as text, its sections as JSON, every file in one zip archive, and the
screenshot once more on its own. Godot's `HTTPRequest` adds `Host`, `User-Agent: GodotEngine/...`
and `Content-Length`; the game adds only the content type:

```
POST /<endpoint path> HTTP/1.1
Content-Type: multipart/form-data; boundary=MaSzynaReport1849302847
```

The boundary is `MaSzynaReport` followed by a random number, new for every request. Lines of the
multipart framing end with `\r\n`, and an empty line parts a part's headers from its contents. The
parts come in this order:

| Part (`name`) | `filename` | `Content-Type` | Contents |
|---|---|---|---|
| `title` | - | `text/plain; charset=utf-8` | the issue's title: `[<build>] <scenery title> / <vehicle>: <description's first line, 80 characters at most>`; in the selector, without a scenery or a vehicle, `[<build>] <description's first line>` |
| `description` | - | `text/plain; charset=utf-8` | what the player wrote, whole, trimmed; never empty |
| `build` | - | `text/plain; charset=utf-8` | what the build is named by: a public release's tag (`build_tag.txt`, e.g. `v0.1.0`), any other build's number (`GameDataServer.build_get_number()`, e.g. `20261003-1708`) |
| `branch` | - | `text/plain; charset=utf-8` | the branch the build was made from (`build_branch.txt`: a pull request's branch, `main` of the nightly) - empty for a public release, named by its tag alone, and in a checkout never stamped |
| `scenery` | - | `text/plain; charset=utf-8` | the scenery's file (`stary_jawor_eszelon.scn`), empty in the selector |
| `vehicle` | - | `text/plain; charset=utf-8` | the vehicle the player drives (its vehicle id), empty when none |
| `hardware` | `hardware.json` | `application/json` | the snapshot's `hardware` section, an object, for the issue to show without unpacking the archive |
| `settings` | `settings.json` | `application/json` | the snapshot's `settings` section, an object, the same way |
| `attachments` | `report.zip` | `application/zip` | below |
| `screenshot` | `screenshot.jpg` | `image/jpeg` | the screenshot, as in the archive - only when attached |

```
--MaSzynaReport1849302847
Content-Disposition: form-data; name="title"
Content-Type: text/plain; charset=utf-8

[20261003-1708] Stary Jawór / SU46-048: the doors do not open
...
--MaSzynaReport1849302847
Content-Disposition: form-data; name="hardware"; filename="hardware.json"
Content-Type: application/json

{"build":"20261003-1708","branch":"main","os":"Linux",...}
...
--MaSzynaReport1849302847
Content-Disposition: form-data; name="attachments"; filename="report.zip"
Content-Type: application/zip

<zip bytes>
--MaSzynaReport1849302847
Content-Disposition: form-data; name="screenshot"; filename="screenshot.jpg"
Content-Type: image/jpeg

<jpeg bytes>
--MaSzynaReport1849302847--
```

There is no API version. The server reads each part by its name and its `Content-Type`, leaves out
of the issue a part it was not sent and ignores one it does not know - so a report keeps its shape
as parts come: builds before the hardware and the settings sent only the texts (with an
`api_version` of `1`, now ignored) and `attachments`, and are still taken. A JSON part goes with a
`filename`, as a server reading the form (`request.formData()` of a Cloudflare Worker) keeps the
`Content-Type` only of a part with one. The texts are enough to open the issue without unpacking
anything; the archive is the one file the issue links to.

Every text of `branch`, `hardware` and `settings` goes with the player's home directory and system
user name masked, as the snapshot and the logs do; `title` and `description` are what the player
typed and go as they are.

The game sends a report only after the player ticked "I agree to sharing the hardware information
and the report, and to publishing them on GitHub".

### `attachments` - `report.zip`

| File | Contents | Always |
|---|---|---|
| `snapshot.json` | the state of the game, below | yes |
| `screenshot.jpg` | the screen when the form opened, with the player's red marks, JPEG at quality 75 | only when attached |
| `app.log` | the end of this session's log (the engine's file log, `debug/file_logging/log_path`), its last 4 MB; its first lines name the build (`[GameDataServer] Build <number>`) | only while the file logging is on (the Debug settings) - with it off the file would be an earlier session's |
| `gameplay.log`, `scenario.log`, `ai.log` | the scenery's game log files (`game.gd`), the last 50 MB of each - lines below | while the file logging is on and a scenery runs |

#### `gameplay.log`, `scenario.log`, `ai.log`

From the scenery's start (`GamePlayLogRecorder`, to the loggers `gameplay`, `scenario` and `ai`), one
line per happening: `<time> <simulation time> <kind> <subject>
<details>` - the times those the log file was written at (`GameLogFileHandler`, every line of
the three files), the subject a name and its RID (`SN61-02#2`), the details `key=value`:

```
07:16:42 0.000 player marcin#3 present
07:16:42 0.012 person SN61-02#812 created
07:16:42 0.012 ai SN61-02#812 attached
07:16:42 0.012 ai SN61-02#812 entered vehicle=SN61-02#2 cab=rear role=driver
07:16:42 0.020 vehicle SN61-02#2 created
07:16:42 0.021 trainset SN61-02#2 vehicles=SN61-02#2,bdhpumn_1#4412
07:16:45 2.904 ai SN61-02#812 role=observer vehicle=SN61-02#2 cab=rear
07:16:45 2.904 player marcin#3 entered vehicle=SN61-02#2 cab=rear role=driver
07:17:20 37.640 player Marcin#3 renamed previous=marcin
07:17:34 51.284 command SN61-02#2 direction_increase p1=<null> p2=<null> at=50.281
07:17:51 68.640 command SN61-02#2 local_brake_set p1=0.016 p2=<null> at=66.631 repeats=60 until=67.631 last=1.0,<null>
07:21:45 108.186 event wylacz_wilis_hi activator=SP42-260
08:16:58 1758.119 scenery left
```

* `player`, `ai`, `person` - a person by its kind: the player (named by its nick, Settings -
  Player; without one the system's user name, else `unnamed`), an AI driver (named after its
  vehicle), a person neither yet; `present` (the player, made with the game), `created`, `freed`,
  `attached` (as an AI driver), `renamed previous=`; `entered`/`left vehicle= cab=` with its
  `role=`, `moved` to a cab `from_vehicle= from_cab=`, `role=` changed in a cab;
* `vehicle` - `created` (in the simulation from its configuration on) or `freed`;
* `trainset` - the vehicles coupled together, in their order, whenever they change;
* `command` - a command to a vehicle (it carries no sender): to the player's vehicle in
  `gameplay.log`, to any other in `ai.log`, written once another comes or it has not come again for a
  second - `at=` is the simulation time it came at; a command repeated without a pause is one line with
  `repeats=`, the last one's `until=` simulation time and `last=` values; the brake shares an
  induction motor trainset's ED/EP blending sends its vehicles (`ed_brake_blending`,
  `ep_brake_blending`) are left out - the simulation's own, every frame while it brakes;
* `event` - a launched event and the vehicle that set it off, in `scenario.log` and in
  `gameplay.log` (from INFO);
* `scenery left` when the player leaves the scenery, `game closed` when the game quits with it
  running - the last line of `gameplay.log` either way.

`ai.log` also has the AI drivers' orders (`MaszynaAIDriver`, at DEBUG), and their uncoupling:
a `disconnect <vehicle>` line per update of it (the driver's state; while pressing the buffers,
the vehicle uncoupled, its neighbour and the `distance=` between their couplers) and a
`press <vehicle>` line per push (`force=` against `pressing_force=`, `increased=` when the power
went up).

### `snapshot.json`

The state of the game at the moment the form was opened, as JSON (tabs for indentation). Vectors
are arrays (`[x, y, z]`), positions are in metres in the scenery's coordinates, times are seconds.
Logs are arrays of text lines, oldest first, fields separated by single spaces.

| Section | Contents |
|---|---|
| `hardware` | `build` (the number), `tag`, `branch` (`build_tag.txt`, `build_branch.txt`, stamped beside `build_number.txt` by `make build-number` and the CI - a tag's build has a tag and no branch, any other a branch and no tag), `godot` (engine version), `os`, `os_version`, `distribution`, `architecture`, `debug`, `editor`, `double_precision`, `cpu`, `cpu_threads`, `ram` (`OS.get_memory_info()`, bytes), `disk_space_left` (bytes free on the disk of `user://`), `gpu_vendor`, `gpu`, `gpu_type` (`DEVICE_TYPE_DISCRETE_GPU`, ...), `gpu_driver` (name and version; the kernel's release for a Linux driver built into it, as amdgpu), `graphics_api_version`, `rendering_method`, `rendering_driver`, `screen_size`, `window_size`, `window_mode` (`WINDOW_MODE_FULLSCREEN`, ...), `locale`, `language` |
| `settings` | the value in effect of every setting the settings screen lists (`settings/settings.json`, the advanced ones too) by its name: a project setting's full name (`maszyna/...`), `<section>/<key>` of one of the player's own (`window/mode`); a value never set is its default |
| `scenario` | `vehicle`, `occupied_cab`; with a scenery also `filename`, `title`, `start_time` (hours), `first_vehicle_id` |
| `simulation` | `real_seconds_since_start` (wall clock since the scenery started), `simulation_time`, `time_of_day` (hours), `speed` (asked), `current_speed`, `light_level`; with a scenery also `date` (`YYYY-MM-DD`) and `weather`: `weather` (`WEATHER_RAIN`, ...), `season`, `cloudiness`, `precipitation`, `temperature` (the scenery's, °C), `air_temperature` (the simulation's, °C), `wind_direction` (°), `wind_strength`, `fog_enabled`, `fog_density`, `fog_distance` (m) |
| `camera` | `mode` (`CAMERA_MODE_CABIN`, ...), `target` (vehicle id), `follow_view`, `vehicle_transform` and, with a scenery, `transform` - each `{"origin": [x, y, z], "rotation_radians": [x, y, z]}` |
| `streaming` | `enabled`, `building`, `camera_position`, `camera_chunk`, `draw_distance`, `statistics` (`SceneryStreamingServer.streaming_get_statistics()`) |
| `vehicles` | `trainset`: every vehicle coupled to the player's, `{"vehicle_id", "position", "state", "config"}` - the full state and configuration dumps; `nearby`: every other vehicle within 2000 m, `{"vehicle_id", "position", "distance", "state"}` |
| `signal_heads` | lines, nearest first, every signal head within 2000 m (see below) |
| `events` | `launched`: lines, the last 200 events that ran (see below); `upcoming`: the queued events in the order they run, `{"event", "seconds_left"}` |
| `commands` | lines, the last 500 commands the player's vehicle received (see below) |

The dumps in `vehicles` are the bulk of the snapshot - a trainset of a few vehicles makes it a few
hundred kilobytes, so the server should expect a snapshot of up to a few megabytes.

#### Log lines

`commands` - `<time> <simulation time> <vehicle> <command> <p1> <p2>`:

```
14:32:05 1234.567 SU46-048 mainswitch_on 1 null
```

`<time>` is the player's local wall clock, `<simulation time>` the seconds the simulation has run.
A parameter the command does not take is `null`. A command carries no sender: the scenario's
commands to the player's vehicle are logged as well as the player's own.

`events.launched` - `<time> <simulation time> <event> <activator>`:

```
14:32:05 0.018 jawor_wk1_zamknij_onstart
14:33:40 95.240 sem_a1_sp1 SU46-048
```

`<activator>` is the vehicle that set the event off, missing for an event nothing set off.

`signal_heads` - `<distance> <name> <aspect> <x>,<y>,<z> <lights>`:

```
240.3 jawor_a S2 20412.0,0.0,19102.5 O.*..
850.1 Roztocze_E1 - 20271.7,0.0,19540.7 .....
```

`<aspect>` is `-` while no event has set one. `<lights>` is one character per light of the head, in
its order: `.` off, `O` on, `*` blinking.

### Response

| Response | What the game does |
|---|---|
| `2xx` with a JSON body `{"issue_url": "https://github.com/..."}` | the form closes and a confirmation shows the link to the issue; the simulation resumes once the player closes it (OK) |
| `2xx` without `issue_url` | the form closes and the simulation resumes |
| any other status | the form stays open: "The report was refused (HTTP <status>)" |
| no connection, TLS failure, timeout | the form stays open: "The report could not be sent (error <HTTPRequest.Result>)" |

A failed report keeps what the player wrote, so it can be sent again.

## What the server has to do

* **Hold the GitHub credentials.** The game has no secret; anything put in an exported build can be
  read out of it. The Worker holds the private key of a GitHub App (`maszyna-reloaded-bug-tracker`)
  installed on the reports repository only, with `Issues: write` and `Contents: write` (the
  release asset), and opens the issues as the app's bot; the repository is the server's
  configuration, not the game's.
* **Open the issue** with the `title` part as its title, and a body made of `description`, the
  build, scenery and vehicle, the hardware summary and links to the attachments.
* **Store the archive itself.** GitHub's REST API cannot attach a file to an issue, so the server
  keeps `report.zip` (its own storage, a release asset) and links it from the issue, and keeps the
  `screenshot` the same way, shown in the issue's body. It summarises `hardware` and lists
  `settings` in the body from their parts - an issue body is limited to 65536 characters, the
  snapshot does not fit in it.
* **Limit abuse:** a rate limit per address, a size limit on the request (the archive: a snapshot
  of a few MB and a log of up to 4 MB, which pack small, and a JPEG of a few hundred kB), and a
  refusal of a request without `attachments` or with an empty `description`.
* **Answer** `2xx` with `{"issue_url": ...}` once the issue exists.

To test a server without the game, a request of the same shape:

```bash
curl -F 'title=[test] a title' -F 'description=a test' -F build=test -F branch=main \
     -F 'hardware=@hardware.json;type=application/json' \
     -F 'settings=@settings.json;type=application/json' \
     -F 'attachments=@report.zip;type=application/zip' \
     -F 'screenshot=@screenshot.jpg;type=image/jpeg' \
     https://<endpoint>
```

The files of a report the game saved locally (an endpoint set to `user://bug_reports`, then
`user://bug_reports/<time>/`) serve as test data.
