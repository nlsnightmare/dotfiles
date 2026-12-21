---
name: php-laravel-style
description: House PHP/Laravel style - Clean Architecture layering (Domain / UseCases / Repositories / Response DTOs), formatting and naming conventions, controllers, spatie/laravel-data validation, DomainException, enums, migrations, and PHPUnit testing conventions. Use whenever writing, reviewing, or refactoring PHP or Laravel code (.php, .blade.php, artisan commands, migrations, use cases, repositories, DTOs).
---

# PHP / Laravel house style

Guiding principle: **Clean Architecture, not vanilla Laravel.** Plain Laravel uses strings and arrays for everything; we use types. Business logic never lives in a controller or an Eloquent model.

## Architecture

Three layers:

- **Domain** — `App\Domain`, `App\UseCases`. All business logic. Depends on nothing external. Organised by feature; features stay isolated from each other, and only `Core` may be shared.
- **Data** — `App\Models`, `App\Repositories`, `App\Filters`. Eloquent models are _internal to this layer_ and must not appear outside a repository. Repositories return Domain entities or primitives, never models.
- **Web** — `App\Http`, `routes/`. Thin: validate, delegate, return a DTO.

`App\Response` holds the output DTOs and sits between Web and Domain.

`App\Services` sits outside the Domain (see Services).

Exception, simple data objects: settings and the like, with 3-4 fields or no business logic, skip the domain entity, repository and mapper and use the Eloquent model directly. Once one gains business logic or its fields pile up, ask whether to convert it into a full domain entity. Never convert it unasked.

Folder names vary slightly per project (`UseCase` singular, `Mappers` instead of `Repositories`). Follow whatever the repo already uses.

## Minimal code

Write the least code that does what was asked. Over-engineering is the main reason code gets rejected here, so when in doubt, leave it out.

- No defensive code for a case that has not been shown to happen: no `trim()`, `strtolower()`, truncation, `is_string()` / empty checks, "skip if empty" guards or fallbacks on values we control.
- No locks, retries, timeouts, batching or caching unless asked for.
- No `try` / `catch` unless that spot handles a specific, known failure. Everything else bubbles up.
- No parameter, flag or property that nothing needs yet.
- Do not pass a helper something it can read from `$this`.
- Explaining variables are for long expressions only. Write a short expression where it is used, even twice: `CarbonImmutable::now()`, `$cache->unknown`, not `$now`, `$unknown`.
- No wrapping or converting without a need (`collect()`, `iterator_to_array()`).
- Before adding a repository method, use case or helper, check that one does not already exist.

### Helpers

- Do not extract a private helper that has a single caller. Inline it.
- Inline one-line helpers whatever the caller count.
- A helper that stays is a method or function, not a closure variable (`$fn = fn() => ...`).
- A helper's name contains a verb: `findUnit()`, not `unit()`.

## Formatting

### Layout

- 4-space indent, LF, final newline. 2 spaces in yaml and blade.
- Column-align `=>` in arrays, `match` arms and route tables.
- A brace-less single-line `if` is fine for guards: `if (!is_array($v)) $v = [$v];`
- Do not reorder imports.

### Declarations

- Omit the visibility keyword on public methods and constructors: `function execute()`, not `public function execute()`. `private` / `protected` are still written out.
- Always use constructor property promotion. An empty body closes as `) {}` on the closing-paren line.
- Named arguments at call sites are encouraged.
- Always write `Self`, never `self`: `new Self(...)`, `Self::query()`, `: Self`.
- No `declare(strict_types=1)`.
- Do not add `final` reflexively.

### Types

- Prefer native type hints over PHPDoc.
- When a native type cannot express it (element types of arrays, iterables, collections), add a type docblock without asking: `@return LazyCollection<int, Invoice>`.
- Closure parameters stay untyped, and a one-letter name is fine in a small closure: `fn($i) => $i->isHidden()`, not `fn(AadeBookInvoiceType $invoice) => $invoice->isHidden()`.
- Prefer a strictly typed constructor over string parsing when one exists: `CarbonInterval::minutes(5)`, not `CarbonInterval::createFromDateString('5 minutes')` or a raw `"5 minutes"` / seconds int (e.g. for cache TTLs).

