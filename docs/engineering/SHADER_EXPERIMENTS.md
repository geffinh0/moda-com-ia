# Shaders — experimentos e regras

Flutter 3.50.3 / Dart 3.14.3. Shaders em `lab/couture_lab/shaders/`, carregados por `ShaderCache` (`lib/couture/lab_kit.dart`), que devolve `null` em falha para cair no fallback em Canvas.

| Shader | Faz | Fallback | Status |
|---|---|---|---|
| `fabric_light.frag` | Luz rasante que segue o dedo sobre um scan real de tecido (normal aproximada por diferenças da textura) | `ImageShader` repetido da mesma textura | Viável só em área limitada (amostra de tecido, não tela cheia) |
| `cut_transition.frag` | Troca de look como corte diagonal com borda de tesoura | Cross-fade | Viável para trocar de look |
| `silk_ripple.frag` | Ondulação a partir do toque | Sem efeito | Descartado (distorce a foto da peça) |
| `twill.frag` | Sarja procedural | — | Removido (parecia fibra de carbono) |

## Regras aprendidas

- **Samplers por índice**: `shader.setImageSampler(0, image)` na ordem de declaração. `getImageSampler('nome')` lança `UnsupportedError` no web (CanvasKit e Skwasm); confirmado no código do engine (`canvaskit/fragment_shader.dart`).
- Uniforms float/vec por nome funcionam: `getUniformFloat`, `getUniformVec2`.
- `active` é palavra reservada em GLSL.
- Usar `FlutterFragCoord()`; saída em alfa pré-multiplicado.
- `ImageFilter.shader` só existe com Impeller; não usar como caminho principal.

## Custo

`fabric_light` faz 5 leituras de textura por pixel. Em tela cheia, no Chrome headless com SwiftShader, a média ficou entre 46 e 195 ms por quadro — número de renderização por software, não de GPU, útil só para comparar. **Sem perfilamento em aparelho real** (não há Android SDK aqui). Antes de produção: medir em um Android de entrada com `flutter run --profile`, limitar a área do efeito e desligá-lo com "reduzir movimento".
