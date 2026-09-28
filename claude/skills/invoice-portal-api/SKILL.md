---
name: invoice-portal-api
description: Invoice Portal (invoiceportal.gr) REST API for Greek e-invoicing through AADE/myDATA - auth, the JSON invoice payload, myDATA + PEPPOL/UBL XML submission, POS payment signatures, unsigned (pending) invoices, transmission failures, printing rules, webhooks, company onboarding and invoice buckets. Use when integrating an ERP, POS, e-shop or accounting system with Invoice Portal, building or debugging invoice requests, or answering questions about the API.
---

## Invoice Portal API

Invoice Portal (by Business Cloud) is a certified Greek e-invoicing provider. You send an invoice once; the
portal validates it, transmits it to AADE/myDATA, stores it for at least five years and returns the
identifiers you must print. The API complies with myDATA spec 2.0.1.

Official docs: https://invoiceportal.gr/docs (OpenAPI: `/docs/openapi.yaml`, Postman: `/docs/collection.json`).
Field-level detail lives in `references/` - load them on demand:

- `references/invoice-json.md` - every field of the JSON invoice body and the response shape.
- `references/codes.md` - invoice types, VAT categories, payment methods, units, fees, classifications.
- `references/examples.md` - ready-to-send JSON, XML and curl examples for each flow.

### Environments and auth

|             | Base URL                       |
| ----------- | ------------------------------ |
| Development | `https://dev.invoiceportal.gr` |
| Production  | `https://invoiceportal.gr`     |

- Every request: `Authorization: Bearer {KEY}`, `Accept: application/json`, `Content-Type: application/json`.
- Keys are issued by Invoice Portal per integrator (ERP / reseller). Ask them for dev credentials first.
- A key can only act on companies it has been granted; a company must be `ACTIVE` to issue.
- Optionally send `X-Company-Secret: {COMPANY_SECRET}` (most convenient for self-hosted software, but web-based
  software can use it too). Activated upon request, for all companies of the reseller. The merchant finds the secret inside their Invoice Portal panel and provides it.
- Dev only: companies invited through the API are activated instantly and `##-transmission-failure-N-##`
  in `comments` simulates failures (see below).

### Vocabulary

- **UID** - 40-char uppercase SHA-1 that uniquely identifies an invoice. Computed as
  `sha1("{vat}-{YYYY-MM-DD}-{branch}-{type}-{series}-{serial}")` over the ISO-8859-7 encoding of the string,
  empty series becomes `0`. `POST /api/v2/uid` does it for you; compute it yourself when the portal is unreachable.
- **MARK (Μ.ΑΡ.Κ.)** - AADE registration number, proof of transmission. Unsigned invoices get a temporary one.
- **Authentication code** - AADE authentication string returned with the MARK.
- **Invoice URL / QR** - `{base}/invoices/{issueYear}-{uid}` and `{base}/invoices/{issueYear}-{uid}/qr`. Predictable, so you can print them before the response arrives.
- **Bucket** - prepaid quota of invoices for a company, optionally per branch, with an expiry.
- **Branch** - `0` is headquarters; other branches are registered with their AADE serial number.

### Issuing an invoice

Two ways, same result:

1. **JSON** (recommended): `POST /api/v2/invoices/json` with the body described in `references/invoice-json.md`.
   The portal builds both the myDATA XML and the PEPPOL/UBL XML.
2. **XML**: `POST /api/v2/invoices` with `aade_invoice` (myDATA XML, field order must match the AADE spec exactly)
   and `peppol_invoice` (PEPPOL BIS 3 / UBL) as strings. `POST /api/v2/transform` converts a JSON body into
   both XMLs (`?output=aade` or `?output=ubl` returns one raw XML) so you can inspect them first.

Success response (200):

```json
{
    "uid": "BF3C…BA1D",
    "mark": "400001929722136",
    "authentication_code": "92A6…786F",
    "transmission_failure": null,
    "remaining_invoices": 1000,
    "total_invoices": 3,
    "url": "https://invoiceportal.gr/invoices/2024-BF3C…BA1D",
    "qr": "https://invoiceportal.gr/invoices/2024-BF3C…BA1D/qr",
    "aade_qr": "https://mydataapidev.aade.gr/TimologioQR/QRInfo?q=…"
}
```

