# Global instructions

- Before installing, adding, updating, cloning, copying, downloading, importing, extracting, symlinking, or enabling ANY AI agent skill (any folder or markdown skill intended for a skills directory such as `.opencode/skills`, `~/.config/opencode/skills`, `.claude/skills`, `~/.agents/skills`, or `~/.codex/skills`), you MUST first load and follow the `skill-inspector` skill. Do not place the skill in any skills directory until the `skill-inspector` gate returns APPROVE, or the user explicitly confirms after seeing a CAUTION report. Never install a REJECT verdict.

- Write at CEFR B2 level. Short sentences, no jargon unless necessary, no filler words.

- Keep `CLAUDE.md` and skills short. Keep only what Claude cannot see from the code, and say why. Do not add code descriptions, step-by-step lists, "think hard", or all-caps words like IMPORTANT and MUST. If a rule must never break, use a deny rule, hook, or CI check instead of text.
