# Request and response reference

All bodies are JSON unless noted. Rules below are the ones the API actually enforces (Laravel validation),
which is stricter and more accurate than the published docs in a few places.

## Invoice body (`POST /api/v2/invoices/json`, `/api/v2/unsigned/json`, `/api/v2/transform`)

Amounts are decimals with 2 places (strings or numbers both work). `req` = required.

### Top level

| Field | Type | Rules |
|---|---|---|
| `uid` | string | Optional. If omitted the portal computes it. Must match the AADE formula when given. |
| `issue_date` | string | **req**. `Y-m-d H:i:s`, Europe/Athens, within 100 days of today. |
| `header` | object | **req**. See below. |
| `currency` | object | **req**. `code` (ISO 4217, max 3, e.g. `EUR`), `exchange_rate` (5 decimals, required unless `EUR`, defaults `1`). |
| `issuer` | object | **req**. Party, see below. |
| `counterpart` | object | **req**. Party, see below. |
| `payment_methods` | object[] | Optional (or legacy single `payment_method` object). Delivery notes (9.3, 13.2, 17.3) have none. See below. |
| `details` | object[] | Lines. May be empty only for documents without VAT lines; the portal then synthesises one line from `gross_value` with VAT category `8` and `category1_95`. |
| `gross_value` | number | Total gross. Used when `details` is empty. |
| `comments` | string | Max 1000. Goes to UBL `cbc:Note`. |
| `transmission_failure` | string | `ERP_DOWN` (failure 1) or `AADE_DOWN` (failure 2). Send `ERP_DOWN` when resending an invoice printed while the portal was unreachable. |
| `self_pricing` | bool | Default false (αυτοτιμολόγηση). |
| `vat_payment_suspension` | bool | Default false. |
| `correlated` | number[] | MARKs of correlated invoices (credit notes, order notes being closed, etc.). |
| `move_purpose` | string or `{code, display_name}` | Delivery purpose code `1`-`20` for delivery documents (9.3, 1.1 with dispatch). |
| `dispatch_date` | string | `Y-m-d H:i:s`. Delivery documents. |
| `vehicle_number` | string | Delivery documents. |
| `loading_address`, `delivery_address` | object | `{postal_code, city, number, street}`, all optional. |
| `start_shipping_branch`, `complete_shipping_branch` | number | Branch numbers for the shipment. |
| `other_correlated_entities` | object[] | `[{type, entity: Party}]`. Third parties (e.g. carrier, 3rd-party sales). |
| `taxes_totals` | object[] | Document-level taxes: `{tax_type (req), tax_amount (req, ≥0), tax_category, underlying_value, id (line number)}`. |
| `packings_declarations` | object[] | `{packaging_type (req int), quantity (req int), other_packaging_type_title}`. |
| `emails` | string[] | Optional on both issue endpoints. Recipients of the invoice link. |
| `b2g` | object | Public-sector (B2G) invoices: `publish_details{contracting_authority_id, contract_identifier, organizational_unit_name, organizational_unit_id}`, `representative{vat_number, name}`, `budget{type, identifier}`, `due_date`, `payment_terms`. Only for companies enabled for B2G. |

### `header`

| Field | Type | Rules |
|---|---|---|
| `code` | string | **req**. AADE invoice type, e.g. `11.1`, `1.1`, `5.1`, `9.3`, `8.6`. Full list in `codes.md`. |
| `series` | string or `{code}` | **req**. Series prefix, max 100. Empty means `0`. |
| `serial_number` | int/string | **req**. Sequential number within the series. |
| `special_invoice_category` | number | `12` for food & beverage (F&B) documents. |
| `table_name` | string | Max 50. F&B table name (order notes). |
| `is_cancel_order` | bool | Cancels all correlated `8.6` order notes. |
| `is_fuel_invoice` | bool | Fuel station invoices (with `details[].fuel_code`). |
| `to_weigh` | bool | Goods to be weighed (delivery notes). |
| `reverse_delivery_note_purpose` | string | Reverse delivery note purpose. |
| `display_name` | string | Printed name of the document type, optional. |

### Party (`issuer`, `counterpart`, `other_correlated_entities[].entity`)

| Field | issuer | counterpart | Notes |
|---|---|---|---|
| `name` | req | req | Retail: any label such as `Πελάτης Λιανικής`. |
| `vat_number` | req | wholesale only | Without country prefix (`801082480`). |
| `country` | req | req | ISO 3166-1 alpha-2 (`GR`), max 3. |
| `tax_office` | req | optional | ΔΟΥ. |
| `activity` | req | optional | Business activity text. |
| `branch` | optional | optional | Default `0` (HQ). |
| `address` | req | optional | `{postal_code (req), city (req), street (req for issuer), number}`. When `counterpart.address` is present, `postal_code` and `city` are required. |
| `phone`, `document_id_no`, `country_document_id`, `supply_account_no` | optional | optional | |

