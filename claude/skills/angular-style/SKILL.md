---
name: angular-style
description: House Angular/Ionic style - standalone OnPush components, inject() DI, signal inputs/outputs, signals for component state and observables in services, @ngneat/query for server state, async pipe + await firstValueFrom (never subscribe), Ionic page hooks and modals, templates (control flow, translate, fa-duotone-icon), forms, const-array enums, decimal.js, SCSS. Use whenever writing, reviewing, or refactoring Angular or Ionic code (.ts components/services/models, .html templates, .scss).
---

# Angular / Ionic house style

Stack: Angular 21 + Ionic 7.

The codebase mixes legacy and modern styles. New code follows this guide. Do not migrate legacy code unless asked.

## Minimal code

Write the least code that does what was asked. Over-engineering is the main reason code gets rejected here, so when in doubt, leave it out.

- No defensive code for a case that has not been shown to happen: no null checks or fallbacks on values we control.
- No retries, polling, timeouts or caching unless asked for.
- No `try` / `catch` unless that spot handles a specific, known failure. `try` / `finally` for a loading flag is fine.
- No service, directive or abstraction for a single use. Start inline in the component.
- No input, option or field that nothing needs yet.
- Explaining variables are for long expressions only. Write a short expression where it is used, even twice: `this.filters().page`, not `const page = this.filters().page;`.
- Before adding a service method, pipe or component, check that one does not already exist.

## Components

- Every new component is standalone, with `imports: [SharedModule, ...]`. Never `standalone: false` in new code.
- Every new component sets `changeDetection: ChangeDetectionStrategy.OnPush`.
- Use `styleUrl` (singular).
- The selector needs no `app-` prefix.
- Inline `template` / `styles` are fine for small components (under 100 lines of HTML). Larger ones use separate `.html` / `.scss` files.

```ts
@Component({
  selector: "clientele",
  templateUrl: "./clientele.component.html",
  styleUrl: "./clientele.component.scss",
  changeDetection: ChangeDetectionStrategy.OnPush,
  imports: [SharedModule, RouterLink],
})
export class ClienteleComponent {}
```

## Dependency injection

- Inject with `inject()` only, never through the constructor.
- One field per injected dependency, always `private readonly` (plain `readonly` if the template needs it).
- Inject first, then use. Never chain off an inline `inject(X).foo`.
- Name the field after its short role: `clientele`, `modal`, `toast`, `company`. Use the full name (`clienteleService`) only when the short name clashes with another member.

```ts
private readonly clientele = inject(ClienteleService);
private readonly userService = inject(UserService);
private readonly users = this.userService.users();
```

Here `userService` keeps its full name because `users` is already a member.

## Inputs, outputs, queries

- Use the signal APIs: `input()`, `input.required()`, `output()`, `model()`, `viewChild()`.
- Exception: a component opened as an Ionic modal receives its `componentProps` through `@Input()`, because signal inputs are broken with Ionic modals.

## State

- Services expose observables.
- Async data stays an observable in the component too: a `$` field consumed with the `async` pipe.
- Signals hold local UI state only: `signal`, `computed`, `linkedSignal`.
- Use `toSignal()` only when a `computed` needs the value. Never use it just to read the value in the template; that is what the `async` pipe is for.
- No `BehaviorSubject` state in components.
- Never use `effect()`. Derive with `computed` / `linkedSignal` instead.
- Every observable gets the `$` suffix: `status$`.

```ts
readonly taxes$ = this.taxService.all$;

private readonly isMobile = toSignal(from(this.platform.isMobile()));
readonly interface = computed(() => (this.isMobile() ? "action-sheet" : "popover"));
```

## Async

- Reads: expose the observable and consume it with the `async` pipe in the template.
- Actions: an `async` method that awaits `firstValueFrom(...)`.

```ts
readonly status$ = this.clientele.status();

async register() {
  await firstValueFrom(this.clientele.register(this.email()));
}
```

- No nested pipes. Flatten the operators into the outer `pipe()` instead of piping the inner observable: `switchMap(f => this.x.index(f)), map(r => r.data)`, not `switchMap(f => this.x.index(f).pipe(map(r => r.data)))`.
- No helper functions that build observables. Declare the stream as a `$` field: `private page$ = this.nextPage$.pipe(scan(page => page + 1, 1), startWith(1));`, not `private pages = () => this.nextPage$.pipe(...)`.

### Subscribing

- `.subscribe()` is forbidden, with one exception: running a side effect for each event of a socket or DOM/event stream. Always go through `takeUntilDestroyed()`: `questions$.pipe(takeUntilDestroyed()).subscribe(q => this.ask(q))`.
- Never subscribe to copy a value into a signal or field (`.subscribe(v => this.value.set(v))`). Keep the stream and use the `async` pipe.
- Never unsubscribe with `takeUntil` + `destroy$` or in `ngOnDestroy`.

## Server state (@ngneat/query)

- All server data goes through `@ngneat/query`, in services. No bare `http.get` read in a component, and no read that bypasses a query.
- A parameterised read is a method that returns the query, with the parameters in the query key.
- Mutations invalidate the affected keys. That is how a list reloads: never by calling the endpoint again or by keeping a local copy.

