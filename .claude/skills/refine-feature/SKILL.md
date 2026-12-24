---
name: refine-feature
description: Refine a FACT feature or plan until nothing is left silently assumed. Use before building a new feature, when a plan has gaps, contradictions or undecided cases, or when a builder hits a question the plan does not answer.
---

# Refine Feature

Input: `$ARGUMENTS` (a plan document `docs/rebuild/nv1-*.md`, a feature name, or the open point a builder hit).

The result is a plan a builder can follow without guessing: every state has a behavior, every rule has a number, every
behavior has a test. You change the plan document, not the app.

A new flow or a new look needs a sketch Janek has approved (decision E10 in `docs/rebuild/queue.md`). Without one, stop:
build a clickable sketch with two or three variants and ask for the choice first. The plan links the approved sketch and
names the variant. Where sketch and prototype disagree, the sketch wins.

Load `mattpocock-skills:grilling` for the design tree and `mattpocock-skills:domain-modeling` for the terms.

## 1. Collect the ground truth

Read the plan, the prototype code it cites, the existing app code it reuses, the server contracts it calls and the
decisions in `docs/rebuild/fragen.md`. Spot-check at least five claims of the plan against the source. A plan with one
wrong claim gets all its claims checked.

## 2. Walk every cell

Build the table **action x situation**. Actions are everything a person or the server can do in the feature. Every cell
gets one of: behavior, "cannot happen, because …", or an open question. An empty cell is a gap.

| Group | Situations |
|---|---|
| Person | guest, account, new account, blocked by someone, account deleted, editor, minor |
| Device | app killed, background, rotated, clock wrong, storage full, old app version, second device, 320 dp, font 3.0, screen reader, reduced motion, dark mode |
| Network | none at start, lost in the middle of a write, slow, answer lost after the server committed, server refuses, server in maintenance |
| Location | denied, revoked in the middle, inaccurate, jumping, faked, far away |
| Data | none, one, very many, archived in the meantime, changed in the meantime, missing translation, very long text, missing picture |
| Time | twice at once, out of order, expired, midnight, time zone change, much later |
| Abuse | repeated for coins, changed client, other person's id, spam, offensive content, scraping |
| Life cycle | first use, resume, cancel at every step, sign in midway, sign out midway, switch turned off with data left behind |

## 3. Check the logic

- State machine: list the states and the allowed transitions. Is there a state without a way out? Can two be true at once?
- Money: which command grants coins, what makes it happen only once, who decides the amount?
- Every number (limit, distance, time, price): where does it come from, and what happens exactly at the limit?
- Every promise in a text: does the app keep it in all cells?
- Neighbors: map, hunt, tour, daily story, travel book, profile, moderation, deletion, sharing. What changes there?

## 4. Grill

Attack the plan as six people: critical product owner, cheating player, parent, data protection officer, Dairen as owner
of the database, store reviewer. Answer from evidence. Repeat until a full round brings no new gap.

Decisions follow the recommendation by default. Only these go to a human, each with options, consequences and one
recommendation: everything on Level 3 and 4 of `docs/ai/escalation.md`, money, legal wording, new personal data, and
taste questions no document answers. Questions for Janek (`J`) and Dairen (`D`) go into the plan's last section.

## 5. Turn it into tests

Every cell with a behavior gets a line in the plan's test list: `given / when / then`, the seam it is tested at, and the
package that builds it. Behavior that no test can prove gets a line in the manual list for the emulator or a real phone.

## Done when

- no empty cell, and "cannot happen" has a reason in the code or the contract;
- every rule has a number and a source;
- every behavior is in the test list or the manual list;
- the last grilling round found nothing new;
- what is left open is a real decision with a recommendation, and the packages that do not depend on it can start.

Report the gaps you found, what you decided and why, and what is left for a human.
