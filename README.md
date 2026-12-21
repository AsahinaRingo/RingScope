# RingScope

RingScope reads an enrolled Oura Ring directly over Bluetooth and stores the history on the iPhone. It has no Oura login, cloud sync, HealthKit dependency or web server. [Cracked Oura](https://github.com/EIrno/Cracked-Oura) works with data exports. RingScope uses a separate SwiftUI and CoreBluetooth implementation.

## Connect an Oura Ring 4

We tested a Ring 4 running firmware 2.9.8 with a powered, buttonless charging dock and an iPhone running iOS 27.3. The owner had never paired this ring with the Oura app. We kept the original firmware and connected without an Oura account.

**Bluetooth pairing and RingScope registration are separate steps.** Bluetooth lets the iPhone discover the ring and read its firmware. The ring also needs to accept a local app key before it shares protected readings. RingScope creates that key on the iPhone and keeps it in the device’s Keychain. Cloning this repository or importing a history export does not transfer the key.

### Pair with the current app

1. **Install on a physical iPhone.** Follow [Building and testing](#building-and-testing). For an existing installation, update in place with the same signing team and bundle ID. If the dashboard already opens and syncs, keep the pairing as it is.
2. **Prepare the ring.** Plug in the matching dock, [align the ring’s dimple with the dock light](https://support.ouraring.com/hc/en-us/articles/4410719638547-Use-Your-Oura-Ring-Charger), and keep the unlocked iPhone close. Enable Bluetooth. Close other apps that might connect to the ring and stop any Mac test session.
3. **Connect from RingScope.** Tap **Connect to ring**. On iOS 18 or later, choose your ring in Apple’s accessory picker. Allow Bluetooth access or confirm pairing if iOS asks. If several rings appear, choose yours. Keep the app open.
4. **Check the first replies.** A firmware version confirms that the ring answered. If battery and heart rate both show **Locked**, the Bluetooth connection worked. Continue with the appropriate key option below.

| What you see | What to do |
| --- | --- |
| **Set up this ring** | For your own new, unclaimed Ring 4, tap once. The app saves a key, asks the ring to register it and verifies it. If the prompt expires, tap **Check again**. |
| **Read with saved key** | Try this first if this iPhone already has a key for the ring, including after a connection dropped during registration. This action checks the existing key. |
| A dashboard with existing history | Tap the refresh arrow. RingScope checks the ring’s identity and authenticates with its saved key automatically. |
| **Registration declined** | The ring declined the key. Keep the app installed. See [the reset and recovery steps](#how-we-recovered-our-test-ring) before deciding whether a reset is appropriate. |

**Verify the connection.** Look for a battery percentage, a completed sync and a rising count under **Raw records** as new events arrive. **Ring settings → Bluetooth session** should show **Local authentication succeeded**. Put the ring on your finger, reopen the app and sync again. We verified that the saved key still worked off the charger. A heart rate reading can take time to appear even after authentication succeeds.

### How we recovered our test ring

These were the extra steps we took when the initial registration failed. **A factory reset erases data stored on the ring.** Sync and back up anything you want to keep first. If you already have RingScope history, choose **Raw records → Export complete database**. Skip this procedure for a working ring.

1. **Release the Mac connection.** We first used the Mac Bluetooth checker to confirm the ring was discoverable. The iPhone then found the ring but stalled at **Connecting**. We stopped the Mac checker and removed only the test pairing for **Oura Ring 4** in **System Settings → Bluetooth** on the Mac. A Mac connection is optional and can be skipped on a fresh setup.
2. **Retry on the phone.** We lifted the ring off its powered dock, reseated it, kept the iPhone awake beside it and retried the connection. Reseating alone did not resolve the problem. Once connected, the phone could read firmware but battery and heart rate were locked. The first **Set up this ring** attempt saved a key on the iPhone, but the ring declined registration.
3. **The dock attempt failed.** We closed RingScope and tried the [community dock procedure](https://github.com/Th0rgal/open_oura/blob/main/docs/factory-reset.md). About two seconds after reseating the ring, we turned the ring and dock upside down together. The reported sequence was upside down for blue, upright for red, upside down for purple, then upright for yellow, waiting for each color in turn. Our dock stayed white on both attempts. We saw no confirmation of a reset from those attempts.
4. **Confirm the reset in the earlier app.** The owner confirmed the erase prompt in a temporary RingScope development build. **The current build has no erase command.** If you need a reset now, follow [Oura’s factory reset instructions](https://support.ouraring.com/hc/en-us/articles/360025446854-Factory-Reset-an-Oura-Product) if you have access to the paired Oura app, or contact [Oura Support](https://support.ouraring.com/). Resetting a charging case is a separate operation.
5. **Wait two minutes.** We left the ring off the dock, lying still on a flat surface, then returned it to the powered dock. The light blinked blue. [Oura’s dock guide](https://support.ouraring.com/hc/en-us/articles/360040213753-Troubleshooting-Oura-Ring-Charging-Docks) identifies blinking blue as ready for Bluetooth pairing. The light alone does not verify app registration.
6. **Clear the stale iPhone pairing.** In **Settings → Bluetooth → My Devices**, tap **ⓘ** beside the old **Oura Ring 4** entry and choose **Forget This Device**. Skip this if the old entry is absent. Leave RingScope installed so the saved key is available.
7. **Pair again and register the saved key.** With the ring on the dock, reconnect in RingScope and accept the new iOS pairing prompt. In the current app, run **Check again** if needed. Once a completed check shows **Read with saved key**, open the sliders button and choose **Ring settings → Set up after a factory reset**. RingScope checks that the hardware matches. Tap **Register saved key** when prompted. This registers the previously saved key with the reset ring. It does not erase the ring. If this iPhone has no saved key and the ring is unclaimed, use **Set up this ring** instead.
8. **Verify a second sync.** We confirmed local authentication, read the battery and saved sensor events, then wore the ring and reconnected. Later, we accepted Apple’s one-time accessory migration for background access. That preserved the key and history. New installations use the accessory picker directly on supported iOS versions.

### Recording after setup

We verified automatic daytime and resting heart rate, then enabled workout heart rate, step tracking, overnight blood oxygen and optical pulse recording in **Ring settings**. Optional switches depend on the firmware. We turned on **Auto-sync every minute**, **Sync while locked** and **Live heart rate**, then allowed notifications for the 20% battery alert. These options are independent of pairing. See [Using the app](#using-the-app) for the controls and battery tradeoffs.

## Using the app

- **Refresh** at the top starts a sync. The same button cancels a running sync. During live monitoring it saves the latest records and restarts monitoring. Once paired, you can also leave **Auto-sync** on to read the ring roughly every minute while RingScope is open. A new run waits for the preceding run to finish. Reopening the app catches up on stored events. The iPhone may lock unless you turn on **Keep screen awake** for the current visit.
- Tap **Heart rate** or any signal to open its chart. Switch measurements with the Signal menu. Drag across a plot to inspect an interval. Select a range from 15 minutes to one year and use the arrows to page through earlier periods. The overview uses a recent pulse window and falls back to a longer range if necessary. Other dashboard rows summarize the last 24 hours, apart from the latest battery level. The Duo sidebar opens the same charts and remembers the selected period and recording while the display changes.
- Each small preview fits the recorded part of the day to its own width. A short session can use finer intervals. Bars combine adjacent intervals when needed. Tap the row for the full time axis and gaps between observations.
- On iPhone Duo, the dashboard’s [vertical toolbar](https://developer.apple.com/videos/play/tech-talks/111462/) puts sync and settings below the clock on the outer display and in open landscape. The four lower buttons jump to Overview, Activity, Overnight and Ring. The left sidebar shows readings alongside the metric names. In open portrait, use the upper-left control to show it. Selecting a metric dismisses the drawer.
- Under **Walking** or **Workouts**, start and end a manual session. Each action syncs, so wait for it to finish. This groups events between two confirmed checkpoints and adds your label locally. It does not force continuous measurement. You can only have one manual session open.
- In **Ring settings**, the recording section lists the ring’s daytime, workout and resting heart rate modes, blood oxygen and step tracking. Optional sensors appear when the ring advertises them. Switches request automatic recording or off. The app reads the mode before and after a change. This can affect battery life. Pausing phone sync leaves ring recording preferences alone.
- **Ring settings → 20% battery alert** uses local iPhone notifications. Allow notifications when asked. The first authenticated reading at or below 20% triggers one alert, including if the level skips from 21% to 19%. The next reading above 20% clears the warning and rearms it. Background delays or a disconnected ring can delay the alert.
- Wear the ring overnight and open RingScope in the morning. If a sync is partial, the next sync continues from the last saved page. The ring has finite storage, so sync regularly.

## Recording, background sync and gaps

The ring records its own sensor history even when the phone app has stopped. On the enrolled Ring 4, a 121-second test with RingScope terminated yielded 13 stored records. Motion, paired gait inputs and temperature were present. The ring produced no heart-rate packets during that window.

**Live heart rate** is in Ring settings. It requires Auto-sync, a fresh battery reading above 20%, the enrolled ring, and automatic daytime HR with no active subscriber. In the foreground, RingScope requests [connected live readings](https://github.com/Th0rgal/open_oura/blob/main/docs/data-recovery-map.md), checks for saved records about every 13 seconds and renews the request. It can check battery and cached exercise HR during a live connection. It retries a silent stream, releases the subscription and verifies automatic mode when ending a normal session. If Bluetooth drops, cleanup is best effort. The switch stops extra measurement requests. Sustained use can drain the ring faster.

The Live number is the median of up to five recent valid beat intervals converted to bpm. It expires after six seconds without a valid beat. The chart uses timestamped ring history, including beats the ring saves during the live connection. Live previews and cached replies never count as additional samples on the main heart chart. RingScope leaves periods with no reliable readings blank. [Oura describes](https://support.ouraring.com/hc/en-us/articles/4410651298963-Live-Heart-Rate) motion and optical signal quality as limits on live measurements. Workout intensity and frequency peaks are separate from pulse.

To collect data in the background, turn on **Auto-sync** and **Sync while locked** under the sliders button. Leave Bluetooth on. Use the side button to lock the phone or switch to another app. After a restart, unlock once and open RingScope. There is no need to leave the screen awake.

- In the foreground, the app checks roughly every minute and repeats the last two minutes of history. Returning to the app rechecks five minutes plus everything since the last checkpoint. The repeat interval can recover late packets. Repeated data is deduplicated.
- In the background, the app requests a [delayed Bluetooth connection](https://developer.apple.com/documentation/corebluetooth/cbconnectperipheraloptionstartdelaykey) to the same saved peripheral. With Live heart rate enabled and battery above 20%, the target is three minutes between checks. Otherwise the normal delay is 15 minutes. The app also requests an iOS background refresh. iOS [controls the timing](https://developer.apple.com/documentation/backgroundtasks/bgtaskrequest/earliestbegindate). Range, Bluetooth availability and suspension can delay or prevent an attempt.
- A background connection verifies the ring, authenticates, checks the battery, then reads up to 16 history pages. If the battery request takes more than two seconds, the worker proceeds to history. With Live heart rate enabled, a quick, complete read without a new pulse in the latest 45 seconds can trigger a brief live measurement. The worker requests up to six accepted beats or about 20 seconds, restores automatic mode, then requests the saved events again. It never registers keys, changes recording preferences or sets the ring clock.
- On iOS 18 and later, RingScope uses [Apple’s accessory picker](https://developer.apple.com/documentation/accessorysetupkit/discovering-and-configuring-accessories) for new rings and migrates an existing ring by its saved Bluetooth identifier. This preserves the separate RingScope key and history. If prompted, select your existing ring.
- On iOS 26 and later, [Apple allows Bluetooth relaunch after a swipe-away](https://developer.apple.com/documentation/technotes/tn3115-bluetooth-state-restoration-app-relaunch-rules) for accessories set up this way. An outstanding Bluetooth request must produce an event. RingScope uses [Core Bluetooth restoration](https://developer.apple.com/documentation/corebluetooth/central-manager-state-restoration-options) for its background connection. The ability to wake depends on the system and the ring. Leave the app in the switcher for the most reliable checks. If one is missed, reopening recovers readings retained on the ring.
- **Ring settings** shows Background App Refresh availability and the last successful background check. For additional sync opportunities check **Settings → General → Background App Refresh → RingScope**. Background App Refresh alone cannot ensure updates after a swipe-away.

### Device verification

On the Ring 4 and iOS 27.3, two consecutive 35-second test requests each saved a page and a battery reading with the phone locked. After the user reported removing the app card, a full 15-minute request completed with the phone locked, saved four pages and a battery reading, then queued another 15-minute connection. The process ID remained the same during that interval.

In a separate test, the developer tools terminated the running process with a Bluetooth request pending. The process was confirmed absent. iOS launched a new process for the Bluetooth event, restored the saved ring, saved a page with a battery reading, and requested another connection. Reopening merged five new records from that page. These tests verify a background interval and a separate cold relaunch. iOS timing over a full day can vary.

## What the data means

The [event layouts](https://github.com/ringverse/protocol/blob/main/oura/events/EVENTS.md), [community event decoders](https://github.com/Th0rgal/open_oura/blob/main/crates/oura-protocol/src/events.rs) and [feature notes](https://github.com/Th0rgal/open_oura/blob/main/docs/ring-features.md) informed these interpretations. Firmware differences are possible. The dashboard describes observed signals, without assigning clinical meaning or an Oura score.

| View | What is graphed | Interpretation |
| --- | --- | --- |
| Heart rate | Accepted beat intervals, recorded HR, resting HR and optional RMSSD | Estimates use 60,000 divided by interval milliseconds. Green interval packets require quality code 1 and 300–2,000 ms. A cached reply can have no usable sample. |
| Walking | Estimated steps | Ring-only estimates use motion duration and activity intensity. The original feature packets remain available in Raw records. |
| Workouts | Exercise intensity in raw units, workout heart rate and trace packet counts | The workout heart rate chart uses the time the phone received each changed cached value. The ring may have measured it earlier. Traces contain frequency data and multiple packets can belong to one workout. |
| Sleep | Bedtime duration, resting heart rate, breathing, HRV, oxygen and motion | A bedtime window can include wake time. Sleep-related packets alone cannot establish sleep or sleep stages. Real overnight data remains to be verified on this ring. |
| Temperature | Ring temperature in °C | Includes measurements off the finger. These are sensor readings, with no body-temperature calibration. |
| Movement | Motion seconds and estimated metabolic equivalents | Hand movement counts. The activity scale is community-derived. |
| Battery | Battery percentage during foreground and background syncs | Uses the iPhone observation time. |
| Blood oxygen | Experimental overnight percentages | Also accessible through Sleep. A recording mode alone provides no measurement. |
| Optical pulse | Capture counts and a waveform for each decodable recording | Drag to inspect a sample in raw counts and use the arrows by its time to move between recordings. |
| Other sensors | Feature markers | Ambient, optical and related packets are available in the raw list. |
| Raw records | Saved events, feature markers and CSV or database export | Radio diagnostics are excluded. Original sensor payloads remain available for later analysis. |

Average plots weight by the number of usable samples. Total plots sum observed values. Empty periods stay empty. A comparison needs at least three populated bins in both windows. Check coverage before comparing totals, especially during the first days of use. The thin vertical marks on average plots show the within-bin range. A bin is centered on the time axis. The graph records packet times, without inventing individual beat timestamps.

## Optional sensor recordings

When the ring connects in the foreground, RingScope reads its [capability pages](https://github.com/Th0rgal/open_oura/blob/main/docs/horizon-ring3-protocol-cheatsheet.md) and requests the recording mode separately. An advertised capability means the firmware knows the feature. Automatic mode lets the ring decide when to record. Only the arrival of data confirms a measurement. A partial capability list does not expose optional switches.

**Optical pulse samples** requests additional automatic optical waveform recordings. [Community documentation](https://github.com/Th0rgal/open_oura/blob/main/docs/cva-cardiovascular-age.md) describes short overnight bursts. RingScope keeps received 0x81 payloads in Raw records. **Optical pulse** groups packets separated by less than two seconds into a recording, starting at the first packet’s estimated time. The experimental waveform uses signed 24-bit references and signed byte changes. The horizontal axis represents sample order. Partial recordings are flagged. The app makes no cardiovascular age or extra bpm estimates from these samples. Recording settings can affect battery life.

## Overnight oxygen

**Ring settings → Blood oxygen** reads the ring’s current recording mode. An explicit change requests automatic recording or off, then verifies the result. [Oura describes blood oxygen](https://support.ouraring.com/hc/en-us/articles/7328398760851-Blood-Oxygen-Sensing-SpO2) as a sleep feature using red and infrared light. Its app reports results after sleep periods longer than three hours. Enabling automatic recording on the ring does not guarantee that this firmware will send usable percentages to RingScope.

**Blood oxygen** charts experimental samples from 0x6F packets, keeping values from 1 through 100 after the header. RingScope preserves smoothed and related optical packets separately in raw history. Neither the cached reply nor raw optical ratios are treated as new percentage readings. [Community captures](https://github.com/iamrobertduda/noop/blob/main/docs/OURA_PROTOCOL.md) show uncertainty in calibration. The result is unsuitable for medical decisions.

## How estimated steps work

The Walking row shows the last 24 hours. The chart, completed sessions and daily report sum the same local estimate. RingScope uses no phone pedometer or HealthKit data. The ring supplies [paired gait features and motion summaries](https://github.com/Th0rgal/open_oura/blob/main/crates/oura-protocol/src/events.rs). [Oura describes its own algorithm](https://support.ouraring.com/hc/en-us/articles/360025576833-How-Oura-Measures-Steps-Activity) for identifying steps. The ring's feature records can appear during stationary activity, so counting those records would be misleading.

RingScope looks for two adjacent 30-second motion records, 26–34 seconds apart, supported by distinct pairs of step features. It uses the smaller of motion and low-intensity seconds in each record. It aligns each record with the corresponding minute of activity, even if that minute arrives later in a batch. Activity below 1.6 MET excludes a window. At 3 MET or above, it accepts partial windows down to 10 seconds of motion. Other windows, including those without an activity value, require 18 seconds. These are experimental filters.

As an initial pace estimate the model uses 100 steps/min up to 3 MET, plus 10 steps/min per additional MET up to 130 steps/min. [CADENCE-Adults](https://pmc.ncbi.nlm.nih.gov/articles/PMC7654058/) studied population cadence thresholds for activity intensity. Reversing that association to estimate steps is a heuristic. Ring activity levels are estimates too. The motion fields can saturate during steady walking, as described in [independent field tests](https://github.com/iamrobertduda/noop/blob/main/docs/OURA_PROTOCOL.md).

A confirmed counted walk can calibrate the local model. The per-ring step_calibration table keeps the tick bounds, baseline, count and reference intensity. The adjustment applies to moderate walking, tapers to zero one MET from the reference and caps estimates at 65 steps per 30 seconds. Calibration always starts from the original input records. One calibration walk cannot establish accuracy on another walk. Short walks, slow walking, carrying items and repetitive hand movements can all affect estimates.

Zero indicates no qualifying walking in covered windows. Blanks indicate insufficient evidence. An earlier estimate can change as delayed activity, a matching feature or a neighboring window arrives. Database version 3 backfills channel 17 from the existing records and preserves the original event bodies and other channels.

## Local storage and retrieval

The original packet body, type and 100 ms tick identify a record. **Times are estimates.** For the current ring, the first completed sync pairs the newest tick with the iPhone time. The same origin is applied to old and new data. Clock drift, a quiet ring, a clock reset or a new enrollment can invalidate that mapping. There is no automatic stitching across factory resets or tick wrap. Export before switching rings, resetting or removing the app.

The per-ring SQLite database is under Application Support/RingHistory with complete iOS file protection and backup exclusion. The device-only key is kept separately in Keychain. Exports omit the key. **Sync while locked** changes its access from unlocked-only to [after first unlock on this device](https://developer.apple.com/documentation/security/ksecattraccessibleafterfirstunlockthisdeviceonly). Switching it off restores the unlocked-only key policy. Turning off Auto-sync alone pauses scheduled checks without changing the key policy.

The background worker never opens the main database. Each completed page goes into a separate backup-excluded [protected-unless-open](https://developer.apple.com/documentation/foundation/fileprotectiontype/completeunlessopen) file. iOS allows creation while locked and requires unlock to reopen a closed file. On return, the app commits queued pages to SQLite before removing them. It checks the ring identity, deduplicates replays and keeps the earlier checkpoint if a page is missing.

- Each confirmed page and checkpoint commit together. Replaying the same data or two events at the same tick avoids duplicate insertion using the original packet identity. A foreground sync requests up to 64 pages of 128 events. No stored events are deleted from the ring.
- The numerical index retains totals, counts, lows and highs per signal and tick. SQLite queries only the relevant time ranges for charts. The main screen caches the latest 1,000 events. The detail pages can load older records. There is no automatic age-based pruning.
- **Source records & CSV** opens the packets for the selected chart. **Export CSV** saves the loaded records, with estimated UTC time, relative ticks, original bytes and any accepted bpm samples. Cached feature values use a separate observation time. Expand the record limit if needed.
- **Raw records → Export complete database** saves a consistent SQLite snapshot of all periods, including your manual labels. Choose **On My iPhone** to keep it local. The exported file contains sensitive readings and has no app-level encryption. Keep a separate protected copy periodically. Removing the app removes its local database. There is no in-app restore flow yet.
- For a daily report from an export, run the following from the project directory. The query uses the computer’s local time zone. The database is opened read-only.

```sh
sqlite3 -readonly -header -csv /path/to/RingScope.sqlite < Analysis/daily.sql > daily.csv
```

The schema version is stored in SQLite's `user_version`. The raw table is `records(tick, tag, body)`. The numerical index is `points(channel, tick, total, n, low, high)`. See [the daily query](Analysis/daily.sql) for channel IDs and units, [RingArchive](Shared/RingArchive.swift) for the schema and [Trends](Shared/Trends.swift) for decoders. The other tables hold the clock origin, sync state, counts, battery polls, cached heart readings and manual activity boundaries.

## Building and testing

Open RingScope.xcodeproj and choose the RingScope scheme and a physical iPhone with iOS 17 or newer. Keep the same signing team and bundle identifier when updating an enrolled installation. Build on top of the existing app to retain its history and Keychain access. Regenerate the project with `xcodegen generate` after changes to project.yml or the source file list.

For a first install, select your own development team under **Signing & Capabilities** and a bundle identifier you can sign. Select the paired iPhone as the run destination and press **Run**. Follow any trust or Developer Mode prompts on the phone. Then follow [Connect an Oura Ring 4](#connect-an-oura-ring-4). The simulator only supports preview data.

Run offline protocol, storage, trend, live subscription, timeout and step calibration tests from the repository root.

```sh
mkdir -p .build
xcrun swiftc Shared/*.swift Tests/main.swift -o .build/ring-tests
.build/ring-tests
```

The simulator-only Debug argument `-previewRing` supplies synthetic layout data. Preview data is never stored in the phone app. For a Debug device verification, `-checkRing` writes status, battery and aggregate counts to a local cache. It enables a 15-minute lifecycle trace across relaunches, including process numbers and connection outcomes. These diagnostics omit raw sensor payloads, ring identifiers and key material. `-testLocked` shortens the first background delay to 35 seconds. Add `-twoChecks` for a second short delay. Production builds use the normal schedule. The optional Mac tool `./check-ring --scan` checks for advertisements only. Avoid connecting another host while using the iPhone.

Direct Bluetooth reads were tested on an Oura Ring 4 with firmware 2.9.8. Authentication, stored beat intervals, movement, temperature, activity, paired gait features, exercise traces and intensity were observed. The protocol remains unofficial. Additional background is available in the [Bluetooth notes](https://github.com/ringverse/protocol/blob/main/oura/BLE.md), [sync documentation](https://github.com/Th0rgal/open_oura/blob/main/docs/sync-orchestration.md) and [Ring 4 setup report](https://github.com/ManiForoughi2/mellow/blob/main/GEN4_BRINGUP.md).