```ts
@Injectable({ providedIn: "root" })
export class UserGroupService {
  private readonly http = inject(HttpClient);
  private readonly company = inject(CompanyService);
  private readonly query = injectQuery();
  private readonly client = injectQueryClient();

  readonly index = this.query({
    queryKey: ["user-groups"],
    queryFn: () =>
      this.http.get<{ data: UserGroup[] }>(`${this.company.baseUrl()}/user-groups`).pipe(map(r => r.data)),
  });

  show(id: string) {
    return this.query({
      queryKey: ["user-groups", id],
      queryFn: () => this.http.get<UserGroup>(`${this.company.baseUrl()}/user-groups/${id}`),
    });
  }

  create(group: UserGroup) {
    return this.http
      .post(`${this.company.baseUrl()}/user-groups`, group)
      .pipe(tap(() => this.client.invalidateQueries({ queryKey: ["user-groups"] })));
  }
}
```

Components consume `result$`, filtered to success:

```ts
readonly groups$ = this.groups.index.result$.pipe(filterSuccessResult(), map(r => r.data));

readonly group$ = toObservable(this.id).pipe(
  switchMap(id => this.groups.show(id).result$),
  filterSuccessResult(),
  map(r => r.data),
);
```

## Loading, errors, feedback

- Loading: `isLoading = signal(false)` + `try` / `finally`.
- Errors: the service swallows expected failures with `catchError(() => of(null))`.
- Success: `this.toast.genericSavedSuccess()`.

```ts
async save() {
  this.isLoading.set(true);
  try {
    await firstValueFrom(this.service.save(this.value()));
    this.toast.genericSavedSuccess();
  } finally {
    this.isLoading.set(false);
  }
}
```

## Forms

- Avoid Angular forms. Prefer small signals, one per field, bound manually.
- Only big forms use Angular forms: a typed `inject(FormBuilder).nonNullable.group({...})`.

```ts
readonly email = signal("");
readonly rental = signal(false);
```

```html
<ion-checkbox [checked]="rental()" (ionChange)="rental.set($event.detail.checked)" />
```

## Templates

### Structure

- Use the built-in control flow (`@if`, `@for`, `@switch`). Unwrap an observable with an alias: `@if (x$ | async; as x)`.
- Self-close elements without content: `<ion-input ... />`.
- No inline `style` attributes. Use a class in the SCSS.
- Icons are always `<fa-duotone-icon icon="..." />`, never `fa-icon`.

### Logic

- A short ternary goes inline in the binding. Move a big one to `@let`.
- No method calls on data in a template (`{{ row.rate.toNumber() }}`, `form.getRawValue()`). Reading a signal or using a pipe is fine; prepare anything else in the class, in a `computed` or in the stream.
- Name a condition that is used more than once, in a `computed` or `@let`. Do not repeat it across `@if`s.

### Translation

- Text uses the `translate` directive, not the `translate` pipe: `<span translate>key.{{ x }}</span>`.
- Labels of `ion-input` / `ion-select` / `ion-textarea` use the label slot, not `[label]`: `<ion-input><span slot="label" translate>key</span></ion-input>`.
- Use the `translate` pipe only where there is no slot: plain-string attributes (`placeholder`, `alt`, `title`).

## Page layout

Settings-style pages use a constrained card. Inputs use `light-input` items with a leading icon.

```html
<ion-content scrollbarTheme>
  <ion-card width-constrained>
    <ion-card-header color="secondary">
      <ion-card-title>
        <fa-duotone-icon icon="key" />
        <ion-label translate>tabs.settings.web.listItems.aadeCredentials</ion-label>
      </ion-card-title>
    </ion-card-header>
    <ion-list class="ion-padding">
      <ion-item light-input>
        <fa-duotone-icon slot="start" color="primary" icon="user" />
        <ion-input>
          <span slot="label" translate>aadeCredentials.username</span>
        </ion-input>
      </ion-item>
    </ion-list>
  </ion-card>
</ion-content>
```

## Ionic

- Import from `@ionic/angular/standalone`, never from `@ionic/angular`.
- Pages load their data in Ionic lifecycle hooks (`ionViewWillEnter`), not in `ngOnInit`.
- Small modals: an inline `<ion-modal>` in the template.
- Big modals: a standalone component opened with `await this.modal.create(...)`.

```ts
async openCharges() {
  const modal = await this.modal.create({ component: InvoiceChargesComponent, componentProps: { form: this.form } });
  await modal.present();
  const { data } = await modal.onWillDismiss();
}
```

## Types & models

- The shape of a model depends on the use case: a class when it carries behavior or defaults (`nameOrEmail()`, `toForm()`), otherwise a plain `type` co-located with its service.
- When typing a value, pick the shortest form (`satisfies` vs. a type annotation).
- Money and quantities use `decimal.js`, not native number arithmetic.
- Enums are a const array plus a derived union, never `enum`:

```ts
export const ChargeTypes = ["RETENTION_TAX", "FEES", "OTHER_TAXES"] as const;
export type ChargeType = (typeof ChargeTypes)[number];
```

## Imports & formatting

- Imports are absolute (`src/app/...`), never relative (`../`).
- Prettier formats the code (config in `package.json`): double quotes, 120 columns, `arrowParens: avoid`.
- A brace-less single-line `if` is fine: `if (user) this.email.set(user.id);`
- Private helpers are plain methods, not arrow-function fields: `` private url() { return `${this.company.baseUrl()}/x`; } ``
- No type docblocks (`/** @param`, `@returns`) in TypeScript. The types are the documentation.
- Pick a two-way value with a ternary, `??` or `||`, not with a `let` plus an `if`: `const label = isDemo ? "demo" : "live";`, not `let label = "live"; if (isDemo) label = "demo";`

## SCSS

- Write only the properties that are strictly necessary.
- px values are powers of two (2, 4, 8, 16, ...).
- Prefer Ionic utility classes (`ion-padding`, `ion-text-center`) over custom rules.
