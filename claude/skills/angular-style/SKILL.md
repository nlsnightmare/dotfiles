---
name: angular-style
description: House Angular/Ionic style - standalone OnPush components, inject() DI, signal inputs/outputs, signals for component state and observables in services, @ngneat/query for server state, async pipe + await firstValueFrom (never subscribe), Ionic page hooks and modals, templates (control flow, translate, fa-duotone-icon), forms, const-array enums, decimal.js, SCSS. Use whenever writing, reviewing, or refactoring Angular or Ionic code (.ts components/services/models, .html templates, .scss).
---

## Angular / Ionic

Angular 21 + Ionic 7. The codebase mixes legacy and modern styles; new code follows
this guide. Don't migrate legacy code unless asked.

### Components

- Standalone, `imports: [SharedModule, ...]`. Never `standalone: false` in new code.
- `changeDetection: ChangeDetectionStrategy.OnPush` on every new component.
- `styleUrl` (singular). No `app-` selector prefix required.
- Inline `template`/`styles` are fine for small components (< 100 lines of HTML);
  otherwise separate `.html`/`.scss` files.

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

### Dependency injection

- `inject()` only, never constructor injection.
- One field per injected dependency, always `private readonly` (or `readonly` if the
  template needs it). Don't chain off an inline `inject(X).foo` - inject, then use.
- Short role names (`clientele`, `modal`, `toast`, `company`), unless the short name
  clashes with another member - then use the full name (`clienteleService`).

```ts
private readonly clientele = inject(ClienteleService);
private readonly userService = inject(UserService);
private readonly users = this.userService.users();
```

### Inputs, outputs, queries

- Signal APIs: `input()`, `input.required()`, `output()`, `model()`, `viewChild()`.
- Exception: Ionic modal components receive `componentProps` via `@Input()` (signal
  inputs are broken with Ionic modals).

### State

- Components hold state in signals: `signal`, `computed`, `linkedSignal`.
- Services expose observables. No `BehaviorSubject` state in components.
- Never use `effect()`. Derive with `computed`/`linkedSignal` instead.
- Observables always get the `$` suffix: `status$`.

### Async

- Reads: expose the observable and use the `async` pipe in the template.
- Actions: `async` method + `await firstValueFrom(...)`.
- No nested pipes: flatten operators into the outer `pipe()` instead of piping the
  inner observable (`switchMap(f => this.x.index(f)), map(r => r.data)`, not
  `switchMap(f => this.x.index(f).pipe(map(r => r.data)))`).
- No helper functions that build observables. Declare the stream as a `$` field
  (`private page$ = this.nextPage$.pipe(scan(page => page + 1, 1), startWith(1));`),
  not `private pages = () => this.nextPage$.pipe(...)`.
- `.subscribe()` is forbidden. Only when truly unavoidable (sockets, DOM/event
  streams) subscribe with `takeUntilDestroyed()`. Never `takeUntil` + `destroy$`
  or `ngOnDestroy` unsubscribes.

```ts
readonly status$ = this.clientele.status();

async register() {
  await firstValueFrom(this.clientele.register(this.email()));
}
```

### Server state (@ngneat/query)

All server data goes through `@ngneat/query` in services. Mutations invalidate the
affected keys.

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
```

### Loading, errors, feedback

- Loading: `isLoading = signal(false)` + `try/finally`.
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

### Forms

- Avoid Angular forms. Prefer small signals, one per field, bound manually.
- Only for big forms: typed `inject(FormBuilder).nonNullable.group({...})`.

```ts
readonly email = signal("");
readonly rental = signal(false);
```

```html
<ion-checkbox [checked]="rental()" (ionChange)="rental.set($event.detail.checked)" />
```

### Page layout

Settings-style pages use a constrained card; inputs use `light-input` items with a
leading icon.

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

### Lifecycle

- Pages load data in Ionic hooks (`ionViewWillEnter`), not `ngOnInit`.

### Ionic

- Import from `@ionic/angular/standalone`, never `@ionic/angular`.
- Small modals: inline `<ion-modal>` in the template.
- Big modals: a standalone component opened with `await this.modal.create(...)`.

```ts
async openCharges() {
  const modal = await this.modal.create({ component: InvoiceChargesComponent, componentProps: { form: this.form } });
  await modal.present();
  const { data } = await modal.onWillDismiss();
}
```

### Templates

- Built-in control flow (`@if`, `@for`, `@switch`); `@if (x$ | async; as x)` with alias.
- Self-closing tags for elements without content: `<ion-input ... />`.
- Short ternaries inline in bindings; if too big, move to `@let`.
- No inline `style` attributes - use a class in the scss.
- Text: `<span translate>key.{{ x }}</span>`, not the `translate` pipe.
- Labels of `ion-input`/`ion-select`/`ion-textarea` use the label slot, not `[label]`:
  `<ion-input><span slot="label" translate>key</span></ion-input>`.
- The pipe only where there's no slot: plain-string attributes (`placeholder`, `alt`, `title`).
- Icons: always `<fa-duotone-icon icon="..." />`, never `fa-icon`.

### Types & models

- Models depend on the use case: a class when it carries behavior or defaults
  (`nameOrEmail()`, `toForm()`), otherwise a plain `type` co-located with its service.
- When typing a value, pick the shortest form (`satisfies` vs annotation).
- Enums: const array + derived union, never `enum`.

```ts
export const ChargeTypes = ["RETENTION_TAX", "FEES", "OTHER_TAXES"] as const;
export type ChargeType = (typeof ChargeTypes)[number];
```

- Money and quantities: `decimal.js`, not native number arithmetic.

### Imports & formatting

- Absolute imports: `src/app/...`, never relative `../`.
- Prettier (config in package.json): double quotes, 120 columns, `arrowParens: avoid`.
- Brace-less single-line `if` is fine: `if (user) this.email.set(user.id);`
- Private helpers are plain methods, not arrow fields: `` private url() { return `${this.company.baseUrl()}/x`; } ``
- No comments.

### SCSS

- Only properties that are strictly necessary.
- px values are powers of two (2, 4, 8, 16, ...).
- Prefer Ionic utility classes (`ion-padding`, `ion-text-center`) over custom rules.
