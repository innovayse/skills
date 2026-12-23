# Innovayse Skills

Official skills for **Sonik AI** by [Innovayse](https://innovayse.com).

A skill is a folder that teaches an AI agent one way of working: a `SKILL.md` with instructions, plus optional references, scripts and templates the agent opens only when the task needs them. Sonik picks a skill on its own when your request matches it, or you call it directly with `/skill-name`.

The skills use the open `SKILL.md` format, so they also work in other agents that read it.

## Contents

- [Skills](#skills)
- [How Sonik uses these skills](#how-sonik-uses-these-skills)
- [Skill folder structure](#skill-folder-structure)
- [Using a skill in your own project](#using-a-skill-in-your-own-project)
- [Marketplace](#marketplace)
- [Writing a skill](#writing-a-skill)
- [Releases](#releases)
- [License](#license)

## Skills

41 skills in 10 groups.

### Git workflow

| Skill | What it does |
|-------|--------------|
| [`git-commit`](skills/git-commit) | Stage and commit working-tree changes with a clear message that matches repo style. |
| [`pull-request`](skills/pull-request) | Create a pull request (GitHub via gh, or GitLab via glab) with a clear title and structured description from the branch diff. |
| [`merge-conflicts`](skills/merge-conflicts) | Resolves git merge, rebase, cherry-pick, stash-pop and pull conflicts without losing either side's work. |
| [`release-changelog`](skills/release-changelog) | Prepares a release - semver bump, CHANGELOG entry, version updates, annotated tag and release notes. |

### Code quality

| Skill | What it does |
|-------|--------------|
| [`code-review`](skills/code-review) | Review a diff, branch, PR or files for bugs, correctness and test gaps; report prioritized findings with file:line. |
| [`security-review`](skills/security-review) | Audit code or a diff for vulnerabilities (injection, auth, secrets, XSS, SSRF, unsafe deps); report severity-ranked findings with fixes. |
| [`refactor`](skills/refactor) | Restructure code to improve clarity or reduce duplication while preserving behavior, in small verified steps. |
| [`performance`](skills/performance) | Find and fix slowness in code, queries, pages, bundles or builds by measuring before and after. |
| [`write-tests`](skills/write-tests) | Add or fix automated tests that follow the project's framework and conventions. |

### Troubleshooting

| Skill | What it does |
|-------|--------------|
| [`debugging`](skills/debugging) | Find the root cause of a bug, error, crash or wrong behavior by reproducing it, then apply a minimal fix. |
| [`fix-ci`](skills/fix-ci) | Diagnose and fix a failing CI pipeline by reading job logs, reproducing locally and correcting the root cause. |

### Development

| Skill | What it does |
|-------|--------------|
| [`feature-plan`](skills/feature-plan) | Produce a concrete implementation plan for a feature or multi-file change before writing code. |
| [`frontend-component`](skills/frontend-component) | Builds or edits UI components and views in Vue/Nuxt or React with typed props, accessible markup, and full state coverage. |
| [`css-styling`](skills/css-styling) | Writes and fixes CSS, SCSS, and Tailwind with design tokens, mobile-first breakpoints, flex/grid layout, and dark mode. |
| [`rest-api`](skills/rest-api) | Adds, changes or deprecates REST/HTTP API endpoints with validation, auth, consistent errors, status codes, pagination and docs. |
| [`api-integration`](skills/api-integration) | Integrates a third-party or internal HTTP API into the codebase with typed client, auth, timeouts, retries, rate limits and error mapping. |
| [`error-handling`](skills/error-handling) | Adds or fixes error handling so failures are caught at the right layer, typed, logged once and shown safely. |
| [`sql-query`](skills/sql-query) | Writes, fixes and optimizes SQL queries safely with correct joins, parameters, indexes and EXPLAIN checks. |
| [`database-migration`](skills/database-migration) | Creates safe, reversible database schema and data migrations with the project's migration tool. |
| [`i18n`](skills/i18n) | Adds or updates translations and localization across all supported locales, replacing hardcoded strings. |

### Web quality

| Skill | What it does |
|-------|--------------|
| [`accessibility-audit`](skills/accessibility-audit) | Audits UI code and rendered pages against WCAG 2.2 AA and fixes the findings. |
| [`seo-audit`](skills/seo-audit) | Runs a technical and on-page SEO audit of a site or page and applies prioritized fixes. |

### Operations

| Skill | What it does |
|-------|--------------|
| [`env-config`](skills/env-config) | Add, validate and document application configuration and secrets across dev, staging and production. |
| [`logging-monitoring`](skills/logging-monitoring) | Add structured logging, request tracing, metrics, health checks and alerts to an application. |
| [`docker-deploy`](skills/docker-deploy) | Write or fix Dockerfiles, docker-compose files and deploy steps. |
| [`dependency-upgrade`](skills/dependency-upgrade) | Upgrade project dependencies safely: audit, update, fix breaking changes, verify. |
| [`shell-script`](skills/shell-script) | Writes and fixes robust, portable bash/zsh/sh scripts - installers, automation wrappers, CI helpers, cron jobs. |

### Knowledge

| Skill | What it does |
|-------|--------------|
| [`explain-code`](skills/explain-code) | Explains how code, a function, module, flow, or whole project works, with file:line references, at the depth asked. |
| [`write-docs`](skills/write-docs) | Writes or updates README files, API reference, usage guides, and code comments (JSDoc, PHPDoc, docstrings) verified against the real code. |
| [`data-analysis`](skills/data-analysis) | Analyzes CSV, JSON, Excel or database extracts and reports verified findings. |
| [`local-search`](skills/local-search) | Finds places such as cafes, shops and services near a location without any map API key. |

### Design

| Skill | What it does |
|-------|--------------|
| [`illustrator`](skills/illustrator) | Works in Adobe Illustrator on this computer: draws, edits, aligns, colours, sets text, places images, checks and exports. Sonik AI Desktop on a Mac only. |
| [`photoshop`](skills/photoshop) | Works in Adobe Photoshop on this computer: edits, retouches, cuts out, sets text, resizes and exports. |
| [`blender`](skills/blender) | Builds and edits Blender scenes with Python, renders and exports them. |

### Desktop apps

| Skill | What it does |
|-------|--------------|
| [`code-editors`](skills/code-editors) | Works in VS Code, Cursor, Antigravity, Zed, JetBrains and Xcode, sets them up, and hands coding work to Sonik Code in them. |
| [`office-apps`](skills/office-apps) | Works in Word, Excel, PowerPoint, Pages, Numbers, Keynote and LibreOffice on this computer. |
| [`mac-apps`](skills/mac-apps) | Works in desktop programs on a Mac in the background, without moving the mouse, typing or raising windows. Sonik Code only. |
| [`linux-apps`](skills/linux-apps) | Works in desktop programs on Linux in the background through AT-SPI, without moving the mouse, typing or raising windows. Sonik Code and Sonik AI Desktop. |
| [`windows-apps`](skills/windows-apps) | Works in Windows desktop programs in the background, without mouse, keyboard or window focus: reads windows, fills fields, presses buttons. Sonik Code and Sonik AI Desktop. |

### Mobile

| Skill | What it does |
|-------|--------------|
| [`android-apps`](skills/android-apps) | Works in apps on a connected Android phone or emulator through adb: reads the screen, taps by text, types, installs, takes screenshots and reads logs. Sonik Code and Sonik AI Desktop. |
| [`ios-apps`](skills/ios-apps) | Works in apps in the iPhone and iPad Simulator on a Mac in the background, without moving the mouse, typing or raising windows; installs and starts apps on a real iPhone. Sonik Code and Sonik AI Desktop. |

## How Sonik uses these skills

Every skill in this repository ships with Sonik as a **built-in Innovayse skill**: nothing to install.

1. The Sonik gateway is built from a tagged release of this repository.
2. Sonik shows the skills in **Skills** (marked as built-in) and in the `/` menu.
3. For each request, Sonik sees the name and description of every skill and loads the one that fits. You can also call one directly, for example `/code-review` or `/git-commit`.
4. When a skill has extra files, Sonik keeps a local copy so the agent can read its references and run its scripts. Scripts run only through Sonik's normal command approval.

Built-in skills are read-only. To change one, open a pull request here.

## Skill folder structure

```
skills/<name>/
├── SKILL.md          # required: frontmatter + instructions (entry point, kept short)
├── references/       # optional: checklists, decision tables, per-stack commands
├── scripts/          # optional: helper scripts (bash, Python 3 stdlib, or PowerShell for Windows-only skills)
└── assets/           # optional: templates such as a PR body or CHANGELOG
```

`SKILL.md` starts with YAML frontmatter:

```yaml
---
name: code-review            # lowercase letters, digits, hyphens; equals the folder name
description: What it does. Use when ... Not for ...
---
```

The body is organized as **Inputs to collect → Procedure → Verification → Output → Rules → Common mistakes**, and tells the agent exactly when to open each extra file. The full format is in [`spec/`](spec).

## Using a skill in your own project

Copy a skill folder into your project:

```bash
mkdir -p .sonik/skills
cp -R skills/code-review .sonik/skills/
```

Sonik picks up skills from `.sonik/skills/` (and `.agents/skills/`) after you approve them for the project.

## Marketplace

[`marketplace.json`](marketplace.json) lists every skill grouped into plugins (`git-workflow`, `code-quality`, `troubleshooting`, `development`, `web-quality`, `operations`, `knowledge`, `design`, `desktop-apps`, `mobile`). Tools that read a skills marketplace can install a whole group from it.

## Writing a skill

1. Copy [`template/`](template) to `skills/<your-skill-name>/`.
2. Fill in `name` and `description`. The description decides when an agent uses the skill, so name concrete situations and what the skill is **not** for.
3. Keep `SKILL.md` short; move long material to `references/` and repeatable work to `scripts/`.
4. Add the skill to a group in [`marketplace.json`](marketplace.json).
5. Open a pull request against `develop`. See [CONTRIBUTING.md](CONTRIBUTING.md).

CI runs [`scripts/validate.py`](scripts/validate.py) on every pull request: frontmatter, section order, links to bundled files, script syntax and `-h`, and `marketplace.json`. Run it locally before opening a pull request.

## Releases

Releases are tagged `vMAJOR.MINOR.PATCH`. Sonik pins one tag; a new tag reaches users with the next Sonik gateway deploy.

## License

Apache License 2.0. See [LICENSE](LICENSE) and [NOTICE](NOTICE). A skill whose folder holds its own `LICENSE.txt` is under that license instead. Third-party material is listed in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

Skills are provided as-is. Review what a skill does before you rely on it in critical work.
