# Office diorama: design brief and art prompts

Status: DRAFT (2026-12-07). Direction from the PO; nothing built. Rules stay as in `plutocracy-mve-spec-v2.md`.
Front end and art: Gemini (`ui-contract.md`). Game data and rules: Claude.

## 1. Direction

- Pixel-art isometric diorama (flat layers that look 3D), pixel characters, tappable objects instead of scrolling lists.
- Portrait and landscape, following how the phone is held.
- Rooms upgrade as the player grows. Upgrades are cosmetic first; features are added one at a time.
- A plain list view stays available for large text and VoiceOver.

## 2. Rooms and objects

| Place | Object or character | Game screen behind it |
|---|---|---|
| Office | Whiteboard | Cash, debt, net worth, risk meter, firm values and market share |
| Office | Computer | Firm stances |
| Office | Folders | The four firms (buy seats) |
| Office | Phone | Political offices (lobby, capture, retainers) |
| Office | Newspaper | The quarter's event card |
| Office | Wall calendar | End finance, advance quarter, quarter summary |
| Bank | Banker at the desk | Borrow, repay, credit limit, interest |
| Company boardroom | Rival executives | Buying seats and control of a firm |
| Political room | Regulator, Attorney General, Senate Chair | Lobby, capture, reinforce, office powers |

The engine has **no negotiation mechanic**. The two meeting rooms first dress up existing actions; real back-and-forth
talks are a later feature.

## 3. Tiers (proposed, not tuned)

| Tier | Office | Bank | Net worth to reach |
|---|---|---|---|
| 1 | Cramped back room | Neighbourhood credit union | start (about $52M) |
| 2 | Proper office | City commercial bank | $75M |
| 3 | Executive suite | Investment bank | $120M |
| 4 | Penthouse | Private bank vault lounge | $170M |

A tier reached is kept for the rest of the run.

**Bank perks (better rates, more credit) change balance, so they are not in the first version.** Today credit already
grows with asset worth (59.82% of collateral) and interest is 4% a quarter, 6% under high risk. A later perk must keep
the lending ratio below the 70% forced-sale rate (spec section 6.6) and pass the balance checks again.

## 4. The risk meter's name

The PO chose **Antitrust Risk** (shown as "Risk" where space is tight). Display name only; rules, code and spec still
say "Heat".

## 5. How to use the prompts

1. Run prompt A first and iterate until you like it. That image is the **style reference**.
2. For every later prompt: attach the style reference, then paste the style block followed by the prompt.
3. Generate one asset per request.
4. Image tools often miss exact pixel grids and true transparency. Check each asset; downscale with nearest-neighbour,
   remove backgrounds by hand if needed. If rooms drift in style, that is the point to hire a pixel artist.

### Style block (paste before every prompt)

```text
Style: detailed pixel art, 2:1 isometric view, same camera angle and scale as the attached reference. Crisp hard-edged
pixels, no anti-aliasing, no blur, no gradients, limited palette of about 32 colours: deep navy, walnut brown, brass,
cream, muted teal, with red used only for warnings. Warm light from the upper left. Mood: a quietly powerful, slightly
shady business dynasty; wry, not cartoonish. No text, letters, numbers or logos anywhere. No real people, brands, flags
or political party symbols.
```

### A. Style reference (office, tier 2)

```text
A small corporate office as an isometric cutaway diorama with two walls and a floor, on a plain flat magenta
background. Include, clearly separated and not overlapping: a large blank whiteboard on the back wall, a desk with a
computer monitor with a blank screen, a desk telephone, a stack of manila folders, a folded newspaper, and a blank wall
calendar. A chair for the owner. Keep all important objects inside the central square of the image, with spare wall and
floor around it so it can be cropped to tall or wide. Square image.
```

### B. Office tiers (same layout, same object positions as A)

```text
B1. The same room layout and object positions as the reference, downgraded to a cramped back-room office: peeling
paint, a single bare bulb, a folding desk, an old boxy monitor, a rotary phone, a small scratched whiteboard, cardboard
boxes in the corner.
```
```text
B3. The same layout and object positions, upgraded to an executive suite: wood panelling, a large walnut desk, twin
monitors, a leather chair, a city view window, framed abstract art, a drinks cabinet.
```
```text
B4. The same layout and object positions, upgraded to a penthouse command office: floor-to-ceiling windows over a night
skyline, marble and brass, a sculpture, a glass whiteboard, a sleek curved monitor, a gold desk phone.
```

### C. Tappable objects (one image each, per tier)

```text
A single [whiteboard | computer monitor | desk telephone | stack of folders | folded newspaper | wall calendar] exactly
as it appears in the attached office, alone, centred, on a plain flat magenta background, no floor or shadow.
```
```text
The same object with a bright brass outline to show it is selected. Change nothing else.
```
```text
The same desk telephone ringing: handset lifted slightly with three small motion marks.
```

### D. Characters (sprite sheets)

```text
Pixel art character sprite sheet on a flat magenta background, same isometric style: 4 frames in one row (idle breathing,
idle blink, talking mouth open, gesturing), identical size and position in every frame. Character: [description].
```

Descriptions, one request each:
- The owner: sharp dark suit, calm, seen from behind at three-quarters.
- The banker, tier 1: friendly, cardigan, reading glasses.
- The banker, tier 4: immaculate three-piece suit, white gloves, discreet.
- Rival executive 1: older industrialist, heavy build, pinstripes.
- Rival executive 2: young tech founder, hoodie under a blazer.
- Rival executive 3: severe, silver bob, charcoal suit.
- Industry Regulator: tired civil servant with a lanyard and a binder.
- Attorney General: upright, stern, dark robe-like coat, case file.
- Senate Chair: polished veteran politician, broad smile, rosette-free lapel pin.

### E. Banks

```text
An isometric cutaway diorama of a [E1 modest neighbourhood credit union with a laminate counter and a potted plant |
E2 city commercial bank with a stone counter and brass rails | E3 investment bank office with dark glass, a long desk
and blank wall screens | E4 private bank lounge with leather armchairs and a half-open round vault door]. One desk
where a banker sits, one chair for the client. Same camera and framing as the office. Square image, magenta background.
```

### F. Company boardroom

```text
An isometric cutaway diorama of a corporate boardroom: a long oval table, six high-backed chairs, a blank presentation
screen, water glasses and closed folders, cool daylight from tall windows. Competitive, formal. Square image, magenta
background.
```

### G. Political meeting room

```text
An isometric cutaway diorama of a private back room for political dealings: a low round table, three deep leather
armchairs, a green banker's lamp, heavy curtains, a closed door, cigar-lounge dimness with warm pools of light.
Clearly different from the corporate boardroom. Square image, magenta background.
```

### H. Risk meter

```text
Pixel art wall-mounted analogue gauge with a blank dial, in four states in one row: calm (needle low, teal), watched
(needle quarter way, amber light), under investigation (needle high, red light), indicted (needle at maximum, cracked
glass). Identical size and position. Magenta background.
```

## 6. Backend work this needs (Claude)

1. Office and bank tier, with the highest tier reached in the run, exposed to the screens.
2. Quarter-by-quarter history (net worth, firm values, market share) for the whiteboard charts. Not provided today.
3. Display rename to "Antitrust Risk" (done).
4. Later, one at a time with rebalancing: bank perks, per-tier features, negotiations.

## 7. Build order

1. Style reference (prompt A) approved by the PO.
2. One-screen prototype: tier 2 office with tappable objects, portrait and landscape.
3. Backend items 1-3.
4. Remaining rooms, tiers and characters.
5. Features from item 4, after the playtest.
