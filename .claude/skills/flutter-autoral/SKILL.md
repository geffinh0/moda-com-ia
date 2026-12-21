---
name: flutter-autoral
description: Create original, experimental and production-quality Flutter interfaces for Personal Stylist AI. Use for visual direction, custom rendering, interaction design, animation, visual prototyping, design critique and Flutter implementation.
---

# Flutter Autoral — Digital Couture

Use this skill whenever you design, critique or build any Flutter screen,
component, animation or visual experiment for Personal Stylist AI (`app/`) or
for the Couture Lab (`lab/couture_lab/`) — including "small" visual changes,
because the small ones are where template habits creep in.

Flutter is a rendering engine, not a widget catalog. The product is a personal
stylist: clothes, bodies of every size, colour, weather, occasions. The
interface should feel made for *that*, not for any app.

## Before touching code

1. **Read the decisions already made.** `docs/design/DIGITAL_COUTURE_ART_DIRECTION.md`
   (chosen direction), `docs/design/DESIGN_SYSTEM.md` (tokens/components),
   `docs/lab/EXPERIMENT_RESULTS.md` (what was tried, kept, discarded and why).
   Do not re-run a discarded experiment without a new reason.
2. **Name the job of the screen** in one sentence from the user's side
   ("decide what to wear in 30 seconds", "find the piece I forgot I own").
3. **Name the one memorable decision** for this screen: a composition, a
   gesture, a transition or a rendering effect. Exactly one gets the boldness;
   everything around it stays quiet.
4. **Only then pick widgets.** Conventional widgets (`Scaffold`, `ListView`,
   `TextField`, `Navigator`) are infrastructure and are fine; they must not
   become the identity.

## The 15 guidelines

1. **Material is not the identity.** Use Material/Cupertino as plumbing
   (text input, focus, semantics, routing). Visual identity comes from the
   Couture tokens, composition and motion. Never ship an un-themed default
   `AppBar` + `BottomNavigationBar` + `Card` stack as a finished screen.
2. **Don't start from widgets.** Start from the content and the user's job;
   sketch the composition in ASCII or words; then decide what renders it.
3. **Research before designing.** Look at real references (fashion
   editorials, lookbooks, archive/museum catalogues, tailoring patterns,
   fitting-room tools — not just other apps). Record sources honestly in
   `docs/design/VISUAL_RESEARCH.md`; say when a site was login-walled or
   unreachable. Never copy a reference's layout, artwork or code.
4. **Explore distinct concepts.** For any significant screen, draft at least
   two concepts that differ in *metaphor, hierarchy, navigation or
   interaction* — not just colour. A palette swap is not a second concept.
5. **Compose originally.** Prefer overlap, asymmetric weight, scale contrast,
   the garment as hero, negative space, editorial rhythm. Avoid identical
   repeated cards, uniform grids, chips-on-everything, ListTile stacks.
6. **CustomPainter when it earns its place** — when the thing being drawn has
   no widget equivalent (a garment silhouette, a colour wheel with
   uncertainty, a measuring tape, a pattern-cutting grid). Implement
   `shouldRepaint` precisely, pass `repaint:` listenables instead of
   rebuilding, wrap animated paint in `RepaintBoundary`.
7. **Shaders and custom rendering are experiments first.** Prototype them in
   the Couture Lab, measure, document, and only then promote. See
   `references/rendering.md` for the rules (program caching, no shaders in
   scrolling lists, static fallback, reduced-motion, web/Skia limits).
8. **Gesture-led interaction.** Where a direct manipulation is clearer than a
   button (swap a piece by dragging, fan through looks, scrub a palette),
   use it — and always provide an equivalent tap/semantic action. A gesture
   is never the only path.
9. **Purposeful motion.** Motion answers a user action or explains a change
   of state (a piece leaving the look, a look being saved). One orchestrated
   moment per screen beats scattered entrance effects. Durations from the
   motion tokens; respect `MediaQuery.disableAnimations`.
10. **Performance is part of the design.** 60 fps target on a mid/low
    Android; no layout work in `paint`; no `Opacity` on large animated
    subtrees (use `FadeTransition`/alpha in paint); `const` where possible;
    images decoded at display size (`cacheWidth`).
11. **Design for entry-level Android.** 360×640 dp, 2–3 GB RAM, GPU that
    hates big blurs and full-screen shaders. Check the smallest layout first;
    text scale 1.3 must not break the screen.
12. **Review through screenshots.** Build, render (Flutter web + Playwright
    is available here), look at the result at phone size, critique it with
    the rubric in `references/review.md`, fix, re-shoot. A claim of "done"
    needs a screenshot you actually looked at.
