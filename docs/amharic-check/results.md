# Amharic comparison

Ten prompts, eight written in Amharic, were run through five small models on 29 December 2026. Each
model used its own chat format, temperature 0.3, top-p 0.9 and a 256-token
limit, on a GitHub Actions Linux runner with 4 threads.

| Model | Download | License | Speed | Peak memory | Amharic |
| --- | --- | --- | --- | --- | --- |
| **Gemma 4 E2B QAT** (chosen) | 2.62 GB | Apache-2.0 | about 29 tokens/s | 4.0 GB | Mostly fluent |
| Tiny Aya Earth 3.35B | 2.14 GB | CC-BY-NC-4.0 | about 13 tokens/s | 3.8 GB | Mostly fluent |
| Gemma 3 4B | 2.49 GB | Gemma terms | about 15 tokens/s | 4.4 GB | Mixes in other languages |
| Qwen3.5 2B | 1.28 GB | Apache-2.0 | about 14 tokens/s | 3.1 GB | Mostly meaningless |
| Gemma 3 1B | 0.81 GB | Gemma terms | about 38 tokens/s | 1.0 GB | Replies in other languages |

Gemma 4 E2B was chosen for its Amharic, its speed and its open license. Tiny Aya
Earth does not allow commercial use.

## Limits

- This is a small check, not a benchmark. The Amharic column is a first reading
  and still needs review by native speakers.
- Gemma 4 E2B explained "why does water boil?" (ውሃ ለምን ይፈላል?) as why water
  flows, so it can misread questions.
- Speed and memory were measured on a server. Phones will differ.

Run it again with the "Compare models in Amharic" workflow and
`scripts/compare_models.py`.
