# P147: FACT notifies you as you walk past a story

As of 25.12.2026. Concept for sign-off by Dairen. **Nothing of this is in the app**, only the rules exist as
unconnected code (section 10). Janek has decided the
points in section 1; the questions J354 to J358 in `fragen.md` are still open. The button is called
"Losspazieren" in German.

## 1. Decided by Janek

1. The lock screen shows the place and one sentence that makes curious. The resolution is in the story.
2. Whoever was really there may read and collect until midnight, with coins, even when tapping late.
3. Android may work differently from iPhone.
4. The feature is part of the first store release (E15).
5. Locking the phone is the normal case on both systems. There is no mode with a black screen.
6. The walk is free, without a fixed route. There is always one destination, the closest story the user has
   not seen yet, with the walking route to it. It changes as the user walks.
7. The phone vibrates only on arrival, never for a turn or a change of destination.
8. Every story counts. FACT does not pick "worthwhile" ones, only the user can know that.
9. Whoever opens stories keeps getting them. After about five notifications in a row without any reaction the
   phone stops vibrating and the stories are collected quietly. One tap turns it back on.
10. All notified stories stay in a list, and in the evening FACT reminds once, quietly.

Proposed, not confirmed by Janek yet: one consent in the introduction, after which a walk starts by itself
while the app is open; "quiet for today" on each notification; stories stay readable after midnight and only
the coins end.

## 2. What the user sees

One tap on the map starts a walk, without choices before it. The phone goes into the pocket and vibrates
shortly before a story. Tapping opens the full story. The lock screen shows the current destination without a
sound: place, rounded distance, street. No "left" or "right": in a calculation it was correct only 61 % of the
time. Tapping it opens the map with the route. The walk ends by button, at midnight, after three hours of sitting
still (proposal), or below 15 % battery. While the user sits in a café the location sleeps and wakes on movement.
If the system stops the walk, a notification says so.

Only one thing runs at a time: walk, guided tour, hunt or rally.

## 3. When a notification comes

Starting values. They come from a calculation with 356 artificial walks through Munich and an assumed GPS
error, nobody has walked them yet.

| Rule | Value |
|---|---|
| Pause after each notification | none, since every story counts (decided 25.12.2026) |
| Before the place | at most 45 seconds ahead, if the path passes within 30 m; below 20 m always |
| Only while moving | at least 80 m in the last 3 minutes, more with a bad position (section 10) |
| Walk for a minute first | at the start and after a ride (from 9 km/h) |
| Each spot once per walk | within 40 m; several stories at one spot give one notification |
| Quiet | after 5 in a row without a tap or opening the app; the number has to be tested with people |
| Uncertain fixes do not count | error above 50 m; a jump only after three fixes in a row |

The result without a pause: about 21 notifications an hour in the old town and 8 to 9 on all walks (with the
former pause of 3 minutes 13 and 7). The longest silence comes from missing places.

"Closest" needs damping, otherwise the destination jumps about 40 times an hour in the city centre. The pill
"next story" in today's app has no damping either (`pickNextFact`).

The decision is one pure Dart function without Flutter, tested with recorded walks. It belongs to a feature of
its own and reaches location, notifications and stories through ports.

## 4. What needs your sign-off

| Point | What | Recommendation |
|---|---|---|
| Package | `flutter_local_notifications`, behind a port | yes |
| iOS | background mode `location` with "while in use", a small Swift module for the session | yes |
| Android | a location service in Kotlin that keeps running while the phone is locked, with the current destination, its distance and the route to it. No spoken or vibrating turn directions. Which use case to declare has to be cleared with Google first | yes |
| Walking routes on the device | a footpath network per city, shipped with the city data, see section 9 | yes |
| Location | one shared stream for map and walk instead of two subscriptions | yes |
| Collecting late | a second way next to `collect_fact`, see section 5 | yes |
| D125 | field per story: normal, serious, serious without notification | yes |
| D126 | optional radius per place, so that large buildings count from their facade | yes |
| Build variants | the new permissions are not in a store build while the feature is off | yes |

## 5. Collecting late

`collect_fact` accepts a fix for 30 seconds. For the walk the device keeps one fix per story, taken within
50 m, and sends it only when the user taps. Proposal for the server:

- a separate function, so that the strict rule for collecting on the spot stays as it is;
- accepted until midnight in the time zone of the city, with the same limits for distance and accuracy;
- the same operation key as today, so that a repeated request pays only once;
- a story collected this way counts and pays like any other.

`record_offline_collection` is not enough for this. It takes no location and never pays, and it writes a row
with `origin = 'offline_note'`. Two cases need a rule: a walk without network must not end in such a row, and a
story that already has one should still pay once when a valid fix for it arrives. Recommendation: yes, pay once.

**Open risk:** the device could invent such a fix. That is true for `collect_fact` too, but here the time
window is hours instead of seconds. A daily limit and a check that the fixes of one day fit walking speed
would catch simple abuse. Please say what you want to see before this goes live.