13. **Record decisions.** Every non-obvious choice (a new component, a
    dropped experiment, a dependency, a deviation from the palette) gets a
    short entry in the relevant doc under `docs/design/`, `docs/engineering/`
    or `docs/lab/` — what, why, alternative rejected.
14. **Don't repeat yourself visually.** If two screens solve their hero the
    same way, one of them is wrong. Check the component catalog before
    inventing, and check the other screens before reusing.
15. **Preserve what works.** Auth, API contracts, routes (`go_router`),
    Riverpod providers, permissions, consent flows, business rules and
    existing tests stay intact. Visual work never migrates state or routing
    "for aesthetics". No broad reorganisation without the user's approval.

## Creative freedom and judgement

These are heuristics, not rules. Choose conventional or experimental per case,
weighing UX, quality, accessibility, performance, maintainability and the
Digital Couture identity. A standard pattern is the right answer when people
need speed and certainty (forms, settings, consent, errors). Be creative, not
rebellious for the sake of being different: an experiment that is harder to
use, slower, or inaccessible is a failed experiment, however striking.

## Digital Couture identity — the traps to avoid

The base palette (Obsidian `#171916`, Deep Forest `#183B30`, Couture Green
`#285644`, Bone `#F1EBDD`, Chalk `#FBF9F4`, Stone `#D8D1C4`, Taupe `#8B8175`,
Antique Brass `#A88758`, Terracotta `#A65F48`, Dark Surface `#20231F`) sits
dangerously close to the most common generated look: *cream background +
high-contrast serif display + terracotta accent*. Counter it deliberately:

- Lead with the deep tones (Obsidian / Deep Forest / Dark Surface) or with
  the garment photo itself; use Bone/Chalk as paper, not as wallpaper.
- Antique Brass is a hairline/marking colour (a tailor's chalk line, a
  measuring mark), not a button fill. Terracotta is reserved for warnings
  and "out of the look", not decoration.
- Serif only for display moments (look names, the date, a single headline).
  UI text, numbers, sizes and labels in the sans.
- No tracked ALL-CAPS eyebrows above every heading, no `A · B · C` meta
  strings, no `→` glued to buttons, no 01/02/03 markers unless the content is
  a real sequence, no identical rounded cards with the same soft shadow.
  The middle dot is the habit that survives longest (it slipped into skill
  test outputs: "Casaco · Verão", "Peça arquivada · Desfazer"). Put two
  facts on two lines, or in two styles, or turn one into a control
  (a snackbar *action*, not a dot-joined string).
- Write copy in plain Brazilian Portuguese from the user's side; errors say
  what happened and what to do; never invent sizes, measurements or
  colour-analysis certainty.

## Tokens: names in this skill vs names in code

Until the Couture tokens land in `app/lib/design/` (Phase 4, after the
direction is chosen), the app still uses `AppColors` from the MVP. Map, don't
rename: Obsidian/Dark Surface ≈ `charcoal`, Deep Forest ≈ `deepForest`,
Couture Green ≈ `forest`, Bone/Chalk ≈ `ivory`/`paper`, Taupe ≈ `muted`,
Terracotta ≈ `clayDeep`; Antique Brass has no MVP equivalent yet. Say which
names you used. The Couture Lab (`lab/couture_lab/lib/couture/tokens.dart`)
already has the full palette.

## Inclusive, honest content

Bodies of every size are the default, not a variant. Never infer gender,
health or body traits from a photo. Show uncertainty where the model is
uncertain (colour analysis, fit) instead of a confident fake. Sizing only from
charts with provenance.

## Accessibility for custom components

Any `CustomPaint`, gesture surface or shader-backed widget needs: a
`Semantics` label/value/actions, a tap alternative to every gesture, hit
targets ≥ 48 dp, contrast ≥ 4.5:1 for text (3:1 for large text and UI
marks), focus order that matches reading order, and a reduced-motion path.

## Where things live

- Design tokens and components: `app/lib/design/` (`tokens.dart`,
  `theme.dart`, `components/`). New Couture components go in
  `app/lib/design/couture/` and are added to
  `docs/design/COMPONENT_CATALOG.md`.
- Experiments: `lab/couture_lab/` (independent Flutter project; never
  imported by the app). Promote by re-implementing cleanly, not by copying a
  prototype wholesale.
- Before adding a dependency: license, maintenance, size, transitive deps,
  web support, alternative — recorded in
  `docs/engineering/DEPENDENCY_EVALUATION.md`.

## Reference files

- `references/review.md` — visual QA rubric (weighted) and the nine critique
  questions; read before declaring any screen finished.
- `references/rendering.md` — CustomPainter, shader, gesture and animation
  rules with the Flutter API specifics that bite.
