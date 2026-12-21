# Visual review — Digital Couture

Run this loop for every screen or experiment before calling it done:

1. Build and run (here: `flutter build web` + a static server + Playwright at
   390×844 and 360×640, `deviceScaleFactor: 1` for your own checks, 2 for
   screenshots a person will see).
2. Capture the screenshot and **look at it** (Read the PNG).
3. Analyse composition, hierarchy and type at phone size.
4. Compare against the references in `docs/design/VISUAL_RESEARCH.md` — is it
   too close to one of them? Too close to the generic fashion-app cluster
   (cream + serif + cut-out products on grey cards + pill chips)?
5. Name the generic patterns you see.
6. Fix.
7. Capture again. Keep before/after when the change matters.

## The nine critique questions

Answer each in a sentence, honestly; "no" is useful information.

1. Does the interface have its own personality?
2. Does it look like a template?
3. Does the composition contain original decisions? Which one?
4. Is there an interesting interaction? What does it make easier?
5. Is the hierarchy clear (what do I see first, second, third)?
6. Does it fit the Digital Couture identity?
7. Does it work on small devices (360×640, text scale 1.3)?
8. Is there an unnecessary element? (Chanel: remove one accessory.)
9. Could it be mistaken for another generic product?

If the answers say "generic", revise before implementing for real.

## Weighted rubric (internal critique tool, not a scientific score)

| Criterion | Weight | What a high score looks like |
|---|---:|---|
| Visual originality | 25 | A composition or interaction you would not get from a template; one memorable decision |
| Digital Couture identity | 20 | Deep tones lead, brass as marking, serif only for display, garments as heroes; avoids the cream+serif+terracotta cliché |
| Interaction quality | 20 | Direct manipulation where it helps, always with a tap alternative; motion explains change |
| Hierarchy & usability | 15 | The job of the screen is done in seconds; labels in plain pt-BR |
| Consistency | 10 | Tokens, spacing, motion durations and components shared with the rest |
| Performance & accessibility | 10 | 60 fps target, RepaintBoundary where animated, semantics + 48 dp targets + contrast + reduced motion |

Score each 0–10, multiply by weight/10, sum to /100. Never approve a screen
only because it reached a number; the written critique (main problems and the
decision taken for each) is the deliverable.

## Record

Append the result to `docs/quality/VISUAL_QA.md` (screen, date, score,
problems, decisions, screenshot path) or, for experiments,
`docs/lab/EXPERIMENT_RESULTS.md`.
