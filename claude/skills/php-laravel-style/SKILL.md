---
name: php-laravel-style
description: House PHP/Laravel style - Clean Architecture layering (Domain / UseCases / Repositories / Response DTOs), formatting and naming conventions, controllers, spatie/laravel-data validation, DomainException, enums, migrations, and PHPUnit testing conventions. Use whenever writing, reviewing, or refactoring PHP or Laravel code (.php, .blade.php, artisan commands, migrations, use cases, repositories, DTOs).
---

## PHP / Laravel

Guiding principle: **Clean Architecture, not vanilla Laravel.** Plain Laravel uses
strings and arrays for everything; we use types. Business logic never lives in a
controller or an Eloquent model.

Three layers:

- **Domain** — `App\Domain`, `App\UseCases`, `App\Services`. All business logic.
  Depends on nothing external. Organised by feature; features stay isolated from
  each other, and only `Core` may be shared.
- **Data** — `App\Models`, `App\Repositories`, `App\Filters`. Eloquent models are
  _internal to this layer_ and must not appear outside a repository. Repositories
  return Domain entities or primitives — never models.
- **Web** — `App\Http`, `routes/`. Thin: validate, delegate, return a DTO.

`App\Response` holds output DTOs and sits between Web and Domain.

Folder names vary slightly per project (`UseCase` singular, `Mappers` instead of
`Repositories`) — follow whatever the repo already uses.

### Formatting

- Omit the visibility keyword on methods and constructors — `function execute()`,
  not `public function execute()`. `private`/`protected` are still written out.
- Constructor property promotion always; empty bodies close as `) {}` on the
  closing-paren line. Named arguments at call sites are encouraged.
- Always write `Self`, never `self`: `new Self(...)`, `Self::query()`, `: Self`.
- Column-align `=>` in arrays, `match` arms and route tables.
- Brace-less single-line `if` is fine for guards: `if (!is_array($v)) $v = [$v];`
- Prefer `abort_if` / `throw_if` over `abort_unless` / `throw_unless`:
  `throw_if(!$order->isPending(), ...)`, not `throw_unless($order->isPending(), ...)`.
- 4-space indent, LF, final newline; 2 spaces in yaml and blade.
- Native type hints over PHPDoc. When a native type can't express it (element types
  of arrays, iterables, collections), add a type docblock without asking:
  `@return LazyCollection<int, Invoice>`. Docblocks are not comments.
- Pick conditional values with a default variable plus a one-line guard, not a ternary:
  `$url = $this->url; if ($isDemo) $url = $this->devUrl;`
- Side-effect loops use `foreach`, not `Collection::each()` closures.
- Prefer `filter()` over `reject()`: `->filter(fn($i) => !$i->isHidden())`, not
  `->reject(fn($i) => $i->isHidden())`.
- Never call a plain `filter()` without a callback; use `whereNotNull()` to drop nulls:
  `collect(Cache::many($keys))->whereNotNull()`, not `->filter()`.
- Avoid one-line helpers — inline them. When a helper is needed, make it a method or
  function, not a closure variable (`$fn = fn() => ...`).
- Never call `@deprecated` code; check before calling (`HasUUID::getId()` → `->id`).
- `Cache::` facade, not the `cache()` helper.
- Dispatch jobs with the `dispatch(new XxxJob(...))` helper, not the static `XxxJob::dispatch(...)`.
- Artisan commands use the newer APIs: Laravel Prompts `progress()`, not
  `$this->output->createProgressBar()`.
- No `declare(strict_types=1)`. Don't reorder imports. Don't add `final` reflexively.
- Interpolation `$user->name`; `{$user['name']}` only for array access.
- `app(ClassName::class)`; `||` not `or`; comments explain _why_.
- `env()` only in config files.
- Prefer strictly typed constructors over string parsing when one exists:
  `CarbonInterval::minutes(5)`, not `CarbonInterval::createFromDateString('5 minutes')`
  or a raw `"5 minutes"`/seconds int (e.g. for cache TTLs).