### Expressions

- Pick a two-way value with a ternary, `?:` or `??`, not with a default variable plus a guard: `$serialNumber = ctype_digit($aa) ? (int)$aa : 0;`, not `$serialNumber = 0; if (ctype_digit($aa)) $serialNumber = (int)$aa;`. When the condition is long, name it first: `$isServices = ...; $type = $isServices ? $a : $b;`
- Prefer `abort_if` / `throw_if` over `abort_unless` / `throw_unless`: `throw_if(!$order->isPending(), ...)`, not `throw_unless($order->isPending(), ...)`.
- Write `||`, not `or`.
- Interpolate as `$user->name`. Use braces only for array access: `{$user['name']}`.

### Collections

- Side-effect loops use `foreach`, not `Collection::each()` closures.
- Prefer `filter()` over `reject()`: `->filter(fn($i) => !$i->isHidden())`, not `->reject(fn($i) => $i->isHidden())`.
- Never call `filter()` without a callback. Drop nulls with `whereNotNull()`: `collect(Cache::many($keys))->whereNotNull()`, not `->filter()`.
- No `->all()`, `->values()` or `->toArray()` out of habit. Pass the collection as it is: `whereIn()`, `foreach` and other collection methods do not care about keys, and `flatMap()` / `concat()` already return a list.
  - `->values()` is only for a JSON list whose keys a `filter()` / `unique()` / `sortBy()` broke.
  - `->all()` is only for a parameter typed `array`.

### Which API to use

- Never call `@deprecated` code. Check before calling: `HasUUID::getId()` → `->id`.
- Use the `Cache::` facade, not the `cache()` helper.
- Dispatch jobs with the `dispatch(new XxxJob(...))` helper, not the static `XxxJob::dispatch(...)`.
- Artisan commands use the newer APIs: Laravel Prompts `progress()`, not `$this->output->createProgressBar()`.
- When resolving from the container, write `app(ClassName::class)`.
- Call `env()` only in config files.

## Naming

- Suffixes: `Exception`, `Controller`, `Policy`, `Repository`, `Dto`, `Filters`, `Request`. Use cases, enums and interfaces get no suffix.
- Enum cases are `UPPER_SNAKE`: `case ORDER_NOTE = 'ORDER_NOTE';`
- External ids are named `external_id`.
- Artisan commands are `namespace:kebab-case`: `company:add-module`, `check:stock`.
- Public URLs are kebab-case.
- Route names are barely used. Do not invent them.
- Config files are kebab-case, their keys snake_case.
- Never "Sync" in a name. Use a concrete verb (`Update`, `Renew`).
- Booleans are prefixed `has` / `should` / `can`, or put `is` after the subject: `$paymentIsEnabled`.
- Say `Company`, not `Business` / `Corporate`.
- Identifiers are English. Greek domain terms are transliterated (`Servitwra`); acronyms keep their casing (`MyDATA`, `AADE`, `GSIS`).
- User-facing strings go through `__()` into `resources/lang/gr/`.

## Domain entities

Plain PHP objects, not Eloquent. See `app/Domain/Panel/Company.php`.

- A promoted constructor plus a static named constructor `create(...): Self`.
- Identity and timestamps come from the `app/Domain/Core/Traits/` traits (`HasUUID`, `HasCompanyId`, `HasWhitelabelId`, `HasCreatedAt`).
- `readonly class` when the type is immutable; `private(set)` for read-only-outside.
- Getters (`getStatus()`), not accessors.
- No query results in the domain: entities and their constructors never take query-derived data (e.g. ancestor ids). Checks that need a query go in the controller.

### Enums

- Enums live beside their domain, never in an `app/Enums` folder.
- Use native backed enums. `myclabs/php-enum` is legacy; do not write new ones.

