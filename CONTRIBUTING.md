# Contributing

## Adding a skill

1. Copy `template/` to `skills/<name>/`. The folder name must equal `name` in the frontmatter: lowercase letters, digits and hyphens.
2. Write a `description` that says what the skill does and when to use it. Sonik decides from it whether to load the skill.
3. Keep `SKILL.md` focused; put long references in extra files next to it and link them.
4. Do not include secrets, internal URLs or personal data.
5. If you include third-party material, add it to `THIRD_PARTY_NOTICES.md`.

## Pull requests

Open a pull request against `develop`. CI checks every `SKILL.md`. Accepted skills reach Sonik with the next release.

By contributing, you agree that your contribution is licensed under the Apache License 2.0.