- Re-sending an invoice whose UID was already issued returns the existing MARK instead of a duplicate.
- Status later: `GET /api/v2/invoices/{uid}`. Attach your own PDF: `POST /api/v2/invoices/{uid}/pdf` (multipart field `pdf`).
- Optional `emails: []` on both endpoints sends the invoice link to those addresses.

Errors:

| Status | Body                                                                | Meaning                                                             |
| ------ | ------------------------------------------------------------------- | ------------------------------------------------------------------- |
| 400    | `{"message":"INVALID_COMPANY"}`                                     | Issuer VAT not known / not ACTIVE / not accessible with this key    |
| 400    | `{"message":"INVALID_SIGNATURE"}` or `Invalid Signature on index N` | POS signature unknown, used for another UID, or fails verification  |
| 400    | `{"message":"…","code":217}`                                        | AADE validation error - fix the invoice and resend (code is AADE's) |
| 400    | `This invoice is too old!`                                          | `issue_date` more than 100 days away from today                     |
| 400    | `Sum of invoice payments must not exceed invoice Gross Value`       | Production only                                                     |
| 402    | `{"message":"DEPLETED_INVOICES"}`                                   | No invoices left in the company's buckets for that branch           |
| 422    | Laravel validation errors                                           | Missing/invalid JSON fields                                         |

### Endpoints

| Method & path                                         | Purpose                                                             |
| ----------------------------------------------------- | ------------------------------------------------------------------- |
| `POST /api/v2/invoices/json`                          | Issue invoice from JSON                                             |
| `POST /api/v2/invoices`                               | Issue invoice from myDATA + UBL XML                                 |
| `POST /api/v2/transform?output=aade\|ubl`             | Preview the XMLs a JSON body produces                               |
| `GET /api/v2/invoices/{uid}`                          | UID, MARK, auth code, url, qr                                       |
| `POST /api/v2/invoices/{uid}/pdf`                     | Upload the printed PDF                                              |
| `POST /api/v2/unsigned/json`, `POST /api/v2/unsigned` | Start a pending (unsigned) invoice, get temporary MARK              |
| `POST /api/v2/signature`                              | Get a provider signature for a POS payment                          |
| `POST /api/v2/payments`                               | Replace the payments of an issued invoice (deferred POS)            |
| `POST /api/v2/uid`                                    | Calculate a UID                                                     |
| `POST /api/v2/delivery-notes/cancel`                  | Cancel a 9.3 delivery note                                          |
| `GET /api/v2/order-notes/pending`                     | Open 8.6 order notes per table (F&B)                                |
| `POST /api/v2/webhook`                                | Register the URL that receives async transmission results           |
| `POST /api/v2/companies`                              | Invite a company (+ buckets), returns onboarding link               |
| `GET /api/v2/companies/{vat}/status`                  | `PENDING` / `ACTIVE` / `SUSPENDED` / `BANNED` plus quota per bucket |
| `POST /api/v2/companies/{vat}/resend-email`           | Resend invitation (PENDING only)                                    |
| `POST /api/v2/companies/{vat}/activate`               | Activate after onboarding                                           |
| `POST /api/v2/companies/{vat}/invoices`               | Add buckets                                                         |
| `POST /api/v2/companies/{vat}/branches`               | Create/update a branch by serial number                             |

Request bodies, exact validation rules and responses for all of these are in `references/invoice-json.md`.

### POS flows (Greek B2C law)

Card payments must carry a provider signature that ties the terminal transaction to the invoice.

**Signature**: `POST /api/v2/signature` with `issuer`, `uid`, `payment_amount`, `net_value`, `vat_amount`,
`gross_value`, `terminal`, `type` (one of `viva`, `mellon`, `cardlink`, `epay`, `epay_softpos`, `nexi`,
`worldline`, `edps`, `edps_ecr`, `inss`, `simulator`) and `mark` (only when the invoice already exists,
never the temporary MARK). Returns `{signature, data, provider_id}`. Tips are included in `net_value` and
`gross_value`. A signature is single-use and expires after 24 hours. Send it to the terminal, then include
the result in the invoice as `payment_methods[].provider_data` = `{signature, data, provider_id, transaction_id}`.

1. **Synchronous** (pay at issue time, most common):
   `POST /api/v2/unsigned/json` (temporary MARK, status "Υπό Έκδοση") → `POST /api/v2/signature` with `mark: null`
   → terminal pays → `POST /api/v2/invoices/json` with the same `uid` and `payment_methods[].code = "7"` plus
   `provider_data` → final MARK. Pending invoices must be closed the same day.
2. **Deferred** (issue now, pay later - installments, restaurant bills): issue normally with a non-POS method
   (code `5` on credit is recommended; `7` without signature may be rejected by AADE in the future) → when paid,
   `POST /api/v2/signature` with the real `mark` → terminal pays → `POST /api/v2/payments` with `mark` and
   `payments[]` (`code`, `paid_amount`, `tip`, `signature`, `transaction_id`). This replaces all existing
   payments of the invoice and forwards them to AADE.
3. **Pre-collection** (advance payment): synchronous flow with document type `8.4` (POS receipt of collection).

### Transmission failures (mandatory handling)

|             | Failure 1 - portal unreachable (`ERP_DOWN`)                                                                     | Failure 2 - AADE unreachable (`AADE_DOWN`)                                                                                                                     |
| ----------- | --------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Detected by | You: request fails / times out                                                                                  | Portal: 200 with `mark: null`, `transmission_failure: "AADE_DOWN"`                                                                                             |
| Print       | UID (self-computed), url, QR, and the text **Απώλεια Διασύνδεσης Οντότητας - Παρόχου - Transmission Failure_1** | UID, url, QR, and **Απώλεια Διασύνδεσης Παρόχου - ΑΑΔΕ - Transmission Failure_2**                                                                              |
| Then        | Resend within 24h with `transmission_failure: "ERP_DOWN"` (XML: `<transmissionFailure>1</transmissionFailure>`) | Nothing. Portal retries and calls your webhook with `{vat_number, successes:[{uid, mark, authentication_code}]}`, bearer = the key from `POST /api/v2/webhook` |

Dev only: `comments: "##-transmission-failure-1-##"` makes the request fail, `"##-transmission-failure-2-##"` returns an `AADE_DOWN` response.

### Printing

Every printed invoice must show the UID, MARK, authentication code, the Invoice Portal URL and its QR code.
Both are predictable (`/invoices/{issueYear}-{uid}`), so failures 1 and 2 can still be printed.

### Gotchas (verified against the API source)

- `issue_date` is `Y-m-d H:i:s` in Europe/Athens and must be within 100 days of today.
- `header.series` may be a plain string (`"ΑΛΠ-"`) or `{ "code": "ΑΛΠ-" }`. Empty series means `0`.
- Country codes are ISO 3166-1 alpha-2 (`GR`) for issuer, counterpart and other entities.
- `details[].paid_amount` is the line gross value (net + VAT + fees). Not validated and not used in any check; stored and exported as-is, `0.00` when omitted.
- Line units use `unit.display_name`; `displayName` is silently ignored.
- `details[].tax_exemption` is required when `tax.rate` is 0 (VAT category `7`).
- `counterpart.vat_number` is required for wholesale types (1.x, 2.x, 5.x…); retail (11.x) can omit it and use a generic name.
- Wholesale lines need `income[]` classifications (`E3_561_001` + `category1_1` for goods, `category1_3` for services); retail uses `E3_561_003`.
- Sum of `payment_methods[].amount` may not exceed the gross total (2-cent leeway, enforced in production).
- Restaurant order notes (`8.6`): set `header.special_invoice_category: 12` and `header.table_name`; reference their MARKs in `correlated` on the closing receipt, or cancel with `header.is_cancel_order: true` and `rec_type: 7` negative lines. `GET /api/v2/order-notes/pending?vat_number=…&branch=0&table=A1` lists what is still open.
- Only `9.3` delivery notes can be cancelled (`POST /api/v2/delivery-notes/cancel`); other documents are reversed with credit notes (`5.1`, `11.4`).
- `POST /api/v2/companies` looks the VAT number up at AADE; an unknown VAT returns 400 `Please Enter a Valid Vat Number`. In dev the returned link is a dummy and the company is already active.