### Variants

- An entity with variants gets a subclass. The base class never references the subclass; the subclass is built through its own public constructor.
- Narrow with `instanceof` and move variant-only properties to the subclass. Never use a `@property-read` docblock for them.
- Mark overrides with `#[Override]` (`use Override;`).

## Use cases

- They live in `app/UseCases/<Feature>/`, named Verb + Noun with **no suffix**: `AcceptOrder`, `IssueInvoice`, `RegisterCompany`.
- One entry point, `execute()`. Not `handle()`, not `__invoke()`, not `::make()`.
- A use case is injected as a **controller method** parameter named `$usecase`. Its own dependencies (repositories, other use cases) go in its constructor.

## Services

`app/Services/` is _not_ part of the Domain and holds no business logic. It holds external integrations and infrastructure.

A new integration gets:

- credentials in `config/services.php`,
- an `XxxClient` plus its DTOs in `app/Services/`,
- webhooks at `/api/webhooks/xxx`.

## Data layer

- Cast booleans explicitly with `(bool)`.

### Models

- `protected $guarded = []` and `protected $casts = [...]` (the property, not the `casts()` method).
- Member order: ide-helper docblock → traits → properties → `boot()` → helpers/scopes/accessors → relations last.

### Repositories

- Method names: `findById`, `findByIds`, `findByCompanyId`, `findByFiltersPaginated`, `save`, `delete`.
- Inside repositories, import models under a `Dao` alias: `use App\Models\Company as CompanyDao;`
- A repository has a `private static function query()` that applies its standard eager loads. Every finder starts from it (`Self::query($selection)->find($id)`) and none goes back to `XxxDao::query()`.
- Large datasets go through a `LazyCollection` (`->lazy()`, `->lazyById()`, `->cursor()`), not `->get()` or arrays. Repositories return `LazyCollection<int, Entity>`.

### Mappers

- Mapping lives in `app/Repositories/<Feature>/Mappers/XxxMapper.php`, one per entity, with `static function toArray()` / `toDomain()` (see `Invoicing/Mappers`).
- Repositories never build domain objects or row arrays inline.
- `toDomain()` reads relations. It maps an optional relation only if `relationLoaded()`, so it never lazy-loads.

### Queries

- `Model::query()` only opens a chain that spans several lines. A single-line statement calls the model directly: `CompanyDao::where('status', $status)->count()`.
- Never `::query()` before `create()`, `firstOrCreate()`, `updateOrCreate()` or `find()`, however long the argument array: `ProductUnit::create([...])`.
- Look up by primary key with `find($id)` or `whereId($id)`, never `whereKey($id)`.
- Load related rows through Eloquent relations and `with()`, not through a separate query grouped by foreign key.
- Chain `with()` on the builder and constrain inline (`->with(['prices' => fn($q) => $q->whereIn('product_id', $ids)])`) instead of assembling a relations array.
- Never touch a relation just to test existence. Check the foreign key.
- Tri-state selectors (`null` = all, empty = none, list = filter) spell out each case: `if ($ids === null) {...} else if ($ids->isNotEmpty()) {...}`. No `!$ids?->isEmpty()` and no nested `when()`.
- Filter query strings with an `App\Filters\XxxFilters` object. Each public method is a request key in snake_case (`status_not_in`), applied to `$this->builder`.

### Jobs & transactions

- Queue jobs take scalar ids, not models.
- `DB::transaction(attempts: N)` retries deadlocks only at the outermost level; nested ones throw immediately.
- Retry tests must not use `DatabaseTransactions`. Mock the repositories and simulate the deadlock with `new Exception('Deadlock found when trying to get lock')`.

## Web layer

### Controllers

- Controllers are thin.
- They may have non-CRUD methods, but prefer CRUD names.
- A single-purpose controller gets one domain-named method (`ExportController::export()`), not `__invoke()`.
- Inject dependencies as controller method parameters, not through the constructor, while a method needs only 2-3 of them.
- Controllers return plain arrays. No API Resources, no Fractal.
  - A returned list goes under a `data` key. Name the variable `$data` and return `compact('data')`.
  - Return `['message' => 'ok']` only when there is no other data. Otherwise omit `message`.