## 6. Serious places

Places of persecution, murder or mourning are told, not played. The notification is factual, graves and
cemeteries send none. Coins are credited quietly, without animation. No puzzle, no hunt, no rally. The field
D125 controls all of this and must stay editable after publishing, because a missed mark has to be corrected
on the same day.

## 7. Privacy

The path is not stored. No location leaves the phone for the notifications. Only collecting late sends the one
kept fix, like collecting on the spot does today. The privacy texts and the store texts change before the
release, because "never in the background" is no longer true.

## 8. Not known yet

- Whether real phones stay awake in the pocket. A throwaway test app ran on the emulator (Android 17, walks in real
  time): with the screen off, after "back", after swiping the app away and in battery saver it stayed awake, and the
  notifications came about 30 seconds before the place. Samsung, Pixel and iPhone are missing.
- Battery use, and whether people feel the vibration.
- How often a notification is about the wrong street. The calculation says about every 14th is for a place
  the person never came within 50 m of. With worse GPS it is every sixth.

What the test app taught for the build: location belongs into a Kotlin service of its own; old notifications are
withdrawn, because Android stacks them and one tap removed them all; collapsed, only about 45 characters are visible;
geofencing alone reported none of 26 places on the emulator, which could not test it fairly.

## 9. Walking routes on the device (proposal)

A new route at every change of destination cannot come from openrouteservice: 1,000 people walking for two hours
with 20 requests an hour are 40,000 requests, the free plan has about 2,000 a day for everybody together.

Calculated on 25.12.2026 with 120 artificial strolls of one hour through the inner city of Munich (23 km², 696 km of
paths, 296 places) and the rules from section 10, on a PC. No phone, no real walk.

| | Beeline | Footpath on the device |
|---|---|---|
| Shown distance is wrong by (median / 90th value) | 87 / 262 m | 8 / 25 m |
| Changes of destination an hour, of these straight back, if it picked the destination | 16.3 / 0.5 | 17.7 / 2.6 |
| Real way to the destination, median | 261 m | 241 m |

- **The destination stays the nearest by beeline.** In 28 % of the spots another story is nearer on foot, but clearly
  nearer (over 50 m and at most half as far) only in 1.2 %. Choosing by footpath saves 20 m and jumps more.
- **Distance and line come from the footpath**, rounded ("about 250 m"). The way is 1.5 times the beeline in the
  median and 2.7 times at the 90th value, so a beeline misleads.
- **Cost:** under 0.1 ms per route on a PC, so it can run at every fix. 91 KB compressed and 2 MB of memory for the test
  area, estimated 1.2 MB and up to 27 MB for all of Munich. Battery and speed on a phone are not measured.
- **Wrong side of a block or stream:** 7 % at 20 m of GPS error, 13 % at 30 m. Remembering the last position helps.
- No request, no cost per user, works without network, and no location leaves the phone for the route.
- `walking-route` stays for the guided tour until this has proven itself.

**The network itself is the risk, not the calculation.** The first extract missed two bridges over the Isar
(Brudermühlbrücke, Wittelsbacherbrücke), which gave detours of 2 to 4 km that do not exist. Whoever builds the file must
include `footway=sidewalk` and `crossing`, drop indoor and private ways and underground levels, and check fixed pairs
across every bridge. Fences and gates closed at night are not in the data we asked for.

**Please say (D130):**
1. One file per city in storage, not in the app? Recommendation: yes, otherwise each new city needs a store update.
2. Built by a script every three months, released only after the bridge check? Recommendation: yes.
3. An access point per story (19 % of the places lie almost equally close to two paths)? Recommendation: later, with D126.

The file is a derived database under the ODbL: it carries the licence notice and has to be available free of charge.
Stories never go into it.

## 10. The rules in code

Built on 25.12.2026 in `lib/features/walk/domain/`, connected to nothing: no location, no notification, no
storage, no screen. `WalkState.after(event, clock)` returns the new state and at most one notice. Events bring
their own time. Every value from section 3 is one named constant, its reason stands next to it.

Same artificial walks through Munich as in section 3 (104 of the 332 walks on foot, for the old town 12), with 75
seconds of reading after 70 % of the notices:

| | Before | First version | After the review |
|---|---|---|---|
| Notices an hour, old town | about 21 | 18 | 19 |
| Notices an hour, all walks | 8 to 9 | 9 | 9.5 |
| Never within 50 m of the place, all walks | every 14th | every 11th | every 13th |
| Never within 50 m, old town | | every 25th | every 22nd |
| Changes of destination an hour, old town, no damping | about 40 | 45 | 44 |
| The same with damping, before the rule below | not decided | 17, of these 1 to 2 straight back | 16, of these 1 straight back |
| Notices during the museum visits, all together | | 15 | 1 |

