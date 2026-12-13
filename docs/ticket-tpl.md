# [Short title starting with a verb: "Add date range filter to Orders page"]

## Goal
1–3 sentences: what problem this solves and for whom.
Example: Users currently have to scroll through thousands of orders.
They need to filter by date range to quickly find orders from a given
week or month.

## Context
- Current behavior: ...
- Relevant files/modules: `src/pages/orders/OrderList.tsx`, `api/orders.ts`
- Pattern to follow: the status filter in `StatusFilter.tsx` does
  something similar

## Requirements
1. Add a date range picker above the orders table
2. `GET /orders` API accepts new `from` and `to` params (ISO date)
3. Filter values persist in URL query params

## Out of Scope (DO NOT)
- Do not change the existing table UI
- Do not add a new date picker library; use the existing component
- Do not refactor code outside the relevant files

## Acceptance Criteria
- [ ] Selecting Nov 1–Nov 15 shows only orders within that range
- [ ] Reloading the page keeps the filter applied
- [ ] If `from` > `to`, show a validation error and do not call the API
- [ ] New tests cover the API filter; all existing tests still pass

## How to Verify
- `npm run test`
- `npm run lint`
- Manually open `/orders?from=2026-11-01&to=2026-11-15` and check results

## Constraints / Notes
- Timezone: store and compare dates in UTC
- If anything is unclear, ask before making assumptions
