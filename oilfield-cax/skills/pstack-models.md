# pstack model routing (portable default)

All multi-agent skills (`swarm`, `arena`, `interrogate`) inherit the active parent model configured by the user in DeepSeek Harness, avoiding hardcoded provider or model slugs.

- swarm workers: inherit-parent
- arena runners: inherit-parent, inherit-parent
- arena cross-judge pool: inherit-parent
- interrogate reviewers: inherit-parent, inherit-parent
