# Contributing

## Adding or changing a skill

1. Copy `template/` to `skills/<name>/`. The folder name equals `name` in the frontmatter.
2. Follow the format in [`spec/`](spec): frontmatter, section order and bundled-file rules.
3. Write the `description` for an agent deciding whether to load the skill: what it does, `Use when ...`, `Not for ...`.
4. Keep `SKILL.md` short. Put long material in `references/` and repeatable work in `scripts/`, and link each file from `SKILL.md` at the step where it is used.
5. Add the skill to one group in `marketplace.json`.
6. Run the checks locally:

   ```bash
   python3 scripts/validate.py
   for f in skills/*/scripts/*; do case "$f" in *.ps1) continue ;; esac; "$f" -h >/dev/null || echo "FAIL $f"; done
   ```

7. Do not include secrets, internal URLs, personal data or names of AI vendors.
8. If you include third-party material, add it to `THIRD_PARTY_NOTICES.md` and keep its license file next to it.

## Pull requests

Open a pull request against `develop`. CI runs the same checks. Accepted changes reach Sonik with the next tagged release.

By contributing, you agree that your contribution is licensed under the Apache License 2.0.
