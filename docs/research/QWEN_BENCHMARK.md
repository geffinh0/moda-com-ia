# Benchmark do Qwen2.5-1.5B-Instruct (local, substituto da VPS)

**Data:** 2026-12-20 · **Ambiente:** container de desenvolvimento, CPU 4 núcleos, 15 GB RAM, sem GPU.
**Modelo:** GGUF oficial `Qwen/Qwen2.5-1.5B-Instruct-GGUF` → `qwen2.5-1.5b-instruct-q4_k_m.gguf` (1,12 GB, Apache-2.0).
**Runtime:** llama.cpp server (build b1-f8437be), `-c 8192 -t 4 --api-key ...`.
**Script:** `backend/scripts/probe_llm.py` (o mesmo adapter usado pelo app).

> ⚠ Isto **não** mede a VPS do usuário (hardware, runtime e quantização dela são desconhecidos). Rodar o mesmo script contra a VPS assim que URL e token forem fornecidos.

## Resultados

| Teste | Resultado |
|---|---|
| Detecção de runtime | `llama.cpp` detectado via `GET /props` |
| Explicação de look em JSON (schema com 3 campos, `response_format: json_schema`) | **8/10 válidas**; 2 fora do schema |
| Latência da explicação (~300 tokens) | mediana **12,6 s**, p90 16,0 s |
| Classificação de intenção + ocasião (5 frases, temperatura 0) | **0/5 corretas** (ex.: "reunião amanhã" → ocasião "festa") |
| Chat livre curto (31 tokens) | 1,7 s |
| 4 requisições simultâneas curtas | 0,87 s no total |

Exemplo de saída válida: o resumo foi coerente, mas o campo `troca_sugerida` repetiu peças do próprio look ("Calça de alfaiataria azul-marinho, mocassim caramelo") — não é uma troca.
No chat livre, a dica foi genérica ("decote alto, saias ou calças justas") e não usou o guarda-roupa.

## Conclusões que mudaram o design

1. **Intenção do chat é roteada por regras determinísticas** (palavras-chave pt-BR), não pelo modelo.
2. **Toda recomendação é feita pelo motor determinístico**; o LLM só reescreve a explicação.
3. **A explicação base é sempre determinística** e aparece imediatamente. A reescrita pelo LLM é opcional, tem timeout e cai para o texto de regras se falhar ou sair do schema (~20% dos casos aqui).
4. **Validação pós-geração**: textos que citam peças fora do look ou repetem peças como "troca" são descartados.
5. **Latência de ~12 s** inviabiliza LLM no caminho crítico da tela Hoje em CPU; no chat é aceitável com indicador de "pensando".