### Naming

- Suffixes: `Exception`, `Controller`, `Policy`, `Repository`, `Dto`, `Filters`.
  Use cases, requests, enums and interfaces get no suffix.
- Enum cases are `UPPER_SNAKE`: `case ORDER_NOTE = 'ORDER_NOTE';`
- External ids are `external_id`.
- Artisan commands are `namespace:kebab-case`: `company:add-module`, `check:stock`.
- Public URLs kebab-case. Route names are barely used — don't invent them.
- Config files kebab-case, keys snake_case.
- Never "Sync" in names; use a concrete verb (`Update`, `Renew`).
- Booleans prefixed `has` / `should` / `can`, or `is` in the middle.
- Say `Company`, not `Business` / `Corporate`.
- Greek domain terms are transliterated (`Servitwra`); keep acronym casing
  (`MyDATA`, `AADE`, `GSIS`). Identifiers are English; user-facing strings go
  through `__()` into `resources/lang/gr/`.

### Domain entities

Plain PHP objects, not Eloquent. See `app/Domain/Panel/Company.php`.

- Promoted constructor plus a static named constructor `create(...): Self`.
- Identity and timestamps via the `app/Domain/Core/Traits/` traits (`HasUUID`,
  `HasCompanyId`, `HasWhitelabelId`, `HasCreatedAt`).
- `readonly class` when the type is immutable; `private(set)` for read-only-outside.
- Getters (`getStatus()`), not accessors.
- Enums live beside their domain, never in an `app/Enums` folder. Use native backed
  enums; `myclabs/php-enum` is legacy — don't write new ones.
- No query results in the domain: entities and their constructors never take
  query-derived data (e.g. ancestor ids). Checks that need a query go in the controller.
- An entity with variants gets a subclass. The base class never references it; the
  subclass is built through its own public constructor.
- Narrow with `instanceof` and move variant-only properties to the subclass, never a
  `@property-read` docblock. Mark overrides with `#[Override]` (`use Override;`).

### Use cases

- `app/UseCases/<Feature>/`, named Verb + Noun with **no suffix**: `AcceptOrder`,
  `IssueInvoice`, `RegisterCompany`.
- One entry point, `execute()`. Not `handle()`, not `__invoke()`, not `::make()`.
- Injected as a **controller method** parameter named `$usecase`; dependencies
  (repositories, other use cases) go in the constructor.
- `app/Services/` is _not_ business logic — it's external integrations and
  infrastructure. A new integration gets credentials in `config/services.php`, an
  `XxxClient` plus its DTOs in `app/Services/`, and webhooks at `/api/webhooks/xxx`.

### Data layer

- Repository methods: `findById`, `findByIds`, `findByCompanyId`,
  `findByFiltersPaginated`, `save`, `delete`.
- Import models aliased inside repositories: `use App\Models\Company as CompanyDao;`
- Models: `protected $guarded = []`, `protected $casts = [...]` (not the `casts()`
  method). Member order is ide-helper docblock → traits → properties → `boot()` → helpers/scopes/accessors → relations last.
- Filter query strings with an `App\Filters\XxxFilters` object — each public method
  is a request key in snake_case (`status_not_in`) applied to `$this->builder`.
- `Model::query()` for autocompletion, unless the statement is single line; cast booleans to `bool`.
- Look up by primary key with `find($id)` or `whereId($id)`, never `whereKey($id)`.
- A repository has a `private static function query()` that applies its standard eager
  loads; every finder starts from it (`Self::query($selection)->find($id)`).
- Load related rows through Eloquent relations and `with()`, not a separate query
  grouped by foreign key. Chain `with()` on the builder and constrain inline
  (`->with(['prices' => fn($q) => $q->whereIn('product_id', $ids)])`) instead of
  assembling a relations array.
- Tri-state selectors (`null` = all, empty = none, list = filter) spell out each case:
  `if ($ids === null) {...} else if ($ids->isNotEmpty()) {...}` — no `!$ids?->isEmpty()`
  or nested `when()`.
