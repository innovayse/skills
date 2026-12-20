# Config module patterns per stack

Open this file at Procedure step 5-6 of SKILL.md. Pick the stack, copy the pattern, adapt the keys.
Rule for every stack: one module reads the environment; everything else imports it; missing or invalid required keys fail at startup with the key name (never the value).

## Node / TypeScript (zod)
```ts
// src/config.ts
import { z } from "zod";

const bool = z.enum(["true", "false"]).transform((v) => v === "true"); // never rely on truthiness

const schema = z.object({
  NODE_ENV: z.enum(["development", "test", "production"]).default("development"),
  PORT: z.coerce.number().int().positive().default(3000),
  DATABASE_URL: z.string().url(),
  STRIPE_SECRET_KEY: z.string().min(1),
  FEATURE_X: bool.default("false"),
});

const parsed = schema.safeParse(process.env);
if (!parsed.success) {
  const keys = parsed.error.issues.map((i) => i.path.join("."));
  console.error(`Invalid configuration: ${keys.join(", ")}`); // names only
  process.exit(1);
}
export const config = Object.freeze(parsed.data);
```
No zod available: write the same checks by hand with `Number()`, `new URL()` and explicit string comparison.

## Vite / Next / Nuxt frontend
- Public keys only: `VITE_*` (read via `import.meta.env`), `NEXT_PUBLIC_*`, `NUXT_PUBLIC_*`.
- These are inlined at build time. Changing them needs a rebuild.
- Server-only secrets live in server code (API routes, server runtime config), never in a prefixed variable.

## Python (pydantic-settings)
```python
# config/settings.py
from pydantic import AnyUrl, SecretStr
from pydantic_settings import BaseSettings, SettingsConfigDict

class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=".env", extra="ignore")
    app_env: str = "development"
    port: int = 8000
    database_url: AnyUrl
    api_key: SecretStr          # repr hides the value

settings = Settings()           # raises ValidationError listing field names at import
```
Without pydantic: `os.environ["KEY"]` for required (KeyError names the key), `os.environ.get("KEY", default)` for optional, cast explicitly.

## PHP (Laravel)
- Call `env()` ONLY inside `config/*.php`. Everywhere else use `config('app.key')`. With `php artisan config:cache`, `env()` outside config returns null.
- Required keys: `'key' => env('KEY') ?? throw new RuntimeException('KEY is required')` in a config file or a boot-time check in a service provider.
- Plain PHP: `getenv()` or `$_ENV` once in `config.php`, cast with `filter_var($v, FILTER_VALIDATE_BOOLEAN)`.

## Go
```go
// internal/config/config.go
type Config struct {
    Port        int
    DatabaseURL string
}

func Load() (Config, error) {
    c := Config{Port: 8080}
    if v := os.Getenv("PORT"); v != "" {
        p, err := strconv.Atoi(v)
        if err != nil { return c, fmt.Errorf("PORT: not an integer") }
        c.Port = p
    }
    if c.DatabaseURL = os.Getenv("DATABASE_URL"); c.DatabaseURL == "" {
        return c, errors.New("DATABASE_URL is required")
    }
    return c, nil
}
```
`main` calls `Load()`, logs the error and exits non-zero. Pass `Config` down by argument; no global reads.

## Rust
Use a `Config::from_env() -> Result<Config, ConfigError>` that uses `std::env::var`, parses with `str::parse`, and names the key in each error. `dotenvy` is for dev only.

## .NET
Bind a typed options class: `builder.Services.AddOptions<MyOptions>().Bind(config.GetSection("My")).ValidateDataAnnotations().ValidateOnStart();`. Env var `My__Key` maps to `My:Key`. Dev secrets: `dotnet user-secrets`.

## Per-environment layering
Order of precedence (highest first): real environment variables from the platform, then `.env.<mode>.local`, `.env.<mode>`, `.env.local`, `.env`. Production relies on the platform layer only; do not ship `.env.production` containing secrets.

## Boolean and list parsing
| Input | Wrong | Right |
|---|---|---|
| `"false"` | `if (process.env.X)` | `process.env.X === "true"` |
| `"a,b,c"` | use as string | `.split(",").map(s => s.trim()).filter(Boolean)` |
| `"8080"` | use as string | `Number()` + `Number.isInteger` check |