- **The 21 counted places within 30 m of the path**, without the rules "only while moving" and "walk for a minute
  first". After reading for 75 seconds the first of them keeps FACT silent for a moment. The earlier calculation
  without its pause gives 18.5 on the same walks, so both versions agree.
- **More wrong notices** come from dropping the pause: more of them now come the full 45 seconds ahead.
- **Damping:** another story has to be 25 m closer. The pill on the map uses the same (`nextFactLeadInMeters`).
- **24 % of the notices in the old town come less than 30 seconds after the one before.** This
  follows from having no pause.

**Moving is measured against the reported error** (review of 25.12.2026). With a fixed 80 m, people with bad
reception went for a walk while sitting. Now it takes 80 m and at least five times the reported error, in three
minutes instead of two. In the first two rows the scatter is 12, 18 and 25 m, the device reports 16, 23 and 33 m:

| Artificial old town | Fixed 80 m in 2 minutes | Now |
|---|---|---|
| Sitting: counted as moving, times an hour | 0.01 / 2.2 / 13 | 0.01 / 0.01 / 0 |
| Walking at 1.2 m/s: notices an hour | 23 / 26 / 23 | 23 / 26 / 17 |
| Walking at 0.5 m/s: notices an hour, good reception | 0 to 1 | 6 to 7 |
| at 0.6 m/s | 3 to 6 | 9 to 10 |
| at 0.7 m/s | 7 to 9 | 10 to 12 |

- So older people and parents with a small child do get notices, and a café stays silent from the third minute on.
- Strolling through a small museum for 75 minutes gives 0.5 to 0.7 notices with good reception (before 0.3 to 0.5)
  and 0.4 to 0.6 with bad reception (before 1.7 to 3.2).
- The price: with very bad reception a quarter of the notices is lost, and after sitting down a notice can come for
  up to three minutes instead of two.
- With bad reception about every fourth notice in this artificial town is for a place the user never comes near,
  before and after. These rules do not change that.

**The end does not depend on moving.** `satStill` comes three hours after the user was last more than 200 m away from
the spot before, no matter how slowly. Sitting for three hours ended 40 of 40 walks, up to the largest error that
still counts. The spot is only in memory, never saved.

**The reported place stays the destination** (proposal of the lead, 25.12.2026, not decided by Janek). The first
story of a notice becomes the destination, also for a quiet notice. It stays until the user is there (20 m) or has
passed it or turned away (25 m further than the closest point), at least 30 seconds and at most three minutes. A new
notice takes over at once, collecting the story ends it. This is `WalkApproach`; it is saved, so a restart on the way
does not change it. Measured on the 104 walks, 4 of them in the old town:

| | Destination moves on at once | Reported place stays |
|---|---|---|
| Reported place is the destination when it vibrates | 0 % | 100 % |
| and until the user is there or the next notice comes | 27 %, old town 30 % | 86 %, old town 86 % |
| All changes of destination an hour, with notice and arrival | 21, old town 26 | 24, old town 37 |
| Of these between two open stories | 15, old town 17 | 13, old town 12 |
| Place was already the destination before its notice | 66 %, old town 50 % | 49 %, old town 34 % |
| and for at least 30 seconds | 41 %, old town 22 % | 31 %, old town 17 % |

The left column is from the first version, the right one from after the review.

- With a limit of two minutes every fifth place is gone before the user arrives, with three every seventh, mostly
  because people stop to read on the way. Five minutes change little.
- The price is the last two rows: while one place is still shown, the next one cannot be announced. **In the old town
  two of three notices are for a place that was not the destination before.** Every story counts (point 8 in section 1)
  and there is one destination (point 6), so FACT also reports what lies beside the way. A request to Google that
  speaks of arriving at the destination has to say so, and needs these numbers instead of 53 to 60 %.

What the app has to provide: a fix every 5 to 10 seconds, also while standing. After more than a minute without
one, 80 m have to be walked again. **Event times come from one clock, and events arrive in order.** The day knows its
start and its end. An event up to two hours before the start is a late one or a clock set back by an hour: nothing is
lost, but "quiet for today" and the reminder no longer count for the new day. An event even earlier means that the
clock was wrong before, and a new day begins with an empty list. A single event dated tomorrow also ends the day.
`WalkTimePassed` every few minutes and on resume, otherwise a walk with a sleeping location never ends.
`WalkAppOpened` also for each notice while the app is in front, otherwise it goes quiet while somebody is looking at
the map.

Saving: the path itself is not in the saved state (section 7). After the system has stopped the app, the first
minute and the 80 m start again. In the tests that costs few notices and none comes twice.

Not decided, the code takes the first option:

- The list knows who was notified, not who was really there. For collecting and for the evening reminder it needs
  the kept fix from section 5.
- The list ends at midnight. Whoever wants stories to stay readable has to keep the old day.
- Cities have no time zone field. `WalkCityClock` takes the offset and is only right for Europe.
- `extentInMeters` waits for D126 and is 0 until then.