### `payment_methods[]`

| Field | Rules |
|---|---|
| `code` | **req**. `1` domestic account, `2` foreign account, `3` cash, `4` cheque, `5` on credit, `6` web banking, `7` POS/e-POS, `8` IRIS. |
| `amount` | **req**, ≥ 0. Two decimals. |
| `tip` | ≥ 0. |
| `info` | Max 300. Free text (bank, IBAN…). |
| `provider_data` | For code `7`: `{signature, data, provider_id, transaction_id}` from `POST /api/v2/signature` plus the terminal's transaction id. All optional; without `data` the whole signature is ignored. |
| `display_name` | Optional label. |

Sum of `amount` may not exceed the invoice gross total (production, 2-cent leeway).

### `details[]`

| Field | Type | Rules |
|---|---|---|
| `line_number` | int | **req**, 1-based sequential. |
| `name` | string | **req**, max 500. |
| `quantity` | number | **req**, ≥ 0, up to 4 decimals. |
| `price_per_unit` | number | **req**, ≥ 0. Unit price **before** discount. |
| `discount` | number | ≥ 0, default 0. |
| `net_value` | number | **req**, ≥ 0. After discount, before VAT. |
| `tax` | object | **req**. `{code (VAT category 1-8), rate (%), value (amount)}`. |
| `paid_amount` | number | Line gross (net + VAT + fees). Not validated and not used in any check; stored and exported as-is, `0.00` when omitted. |
| `tax_exemption` | string | Exemption code `1`-`31`. Required when `tax.rate` is 0. |
| `unit` | object | `{code (1-7), display_name, quantity}`. |
| `income` | object[] | `[{type, category, amount}]`. `category` required per entry, `amount` defaults to `net_value`. |
| `expense` | object[] | `[{type, category, amount}]`. Expense classifications for 13.x/14.x documents. |
| `fee` | object | `{code (1-22), amount}`. E.g. plastic bag: `{code: "8", amount: "0.07"}`. |
| `other_taxes` | object | `{code (1-30), amount}`. |
| `stamp_duty` | object | `{code (1-4), amount}`. |
| `retention_tax` | object | `{code (1-18), rate, amount}`. |
| `deductions` | number | Deductions amount. |
| `rec_type` | number | `2` fee line, `3` other-taxes line, `7` negative-price line (cancelling items of an 8.6 order note). |
| `detail_type` | string | For type `1.5`: one line of type `1` and one of type `2`. |
| `fuel_code` | number | Fuel product code (with `header.is_fuel_invoice`). |
| `not_vat_195` | bool | Line not subject to article 195 VAT. |
| `discount_option` | bool | |
| `cpv_code` | string | B2G CPV code, max 500. |
| `code` | string | Product code, print only, max 50. |
| `comments`, `other` | string | Max 500 each. |

### Response (200)

```json
{
  "uid": "…", "mark": "400001929722136", "authentication_code": "…",
  "transmission_failure": null,
  "remaining_invoices": 1000, "total_invoices": 3,
  "url": "https://invoiceportal.gr/invoices/2024-{uid}",
  "qr":  "https://invoiceportal.gr/invoices/2024-{uid}/qr",
  "aade_qr": "https://…aade.gr/TimologioQR/QRInfo?q=…"
}
```

`transmission_failure` is `null`, `"ERP_DOWN"` or `"AADE_DOWN"`. When `AADE_DOWN`, `mark` and
`authentication_code` are `null` and arrive later through the webhook. Unsigned endpoints return the temporary
`mark` with `authentication_code: null`.

## `POST /api/v2/invoices` and `POST /api/v2/unsigned` (XML)

| Field | Rules |
|---|---|
| `aade_invoice` | **req**. myDATA `InvoicesDoc` XML as a string. `uid` and `downloadingInvoiceUrl` are recomputed by the portal. |
| `peppol_invoice` | **req**. PEPPOL BIS 3 UBL `Invoice` XML as a string. Placeholders `##M.AR.K##`, `##AUTHCODE##`, `##INVOICE|URL##` in `AdditionalDocumentReference` are filled in after transmission. |
| `emails` | string[] optional (`/invoices` only). |

The two XMLs are cross-checked; totals and parties must agree. Validate UBL at https://ecosio.com/en/peppol-and-xml-document-validator/.

## `POST /api/v2/signature`

