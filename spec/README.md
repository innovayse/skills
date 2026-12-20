# SKILL.md format

A skill is a folder holding `SKILL.md`. The file starts with YAML frontmatter:

| Field | Required | Meaning |
|-------|----------|---------|
| `name` | yes | Lowercase letters, digits and hyphens; equals the folder name |
| `description` | yes | What the skill does and when to use it |
| `license` | no | A license other than the repository's, e.g. `Proprietary. LICENSE.txt has complete terms` |

The body is Markdown instructions. Other files in the folder (scripts, references, assets) may be linked from it and are read only when needed.
