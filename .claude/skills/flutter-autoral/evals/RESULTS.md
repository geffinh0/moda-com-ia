# flutter-autoral — test results

## Iteration 1 (2026-12-21)

**Method:** the 3 prompts in `evals.json`, run once with the skill and once
without (baseline: same palette given in the prompt, `.claude/` and `docs/`
off-limits). Both runs used the same subagent model, isolated and in
parallel, producing a design plan + widget tree (no code), max ~350 words each.
Graded by the main session against the expectations in `evals.json`
(1 = met, 0.5 = partial, 0 = not met). Not blind; n = 1 per config. Treat
this as a direction signal, not a benchmark.

| Eval | Baseline | With skill |
|---|---:|---:|
| 1 — piece detail (7 expectations) | 3.5 | 5.5 |
| 2 — empty wardrobe (6) | 3 | 6 |
| 3 — Fit Intelligence (6) | 3.5 | 6 |
| **Total (19)** | **10 (53%)** | **17.5 (92%)** |

### What the baseline did (no skill)
- Eval 1: tracked caps labels ("CAMISARIA", "APARECE EM 3 LOOKS"),
  "Bone · Stone · Forest", Chalk background + Terracotta "Arquivar" (the
  cream + serif + clay cliché), "→" after the look carousel, no stated
  memorable decision, routes not mentioned.
- Eval 2: the generic illustration + headline + button template; "1 peça ·
  próxima?".
- Eval 3: a good range-bar idea with Semantics, but **no data provenance**
  and a precise-looking "82%" confidence: exactly the false certainty the
  product forbids. Brand in caps joined with "·".

### What the skill changed
- Each answer named its one memorable decision (garment-tag sheet over the
  photo; the empty state's chalk hanger that becomes the photo preview; a
  tape measure with an uncertainty band around the person's marker).
- Deep tones led (Deep Forest) in evals 2–3; serif limited to one display
  moment; no caps eyebrows.
- Eval 3: provenance line, "Não vou chutar um tamanho" when there's no
  chart, `onIncrease/onDecrease` as the tap alternative to the drag, 360 dp
  and text-scale 1.3 handled.
- It read the real tokens/routes and kept `/peca/:id`, `/tamanhos`,
  `/medidas` intact.

### Failures that remained → skill changes
1. Middle dots still appeared ("Casaco · Verão", "Peça arquivada ·
   Desfazer") and "[▭][▭][▭] →". → SKILL.md now calls the middle dot out by
   name with alternatives.
2. Eval 1 still used an ivory background behind the photo. Acceptable
   (the photo leads), not changed.
3. The agent noticed that the skill's colour names (Obsidian, Brass…) don't
   exist in `app/lib/design/tokens.dart` yet, and that `docs/design/*` was
   missing. → SKILL.md now has a name-mapping section; the docs are written
   in this phase.

### Next iteration
Re-run evals after the Couture tokens exist in the app, and add a prompt
that should *not* use custom rendering (e.g. the login form) to check the
skill doesn't push experimentation where convention is right.