| Field | Rules |
|---|---|
| `issuer` | **req**. Issuer VAT. |
| `uid` | **req**. UID of the invoice being paid. |
| `payment_amount` | **req**, ≥ 0.01. Amount charged on the terminal (incl. tip). |
| `net_value` | **req**, ≥ 0.01. |
| `vat_amount` | **req**. |
| `gross_value` | **req**, ≥ 0.01. |
| `terminal` | **req**. Terminal id (TID). |
| `type` | **req**. `viva`, `mellon`, `cardlink`, `epay`, `epay_softpos`, `nexi`, `worldline`, `edps`, `edps_ecr`, `inss`, `simulator`. |
| `mark` | Nullable. MARK of an already issued invoice (deferred flow). Never the temporary MARK. |

Response: `{signature, data, provider_id}`. `data` is `uid;mark;timestamp;amounts…;terminal`.
400 `unable to find active company with vat …` when the issuer is unknown or not accessible with this key.

## `POST /api/v2/payments`

| Field | Rules |
|---|---|
| `mark` | **req**. Must exist. |
| `payments[]` | **req**, min 1. Each: `code` (req), `paid_amount` (req, ≥ 0.01, tip excluded), `tip` (req, ≥ 0), `signature` (required for code 7), `transaction_id`. |

Replaces every payment of the invoice, verifies signatures, forwards to AADE. Total may not exceed the gross value.
Response `{"message":"ok"}`; 400 `Invalid Signature for Payment index N`.

## `POST /api/v2/uid`

`issuer` (VAT), `date` (`Y-m-d`), `branch` (int ≥ 0), `type` (`1.1`), `series` (nullable), `serial_number` (int).
Response `{"uid": "…"}`.

## `GET /api/v2/order-notes/pending`

Query (or body): `vat_number` (req), `branch` (req, numeric), `table` (optional). Returns up to 200 open
order-note items grouped per table:

```json
{"data":[{"table":"A1","invoices":[{"uid":"…","mark":"…","authentication_code":"…","issue_date":"…",
  "items":[{"name":"Item","value":"100.00","quantity":4,"seller_id":"…"}]}]}]}
```

## `POST /api/v2/delivery-notes/cancel`

`issuer_vat_number`, `uid`. Only type `9.3`. Response `{"cancellation_mark": "…"}`; 400 `{code, message}` from AADE
(e.g. `251` already cancelled); 404 when the company or invoice is not accessible.

## `POST /api/v2/invoices/{uid}/pdf`

Multipart, field `pdf` (mime `application/pdf`). Response `{"response":"saved"}`; 404 if the UID is unknown.

## `POST /api/v2/webhook`

`url` (req, absolute URL). Response `{"key": "uuid"}`. The portal later POSTs to that URL with
`Authorization: Bearer {key}` and body `{"vat_number": "…", "successes": [{"uid","mark","authentication_code"}]}`
for invoices that were queued during an AADE outage.

## Company management

### `POST /api/v2/companies`

| Field | Rules |
|---|---|
| `email` | **req**. Admin user email. |
| `vat_number` | **req**. Looked up at AADE; name, tax office, activity and HQ address are filled from there. |
| `buckets[]` | Optional. `{branch (null = all branches), invoices (int), expires_at (ISO 8601, after today)}`. |
| `send_email` | bool, default false. Send the invitation email. |
| `tags` | string[]. Reseller tag names. |

Response `{"link": "https://invoiceportal.gr/…"}` (onboarding link; dummy in dev). 400 `Please Enter a Valid Vat Number`, `Company Already Exists`.

### `GET /api/v2/companies/{vat}/status`

```json
{"status":"ACTIVE","onboarding_status":null,"available":35,"used":20003,"capacity":20038,
 "buckets":[{"branch":0,"capacity":38,"available":35,"used":3,"expires_at":"2024-08-10T00:00:00.000000Z","created_at":"…","updated_at":"…"}]}
```

`status` is `PENDING`, `ACTIVE`, `SUSPENDED` or `BANNED`; while pending, `onboarding_status` carries the detailed step.
`{vat}` may be the literal `reseller` to get the reseller's own pool. 404 when not found.

### `POST /api/v2/companies/{vat}/resend-email`

Optional `email` override. Response `{"link": "…"}`. 400 `Company Not Found`.

### `POST /api/v2/companies/{vat}/activate`

No body. Company must have finished onboarding. 400 `Invalid Vat Number` / `Onboarding proccess incomplete`.

### `POST /api/v2/companies/{vat}/invoices`

`buckets[]`: `{branch (int or null), invoices (int), expires_at}`. Company must be ACTIVE. Response `{"message":"ok"}`.

### `POST /api/v2/companies/{vat}/branches`

`serial_number` (int ≥ 0), `street`, `city`, `zip_code`. Upserts by serial number. Response `{"message":"ok"}`.
