# daemon

Python sampler daemon for `syspanel`.

It is responsible for:

- periodic local sampling
- atomic snapshot writes
- compact summary generation
- short-term JSONL history
- config-driven storage, service, and custom-card collection
