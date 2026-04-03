# Guidi — Design Document

A standalone, multi-tenant Elixir service that tracks in-app guide progress per user. Shared across multiple apps. The service stores guide completion data — all guide definitions, audience logic, and display behavior live on the client.

**Reference project:** `fahrtenfinder_api` — follow the same conventions, patterns, and project structure.

**Deployment:** Fly.io under colette's organisation.

---

## Authentication

- Each app gets a unique API key with `gd_sk_` prefix (e.g. `gd_sk_a1b2c3d4e5f6`)
- Sent as header: `Authorization: Bearer gd_sk_...`
- API keys stored hashed (SHA-256) in the database — cannot be recovered after creation
- Generated via mix task: `mix guidi.gen.api_key "app_name"`
- The API key identifies the app — all data is scoped per app automatically
- No user authentication — the app passes `userId` as a parameter

## Data Model

### `apps` table

| Column      | Type         | Notes                              |
|-------------|--------------|------------------------------------|
| id          | uuid (PK)    | Auto-generated                     |
| name        | string       | e.g. "fahrtenfinder"               |
| api_key     | string       | SHA-256 hashed, unique, indexed    |
| inserted_at | utc_datetime |                                    |
| updated_at  | utc_datetime |                                    |

### `guide_progresses` table

| Column          | Type         | Notes                                  |
|-----------------|--------------|----------------------------------------|
| id              | uuid (PK)    | Auto-generated                         |
| app_id          | uuid (FK)    | References apps, not null              |
| user_id         | string       | Opaque identifier from client, not null|
| guide_id        | string       | e.g. "welcome_v1", not null            |
| completed_steps | integer      | Not null                               |
| total_steps     | integer      | Not null                               |
| skipped         | boolean      | Not null, default: false               |
| completed_at    | utc_datetime | Set server-side, not null              |
| inserted_at     | utc_datetime |                                        |
| updated_at      | utc_datetime |                                        |

### Indexes

- Unique composite index on `[app_id, user_id, guide_id]`
- Index on `[app_id, user_id]` for fast user lookups

## GraphQL API

Single API surface at `/api`.

### Types

```graphql
type GuideProgress {
  guideId: String!
  completedSteps: Int!
  totalSteps: Int!
  skipped: Boolean!
  completedAt: DateTime!
}

type GuideState {
  guides: [GuideProgress!]!
}
```

### Query — Get guide state for a user

```graphql
query GuideState($userId: String!) {
  guideState(userId: $userId) {
    guides {
      guideId
      completedSteps
      totalSteps
      skipped
      completedAt
    }
  }
}
```

### Mutation — Mark a guide as completed or skipped

```graphql
mutation MarkGuideSeen($userId: String!, $guideId: String!, $completedSteps: Int!, $totalSteps: Int!, $skipped: Boolean!) {
  markGuideSeen(userId: $userId, guideId: $guideId, completedSteps: $completedSteps, totalSteps: $totalSteps, skipped: $skipped) {
    guides { guideId completedSteps totalSteps skipped completedAt }
  }
}
```

Upserts on `[app_id, user_id, guide_id]`. Idempotent — calling twice updates the existing record. `completed_at` set server-side to `DateTime.utc_now()`.

### Mutation — Reset a single guide

```graphql
mutation ResetGuide($userId: String!, $guideId: String!) {
  resetGuide(userId: $userId, guideId: $guideId) {
    guides { guideId completedSteps totalSteps skipped completedAt }
  }
}
```

Deletes the matching row.

### Mutation — Reset all guides for a user

```graphql
mutation ResetAllGuides($userId: String!) {
  resetAllGuides(userId: $userId) {
    guides { guideId completedSteps totalSteps skipped completedAt }
  }
}
```

Deletes all rows for `[app_id, user_id]`.

All mutations return the full `GuideState` so the client can update its cache in one shot.

## Auth Flow

### `AuthenticateApp` plug

1. Extract `Authorization: Bearer gd_sk_...` header
2. SHA-256 hash the token
3. Look up app by hashed key
4. Found → set `current_app` in conn assigns and Absinthe context
5. Not found → return 401 JSON error, halt

