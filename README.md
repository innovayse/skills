# Innovayse Skills

Official skills for **Sonik AI** by [Innovayse](https://innovayse.com).

A skill is a folder with a `SKILL.md` file: instructions, scripts and resources that Sonik loads when a task needs them. The format is the open `SKILL.md` format, so these skills also work in other agents that read it.

## Repository layout

| Path | Contents |
|------|----------|
| [`skills/`](skills) | The skills, one folder each |
| [`template/`](template) | A starting point for a new skill |
| [`spec/`](spec) | The `SKILL.md` format |

## Using a skill in Sonik

Open **Skills → Innovayse Skills** in Sonik and press **Install**. Sonik also suggests a skill when a task needs it, and installs it only after you approve.

To use a skill without the library, copy its folder into `.sonik/skills/` of your project.

## Writing a skill

1. Copy [`template/`](template) to `skills/<your-skill-name>/`.
2. Fill in `name` and `description` in the frontmatter, then write the instructions.
3. Open a pull request. See [CONTRIBUTING.md](CONTRIBUTING.md).

## License

Apache License 2.0, see [LICENSE](LICENSE) and [NOTICE](NOTICE). A skill whose folder holds its own `LICENSE.txt` is under that license instead. Third-party material is listed in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

## Disclaimer

Skills are provided for demonstration and productivity. Review a skill before you rely on it in critical work.
