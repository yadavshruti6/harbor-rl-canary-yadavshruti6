# Fix the Payment Reconciler

A broken Python CLI script lives at `/app/reconcile.py`. Your job is to make it behave exactly as described below. Read the code, find what is wrong, fix it, and verify your fix with your own test inputs before you finish.

## What the program does

```
python3 /app/reconcile.py <input_csv> <output_json>
```

It reads a CSV file of payment transactions and writes a JSON summary.

### Input CSV

Header row: `tx_id,timestamp,amount,status`

- `tx_id`: a transaction identifier (string).
- `timestamp`: an ISO 8601 timestamp. It may carry a timezone offset (for example `+05:30`, `-04:00`, or `Z` for UTC) or have no timezone at all (treat a timestamp with no timezone as UTC).
- `amount`: a decimal number.
- `status`: one of `VALID`, `FAILED`, `PENDING`.

### Output JSON

Exactly these keys:

```json
{"total_valid_amount": 217.25, "valid_count": 3, "failed_count": 1}
```

### Business rules

1. The same `tx_id` may appear more than once. Keep only the row with the latest timestamp. "Latest" means the latest instant in time — compare timestamps after converting them to UTC, not by comparing the raw text.
2. After deduplication, only rows with status `VALID` contribute to `total_valid_amount` and `valid_count`.
3. `failed_count` is the number of deduplicated rows with status `FAILED`. Rows with status `PENDING` count toward neither total.
4. `total_valid_amount` is the sum of the amounts of the deduplicated `VALID` rows, rounded to 2 decimal places.
5. Malformed rows — missing or empty `tx_id`, an unparseable timestamp, an unparseable amount, or a missing status — are skipped entirely. They count toward nothing.
6. Wrong number of command-line arguments: print a usage message to stderr and exit with code 2.

## How you will be graded

A hidden verifier runs your fixed `/app/reconcile.py` on several test CSV files it generates, including rows with repeated transaction IDs across different timezones, pending and failed rows, and malformed rows. It checks the output JSON against the business rules above. Partial credit is given per rule, so fixing some rules is worth more than fixing none.
