# Examples

Replace `$KEY` and use `https://dev.invoiceportal.gr` while developing.

## Minimal retail receipt (11.1), cash

```bash
curl -X POST https://dev.invoiceportal.gr/api/v2/invoices/json \
  -H "Authorization: Bearer $KEY" -H "Accept: application/json" -H "Content-Type: application/json" \
  -d @receipt.json
```

`receipt.json`

```json
{
  "issue_date": "2026-09-10 09:14:58",
  "header": { "code": "11.1", "series": "ΑΛΠ-", "serial_number": 50 },
  "currency": { "code": "EUR", "exchange_rate": "1" },
  "issuer": {
    "vat_number": "801082480", "name": "Business Cloud", "country": "GR",
    "tax_office": "ΚΕΦΟΔΕ ΑΤΤΙΚΗΣ", "activity": "ΔΡΑΣΤΗΡΙΟΤΗΤΕΣ ΠΡΟΓΡΑΜΜΑΤΙΣΜΟΥ", "branch": 0,
    "address": { "postal_code": "11528", "city": "Αθήνα", "street": "Μιχαλακοπούλου", "number": "28" }
  },
  "counterpart": { "name": "Πελάτης Λιανικής", "country": "GR", "branch": 0 },
  "payment_methods": [ { "code": "3", "amount": "124.00" } ],
  "gross_value": "124.00",
  "details": [
    {
      "line_number": 1, "name": "EXAMPLE PRODUCT", "quantity": "1.00",
      "price_per_unit": "100.00", "net_value": "100.00", "paid_amount": "124.00",
      "tax": { "code": "1", "rate": "24.00", "value": "24.00" },
      "unit": { "code": "1", "display_name": "ΤΕΜ" },
      "income": [ { "type": "E3_561_003", "category": "category1_1", "amount": 100 } ]
    }
  ]
}
```

## Receipt with a plastic bag fee (fee code 8)

Second line, zero price, fee 0.07 plus 24% VAT on the fee:

```json
{
  "line_number": 2, "rec_type": 2, "name": "PLASTIC BAG", "quantity": "1.00",
  "price_per_unit": "0.00", "net_value": "0.00", "paid_amount": "0.09",
  "tax": { "code": "1", "rate": "24.00", "value": "0.02" },
  "fee": { "code": "8", "amount": "0.07" }
}
```

Totals: `gross_value` and the payment amount become `124.09`.

## B2B sales invoice (1.1), on credit

```json
{
  "issue_date": "2026-09-10 12:00:00",
  "header": { "code": "1.1", "series": "ΤΔΑ-Α", "serial_number": 1201 },
  "currency": { "code": "EUR" },
  "issuer": { "...": "as above" },
  "counterpart": {
    "name": "ΠΕΛΑΤΗΣ ΑΕ", "vat_number": "998914851", "country": "GR",
    "tax_office": "ΦΑΕ ΑΘΗΝΩΝ", "activity": "ΕΜΠΟΡΙΟ", "branch": 0,
    "address": { "postal_code": "10431", "city": "Αθήνα", "street": "Πατησίων", "number": "1" }
  },
  "payment_methods": [ { "code": "5", "amount": "248.00" } ],
  "gross_value": "248.00",
  "details": [
    {
      "line_number": 1, "name": "Service", "quantity": "2", "price_per_unit": "100.00",
      "net_value": "200.00", "paid_amount": "248.00",
      "tax": { "code": "1", "rate": "24.00", "value": "48.00" },
      "unit": { "code": "1" },
      "income": [ { "type": "E3_561_001", "category": "category1_3", "amount": 200 } ]
    }
  ]
}
```

## Credit note (5.1) correlated to a MARK

Same shape as the invoice it reverses, with `"header": {"code": "5.1", ...}` and `"correlated": [400001929722136]`.
Amounts stay positive.

## Synchronous POS flow

1. Start the pending invoice. The POS line may be sent without `provider_data` at this stage.

```bash
curl -X POST $BASE/api/v2/unsigned/json -H "Authorization: Bearer $KEY" -d @receipt.json
```

Response: `{ "uid": "...", "mark": "40000...", "authentication_code": null }`.

2. Ask for a signature with `mark: null` (never the temporary MARK).