### Requests

- Validate with a `Spatie\LaravelData\Data` class in `app/Http/Requests/<Feature>/`. `FormRequest` and inline `$request->validate()` are legacy.
- The entry point is suffixed `Request`. Nested DTOs are suffixed `Data` and live in a `Data/` subfolder.
- The properties of a Data class are promoted constructor parameters, snake_case like the request keys.
- Validate with spatie attributes on the properties: `#[Max(255)]`, `#[Exists('users', 'id')]`.
- Add no attribute for what the type already says. A non-nullable property is required, and `string` / `bool` / enum types validate themselves, so no `#[Required]`, `#[StringType]` or `#[BooleanType]`.
- A rule object goes in a `#[Rule(new ColorRule)]` attribute. Custom rules live in `app/Rules/`.
- A static `rules()` is only for what attributes cannot express (context-dependent rules). Write it in the array-of-rules form, never as pipe strings.
- The use case takes the Data object (`$usecase->execute($token->companyId, $request)`), not its fields spread into arguments.

### Routes

- `routes/` is split by audience, not by version: `api.php`, `company.php`, `panel.php`, `headless.php`.
- Reference actions as `[Controller::class, 'method']`. The `'Foo@bar'` + `'namespace' =>` group form is legacy.
- Prefer `apiResource`.
- `companyId` / `branchId` come from the `AccessToken`, not from the URL.
- Asked to put something in `GET /api/XXX`? It is most likely a throwaway test endpoint: put the logic directly in the route closure. Do not create a use case, controller, request DTO or Scribe docs for it.

### API docs (Scribe)

- Scribe documents public-facing APIs only, the ones third parties integrate with. Endpoints that only our own frontends call get no Scribe docs at all.
- Use the PHP attributes (`#[Group]`, `#[Endpoint]`, `#[BodyParam]`, `#[Response]`), not the docblock tags (`@group`, `@response`).
- Keep it short: a one-line description and one success response. No response per error scenario, and no payload repeated across several `#[Response]` blocks.

## Response DTOs

- `app/Response/<Feature>/XxxDto.php`: a plain class, `readonly` where it can be. spatie/laravel-data is for _input_ (requests), not for these.
- Promoted **snake_case** public properties. They serialise straight to JSON.
- A static `fromDomain(...)` maps a Domain entity to the DTO. Keep the constructor `private` when `fromDomain` is the only sane way to build it.

## Exceptions

- Errors the end user will read extend `App\Exceptions\DomainException`. It renders HTTP 400 `{message, code, data}` and suppresses reporting.
  - Their `code` is an `UPPER_SNAKE` literal matching a key in `resources/lang/gr/errors.php`.
  - Build the message with `__('errors.<context>.<CODE>', compact(...))` rather than hardcoding it.
  - Include the offending value.
- Errors only developers will see (mappers, imports, jobs, commands) are not `DomainException`s and are not translated. Throw a plain exception with a literal English message.
- Mirror the domain tree under `app/Exceptions/`.

## Migrations

- Anonymous class: `return new class extends Migration`.
- Always write `down()`.
- snake_case columns.
- `foreignId()->constrained()` for new foreign keys.

## Tests

- PHPUnit classes (Pest is installed but unused).
- Test names: `function test_snake_case_sentence()`.
- Use `DatabaseTransactions`, never `RefreshDatabase`. Deadlock-retry tests are the exception (see Jobs & transactions).
- Call the code under test inline in every test (`$this->repository->findX(...)`), never through a test helper like `find()`. Helpers are only for seeding data (`purchase()`, `sell()`).
- Do not inline large expressions (e.g. a call inside an assertion, or a long argument list). Assign them to a variable first: `$relevant = ...; $this->assertTrue($relevant->isEmpty());`