- Mapping lives in `app/Repositories/<Feature>/Mappers/XxxMapper.php`, one per entity,
  with `static function toArray()` / `toDomain()` (see `Invoicing/Mappers`). Repositories
  never build domain objects or row arrays inline.
- `toDomain()` reads relations; optional ones are mapped only if `relationLoaded()`, so
  it never lazy-loads.
- Never touch a relation just to test existence — check the foreign key.
- Queue jobs take scalar ids, not models.
- Large datasets go through a `LazyCollection` (`->lazy()`, `->lazyById()`, `->cursor()`),
  not `->get()` or arrays; repositories return `LazyCollection<int, Entity>`.
- `DB::transaction(attempts: N)` retries deadlocks only at the outermost level; nested
  ones throw immediately. Retry tests must not use `DatabaseTransactions` — mock the
  repositories and simulate with `new Exception('Deadlock found when trying to get lock')`.

### Web layer

- Controllers are thin and may have non-CRUD methods. Prefer CRUD names; when a
  controller is single-purpose give it one domain-named method
  (`ExportController::export()`), not `__invoke()`.
- Validate with a `Spatie\LaravelData\Data` class in `app/Http/Requests/<Feature>/`
  — entry point suffixed `Request`, nested DTOs suffixed `Data` in a `Data/`
  subfolder. Prefer spatie validation attributes on the properties (`#[Required]`,
  `#[Max(255)]`, `#[Exists('users', 'id')]`) over a static `rules()`; fall back to
  `rules()` only for what attributes can't express (e.g. context-dependent rules),
  and then use the array-of-rules form, not pipe strings. `FormRequest` and inline `$request->validate()` are legacy. Custom rules in `app/Rules/`.
- `routes/` is split by audience, not version (`api.php`, `company.php`,
  `panel.php`, `headless.php`). Use `[Controller::class, 'method']`; the
  `'Foo@bar'` + `'namespace' =>` group form is legacy. Prefer `apiResource`.
  `companyId` / `branchId` come from the `AccessToken`, not the URL.
- Document endpoints with Scribe (`@group`, `@response`, `@responseFile`).
- When asked to put something in `GET /api/XXX`, it's most likely a throwaway test
  endpoint: put the logic directly in the route closure. Don't create a use case,
  controller, request DTO or Scribe docs for it.

### Response DTOs

- `app/Response/<Feature>/XxxDto.php` — a plain class, `readonly` where it can be.
  spatie/laravel-data is for _input_ (requests), not for these.
- Promoted **snake_case** public properties — they serialise straight to JSON.
- A static `fromDomain(...)` maps a Domain entity to the DTO; keep the constructor
  `private` when `fromDomain` is the only sane way to build it.
- Controllers return plain arrays: `['message' => 'ok', 'data' => $dto]`.
  No API Resources, no Fractal.

### Exceptions

- Extend `App\Exceptions\DomainException`; it renders HTTP 400
  `{message, code, data}` and suppresses reporting.
- `code` is an `UPPER_SNAKE` literal matching a key in `resources/lang/gr/errors.php`;
  build the message with `__('errors.<context>.<CODE>', compact(...))` rather than
  hardcoding it. Include the offending value.
- Mirror the domain tree under `app/Exceptions/`.

### Migrations & tests

- Migrations: anonymous `return new class extends Migration`, always with `down()`,
  snake_case columns, `foreignId()->constrained()` for new foreign keys.
- Tests: PHPUnit classes (Pest is installed but unused), `function
test_snake_case_sentence()`, `DatabaseTransactions` — never `RefreshDatabase`.
- Call the code under test inline in every test (`$this->repository->findX(...)`), never
  through a test helper like `find()`. Helpers are only for seeding data (`purchase()`, `sell()`).
- Don't inline large expressions (e.g. a call inside an assertion, or a long argument list);
  assign them to a variable first: `$relevant = ...; $this->assertTrue($relevant->isEmpty());`