```bash
curl -X POST $BASE/api/v2/signature -H "Authorization: Bearer $KEY" -d '{
  "issuer": "801082480", "uid": "D4EB…4D54", "payment_amount": "124.00",
  "net_value": "100.00", "vat_amount": "24.00", "gross_value": "124.00",
  "terminal": "16000000", "type": "viva", "mark": null }'
```

Response: `{ "signature": "MEUC…", "data": "D4EB…;…;16000000", "provider_id": "123" }`.

3. Charge the card through the provider SDK with `signature` and `data`; keep the transaction id.

4. Finalise with the same `uid`, now with the signed POS payment:

```json
"payment_methods": [ { "code": "7", "amount": "124.00",
  "provider_data": { "signature": "MEUC…", "data": "D4EB…", "provider_id": "123", "transaction_id": "9258…" } } ]
```

```bash
curl -X POST $BASE/api/v2/invoices/json -H "Authorization: Bearer $KEY" -d @receipt-signed.json
```

Response carries the final `mark` and `authentication_code`.

## Deferred POS payment on an issued invoice

Signature with the real MARK, then replace the invoice's payments:

```bash
curl -X POST $BASE/api/v2/signature -H "Authorization: Bearer $KEY" -d '{
  "issuer": "801082480", "uid": "D4EB…4D54", "mark": "400001929592800",
  "payment_amount": "124.00", "net_value": "100.00", "vat_amount": "24.00",
  "gross_value": "124.00", "terminal": "16000000", "type": "mellon" }'

curl -X POST $BASE/api/v2/payments -H "Authorization: Bearer $KEY" -d '{
  "mark": "400001929592800",
  "payments": [ { "code": "7", "paid_amount": "124.00", "tip": "0",
                  "signature": "MEUC…", "transaction_id": "9258762217454285091123" } ] }'
```

## Other calls

Invoice status:

```bash
curl $BASE/api/v2/invoices/D4EB1048870839BCAB165550D388EFBCA2134D54 -H "Authorization: Bearer $KEY"
```

Compute a UID:

```bash
curl -X POST $BASE/api/v2/uid -H "Authorization: Bearer $KEY" \
  -d '{"issuer":"801082480","date":"2026-09-10","branch":0,"type":"11.1","series":"ΑΛΠ-","serial_number":50}'
```

Preview the XML a JSON body produces:

```bash
curl -X POST "$BASE/api/v2/transform?output=aade" -H "Authorization: Bearer $KEY" -d @receipt.json
```

Upload the printed PDF:

```bash
curl -X POST $BASE/api/v2/invoices/D4EB…4D54/pdf -H "Authorization: Bearer $KEY" -F pdf=@invoice.pdf
```

Register the webhook for AADE-down results:

```bash
curl -X POST $BASE/api/v2/webhook -H "Authorization: Bearer $KEY" -d '{"url":"https://example.com/invoice-portal"}'
```

Onboard a company, check it, add a branch:

```bash
curl -X POST $BASE/api/v2/companies -H "Authorization: Bearer $KEY" -d '{
  "email": "admin@example.com", "vat_number": "998914851", "send_email": true,
  "buckets": [ { "branch": null, "invoices": 1000, "expires_at": "2027-12-31T23:59:59Z" } ] }'
curl $BASE/api/v2/companies/998914851/status -H "Authorization: Bearer $KEY"
curl -X POST $BASE/api/v2/companies/998914851/branches -H "Authorization: Bearer $KEY" \
  -d '{"serial_number":1,"street":"Μιχαλακοπούλου 38","city":"Αθήνα","zip_code":"11528"}'
```

Open F&B order notes for a table:

```bash
curl "$BASE/api/v2/order-notes/pending?vat_number=998914851&branch=0&table=A1" -H "Authorization: Bearer $KEY"
```

## UID in code

```python
import hashlib
def uid(vat, date, branch, type_, series, serial):
    s = f"{vat}-{date}-{branch}-{type_}-{series or '0'}-{serial}"
    return hashlib.sha1(s.encode("iso-8859-7")).hexdigest().upper()
```

## Minimal receipt as myDATA XML (for `POST /api/v2/invoices`)