All resolvers receive `context.current_app` and scope queries by `app_id`.

### Mix task: `mix guidi.gen.api_key`

```
$ mix guidi.gen.api_key "fahrtenfinder"
API key created for app "fahrtenfinder"
Key: gd_sk_a1b2c3d4e5f6...
Save this key — it cannot be retrieved again.
```

Generates a secure random key, stores the SHA-256 hash in the `apps` table.

## Project Structure

```
guidi/
├── lib/
│   ├── guidi/
│   │   ├── application.ex
│   │   ├── repo.ex
│   │   ├── schema.ex                    # Base schema macro (UUID PKs, timestamps)
│   │   ├── ex_error.ex                  # Custom error system
│   │   ├── errors/
│   │   │   ├── unauthenticated_error.ex
│   │   │   ├── not_found_error.ex
│   │   │   └── validation_error.ex
│   │   ├── apps/
│   │   │   ├── apps.ex
│   │   │   └── app.ex
│   │   └── guides/
│   │       ├── guides.ex
│   │       └── guide_progress.ex
│   └── guidi_web/
│       ├── endpoint.ex
│       ├── router.ex
│       └── api/
│           ├── plugs/
│           │   └── authenticate_app.ex
│           ├── schema.ex
│           ├── schema/
│           │   ├── types/
│           │   │   └── guides.ex
│           │   ├── queries/
│           │   │   └── guides.ex
│           │   └── mutations/
│           │       └── guides.ex
│           ├── resolvers/
│           │   └── guides.ex
│           └── middlewares/
│               ├── error_handler.ex
│               └── safe_resolution.ex
├── test/
│   ├── guidi/
│   │   ├── apps_test.exs
│   │   └── guides_test.exs
│   ├── guidi_web/
│   │   └── api/
│   │       ├── queries/
│   │       │   └── guide_state_test.exs
│   │       └── mutations/
│   │           ├── mark_guide_seen_test.exs
│   │           ├── reset_guide_test.exs
│   │           └── reset_all_guides_test.exs
│   └── support/
│       ├── data_case.ex
│       ├── conn_case.ex
│       ├── gql_case.ex
│       └── factory.ex
├── config/
│   ├── config.exs
│   ├── dev.exs
│   ├── test.exs
│   ├── prod.exs
│   └── runtime.exs
├── priv/repo/migrations/
├── rel/
├── Dockerfile
├── fly.production.toml
├── fly.staging.toml
└── mix.exs
```

## Dependencies

```elixir
# Web & API
{:phoenix, "~> 1.8"},
{:phoenix_ecto, "~> 4.7"},
{:bandit, "~> 1.10"},
{:absinthe, "~> 1.9"},
{:absinthe_plug, "~> 1.5"},
{:corsica, "~> 2.1"},

# Database
{:ecto_sql, "~> 3.13"},
{:postgrex, ">= 0.0.0"},

# Error tracking
{:sentry, "~> 11.0"},

# Dev & test
{:ex_machina, "~> 2.8", only: :test},
{:credo, "~> 1.7", only: [:dev, :test], runtime: false},
{:sobelow, "~> 0.14", only: [:dev, :test], runtime: false},

# Release
{:dns_cluster, "~> 0.1"},
{:jason, "~> 1.2"}
```

## Deployment

Fly.io under colette's organisation.

- `fly.production.toml` — CDG region, minimal resources
- `fly.staging.toml` — CDG region, auto-stop enabled
- Multi-stage Dockerfile (no frontend assets)
- Release command: `/app/bin/migrate`
- Health check: `GET /api/health`

## Client-Side Usage

```
# Guide completed fully
markGuideSeen(completedSteps: 11, totalSteps: 11, skipped: false)

# Guide skipped at step 3
markGuideSeen(completedSteps: 3, totalSteps: 11, skipped: true)

# Check if guide is "seen": any entry in guides for that guideId means seen
```

## What Stays on the Client

- Guide definitions (steps, screens, audience, priority)
- `isNewUser` flag (SharedPreferences — set during onboarding, local to device)
- Audience filtering logic (new user vs returning user)
- Auto-trigger and replay behavior