```xml
<?xml version="1.0" encoding="utf-8"?>
<InvoicesDoc xmlns="http://www.aade.gr/myDATA/invoice/v1.0"
    xmlns:icls="https://www.aade.gr/myDATA/incomeClassificaton/v1.0"
    xmlns:ecls="https://www.aade.gr/myDATA/expensesClassificaton/v1.0">
  <invoice>
    <issuer><vatNumber>801082480</vatNumber><country>GR</country><branch>0</branch></issuer>
    <invoiceHeader>
      <series>ΑΛΠ-</series><aa>50</aa><issueDate>2026-09-10</issueDate>
      <invoiceType>11.1</invoiceType><currency>EUR</currency><exchangeRate>1</exchangeRate>
    </invoiceHeader>
    <paymentMethods><paymentMethodDetails><type>3</type><amount>124.00</amount></paymentMethodDetails></paymentMethods>
    <invoiceDetails>
      <lineNumber>1</lineNumber><quantity>1</quantity><measurementUnit>1</measurementUnit>
      <netValue>100.00</netValue><vatCategory>1</vatCategory><vatAmount>24.00</vatAmount>
      <incomeClassification>
        <icls:classificationType>E3_561_003</icls:classificationType>
        <icls:classificationCategory>category1_1</icls:classificationCategory>
        <icls:amount>100.00</icls:amount>
      </incomeClassification>
    </invoiceDetails>
    <invoiceSummary>
      <totalNetValue>100.00</totalNetValue><totalVatAmount>24.00</totalVatAmount>
      <totalWithheldAmount>0.00</totalWithheldAmount><totalFeesAmount>0.00</totalFeesAmount>
      <totalStampDutyAmount>0.00</totalStampDutyAmount><totalOtherTaxesAmount>0.00</totalOtherTaxesAmount>
      <totalDeductionsAmount>0.00</totalDeductionsAmount><totalGrossValue>124.00</totalGrossValue>
      <incomeClassification>
        <icls:classificationType>E3_561_003</icls:classificationType>
        <icls:classificationCategory>category1_1</icls:classificationCategory>
        <icls:amount>100.00</icls:amount>
      </incomeClassification>
    </invoiceSummary>
  </invoice>
</InvoicesDoc>
```

Field order must follow the AADE XSD exactly. Omit `uid` and `downloadingInvoiceUrl`; the portal sets them.

## Minimal receipt as PEPPOL UBL (for `POST /api/v2/invoices`)

```xml
<?xml version="1.0" encoding="UTF-8"?>
<Invoice xmlns="urn:oasis:names:specification:ubl:schema:xsd:Invoice-2"
    xmlns:cac="urn:oasis:names:specification:ubl:schema:xsd:CommonAggregateComponents-2"
    xmlns:cbc="urn:oasis:names:specification:ubl:schema:xsd:CommonBasicComponents-2">
  <cbc:CustomizationID>urn:cen.eu:en16931:2017#compliant#urn:fdc:peppol.eu:2017:poacc:billing:3.0</cbc:CustomizationID>
  <cbc:ProfileID>urn:fdc:peppol.eu:2017:poacc:billing:01:1.0</cbc:ProfileID>
  <cbc:ID>801082480|10/09/2026|0|11.1|ΑΛΠ-|50</cbc:ID>
  <cbc:IssueDate>2026-09-10</cbc:IssueDate>
  <cbc:InvoiceTypeCode>380</cbc:InvoiceTypeCode>
  <cbc:DocumentCurrencyCode>EUR</cbc:DocumentCurrencyCode>
  <cac:OrderReference><cbc:ID>NA</cbc:ID></cac:OrderReference>
  <cac:AdditionalDocumentReference><cbc:ID>0</cbc:ID><cbc:DocumentDescription>##M.AR.K##</cbc:DocumentDescription></cac:AdditionalDocumentReference>
  <cac:AdditionalDocumentReference><cbc:ID>0</cbc:ID><cbc:DocumentDescription>##AUTHCODE##</cbc:DocumentDescription></cac:AdditionalDocumentReference>
  <cac:AdditionalDocumentReference><cbc:ID>0</cbc:ID><cbc:DocumentDescription>##INVOICE|URL##</cbc:DocumentDescription>
    <cac:Attachment><cac:ExternalReference><cbc:URI>https://invoiceportal.gr/invoices/2026-UID</cbc:URI></cac:ExternalReference></cac:Attachment>
  </cac:AdditionalDocumentReference>
  <cac:AccountingSupplierParty><cac:Party>
    <cbc:EndpointID schemeID="9933">801082480</cbc:EndpointID>
    <cac:PartyName><cbc:Name>Business Cloud</cbc:Name></cac:PartyName>
    <cac:PostalAddress><cbc:StreetName>Μιχαλακοπούλου 28</cbc:StreetName><cbc:CityName>Αθήνα</cbc:CityName><cbc:PostalZone>11528</cbc:PostalZone>
      <cac:Country><cbc:IdentificationCode>GR</cbc:IdentificationCode></cac:Country></cac:PostalAddress>
    <cac:PartyTaxScheme><cbc:CompanyID>EL801082480</cbc:CompanyID><cac:TaxScheme><cbc:ID>VAT</cbc:ID></cac:TaxScheme></cac:PartyTaxScheme>
    <cac:PartyLegalEntity><cbc:RegistrationName>Business Cloud</cbc:RegistrationName></cac:PartyLegalEntity>
  </cac:Party></cac:AccountingSupplierParty>
  <cac:AccountingCustomerParty><cac:Party>
    <cac:PartyName><cbc:Name>Πελάτης Λιανικής</cbc:Name></cac:PartyName>
    <cac:PostalAddress><cac:Country><cbc:IdentificationCode>GR</cbc:IdentificationCode></cac:Country></cac:PostalAddress>
    <cac:PartyTaxScheme><cbc:CompanyID>EL000000000</cbc:CompanyID><cac:TaxScheme><cbc:ID>VAT</cbc:ID></cac:TaxScheme></cac:PartyTaxScheme>
    <cac:PartyLegalEntity><cbc:RegistrationName>Πελάτης Λιανικής</cbc:RegistrationName></cac:PartyLegalEntity>
  </cac:Party></cac:AccountingCustomerParty>
  <cac:PaymentMeans><cbc:PaymentMeansCode name="Μετρητά">3</cbc:PaymentMeansCode></cac:PaymentMeans>
  <cac:TaxTotal><cbc:TaxAmount currencyID="EUR">24.00</cbc:TaxAmount>
    <cac:TaxSubtotal><cbc:TaxableAmount currencyID="EUR">100.00</cbc:TaxableAmount><cbc:TaxAmount currencyID="EUR">24.00</cbc:TaxAmount>
      <cac:TaxCategory><cbc:ID>S</cbc:ID><cbc:Percent>24.00</cbc:Percent><cac:TaxScheme><cbc:ID>VAT</cbc:ID></cac:TaxScheme></cac:TaxCategory>
    </cac:TaxSubtotal></cac:TaxTotal>
  <cac:LegalMonetaryTotal>
    <cbc:LineExtensionAmount currencyID="EUR">100.00</cbc:LineExtensionAmount>
    <cbc:TaxExclusiveAmount currencyID="EUR">100.00</cbc:TaxExclusiveAmount>
    <cbc:TaxInclusiveAmount currencyID="EUR">124.00</cbc:TaxInclusiveAmount>
    <cbc:PayableAmount currencyID="EUR">124.00</cbc:PayableAmount>
  </cac:LegalMonetaryTotal>
  <cac:InvoiceLine><cbc:ID>1</cbc:ID><cbc:InvoicedQuantity unitCode="EA">1</cbc:InvoicedQuantity>
    <cbc:LineExtensionAmount currencyID="EUR">100.00</cbc:LineExtensionAmount>
    <cac:Item><cbc:Name>EXAMPLE PRODUCT</cbc:Name>
      <cac:ClassifiedTaxCategory><cbc:ID>S</cbc:ID><cbc:Percent>24.00</cbc:Percent><cac:TaxScheme><cbc:ID>VAT</cbc:ID></cac:TaxScheme></cac:ClassifiedTaxCategory>
    </cac:Item>
    <cac:Price><cbc:PriceAmount currencyID="EUR">100.00</cbc:PriceAmount></cac:Price>
  </cac:InvoiceLine>
</Invoice>
```

The portal cross-checks totals and parties between the two XMLs, then fills `##M.AR.K##`, `##AUTHCODE##` and the URL.
