# Budget vs actual (budget-monitoring dashboard)

**When:** *"dashboard for budget vs actual"*, *"track burn vs budget daily"*, *"are we on pace vs budget?"*, *"budget monitoring dashboard with gauges"*. This is a standing dashboard, not a one-shot query.
**Audience:** FinOps, finance, or an eng lead watching burn against budget.
**Outcome:** a dashboard with gauges (consumption vs budget), cumulated cost vs cumulated budget, and a pivoted cost-vs-budget table by budget line, so overspend shows up before the period closes.

## Tool sequence

1. `get_context` → currency
2. `search` `{ type: ["budgets"], query: "[BUDGET_KEYWORD]" }` → parent budget `id` (confirm which budget if there are several)
3. `get` that id → `[BUDGET_VERSION_ID]`, `costMetricId`, `currency`, `groupBy` (the budget line dimension, `[BUDGET_LINE_DIM]`), `howToQueryAlignedCost`
4. **Propose the widget spec and wait for an explicit yes** (see *Confirm before build*). Picking a budget is not approval of the spec.
5. `query` once with the gauge series (`value` + `max` legs) and once with the table series to check the numbers before create
6. `create_dashboard` with the skeleton below
7. **Verify every widget** (see *Verify after build*), then reply with the URL and what you checked

## Widget menu

| # | Widget | Chart | Required settings (never leave to defaults) |
|---|---|---|---|
| 1 | How to read this | text | budget name, metric, period |
| 2 | Budget consumption YTD | `GAUGE` | `displayOptions.gauge.value` = cost, `max` = `{ kind: "query", query: <budget> }`, `thresholds` |
| 3 | Current month vs budget | `GAUGE`, widget `datePreset: "CURRENT_MONTH"` | same as #2 |
| 4 | Year-end forecast vs budget | `GAUGE`, `CURRENT_YEAR`, `colorBy: "forecast"` | same as #2 |
| 5 | Cumulated cost vs cumulated budget | `LINE` + `AREA`, `aggBy: "Day"` | same `rollingAggregation` on both legs |
| 6 | Monthly cost vs budget | `BAR` + `LINE`, `aggBy: "Month"` | – |
| 7 | Variance % | formula `a / b - 1` | hide inputs with `visible: false` |
| 8 | Cost vs budget by budget line | `TABLE` | `groupBy: [BUDGET_LINE_DIM]` on the cost and budget queries **and** `displayOptions.pivot: { rows: ["groupBy"], columns: ["query"] }` |

Default build: 1, 2, 3, 5, 8. Add 4, 6, 7 on request.

## Payload skeleton

```json
{
  "name": "Budget monitoring — [BUDGET_NAME]",
  "dashboardContext": {
    "datePreset": "CURRENT_YEAR",
    "metricId": "[COST_METRIC_ID]",
    "currency": "[CURRENCY]",
    "groupBy": null
  },
  "widgets": [
    {
      "type": "text",
      "title": "How to read this",
      "textContent": "## [BUDGET_NAME]\n\nGauges compare **cost** against the **budget** (the needle is cost, the max is the budget). The cumulated chart shows whether spend is on pace. The table compares cost and budget for each budget line.",
      "w": 12,
      "h": 2
    },
    {
      "title": "Budget consumption (YTD)",
      "w": 4,
      "h": 4,
      "queries": [
        { "type": "cost", "name": "a", "alias": "Cost", "chartType": "GAUGE" },
        { "type": "budget", "name": "b", "alias": "Budget", "budgetId": "[BUDGET_VERSION_ID]", "chartType": "GAUGE" }
      ],
      "displayOptions": {
        "gauge": {
          "value": "a",
          "max": { "kind": "query", "query": "b" },
          "thresholds": {
            "base": { "status": "good", "label": "On track" },
            "steps": [
              { "from": 90, "status": "warning", "label": "Close to budget", "forecastLabel": "Forecast close to budget" },
              { "from": 100, "status": "bad", "label": "Over budget", "forecastLabel": "Forecast over budget" }
            ]
          }
        }
      }
    },
    {
      "title": "Cumulated cost vs budget (daily)",
      "aggBy": "Day",
      "w": 12,
      "h": 4,
      "queries": [
        {
          "type": "cost", "name": "a", "alias": "Cumulated cost", "chartType": "LINE",
          "rollingAggregation": { "aggregator": "SUM", "window": { "preset": "MONTH" } }
        },
        {
          "type": "budget", "name": "b", "alias": "Cumulated budget", "budgetId": "[BUDGET_VERSION_ID]", "chartType": "AREA",
          "rollingAggregation": { "aggregator": "SUM", "window": { "preset": "MONTH" } }
        }
      ]
    },
    {
      "title": "Cost vs budget by budget line",
      "aggBy": "Period",
      "w": 12,
      "h": 5,
      "queries": [
        { "type": "cost", "name": "a", "alias": "Cost", "groupBy": "[BUDGET_LINE_DIM]", "chartType": "TABLE" },
        { "type": "budget", "name": "b", "alias": "Budget", "budgetId": "[BUDGET_VERSION_ID]", "groupBy": "[BUDGET_LINE_DIM]", "chartType": "TABLE" },
        { "type": "formula", "name": "c", "alias": "Variance %", "formula": "a / b - 1", "unitOverride": "%", "chartType": "TABLE" }
      ],
      "displayOptions": {
        "pivot": { "rows": ["groupBy"], "columns": ["query"] },
        "showTotal": true
      }
    }
  ]
}
```

For the month gauge (#3), copy #2 and set the widget `datePreset: "CURRENT_MONTH"`. For the forecast gauge (#4), copy #2 and add `"colorBy": "forecast"`. Use `MTD`/`YTD` instead of `CURRENT_*` if the user wants observed cost only, with no forecast.

Frozen rules:
- `budgetId` is the **`budgetVersionId` from `get`**, never the parent id from `search`.
- **Every gauge sets `displayOptions.gauge.value` and `max` explicitly.** The "budget + cost pair needs no config" default only applies when the cost query is the budget's *related cost*: same metric, `groupBy` equal to the budget's line dimension, no extra filter, and the same `rollingAggregation`. A plain cost query does not match, the gauge gets no max, and it renders empty. Naming the roles removes that dependency.
- In a gauge, every visible query has `chartType: "GAUGE"`. Hide formula inputs with `visible: false`.
- **A cost-vs-budget table by line always sets `displayOptions.pivot`.** Without it the table is long-form (one row per line × series), not side by side.
- Both legs of a cumulated chart use the same `rollingAggregation` window.
- Keep `dashboardContext.groupBy: null` so gauges and charts are not split by an inherited dimension. Widgets have no `groupBy` field: set `groupBy` on the table's cost **and** budget queries (budget queries never inherit it).

## Confirm before build

Send the spec as a list and wait for an explicit "go". For each widget give:
1. Gauges: value query, max (budget query or a fixed number), thresholds, period (`CURRENT_*` with forecast or `MTD`/`YTD` without).
2. Table: rows (budget lines), columns (Cost, Budget, Variance %), sort, total row.
3. Charts: grain, rolling window, chart types.
4. Which budget (name + `budgetVersionId`), currency and metric that match it.

## Verify after build

Do not report the dashboard as done until this passes:
1. `get_dashboard_widget_data` on **every** widget: no empty series, and the cost and budget totals match the pre-create `query`.
2. `get_dashboard_widget_image` on **every gauge**: the needle and max are drawn, and the % of budget matches cost / budget. An empty gauge or `emptyText` means the max did not resolve.
3. `get` the dashboard: each table widget has `displayOptions.pivot`, and each gauge has `displayOptions.gauge.value` and `max`.
4. In the reply, say which widgets were checked by data and which by image. Do not describe a widget you have not checked.

## Gotchas

- The parent budget id from `search` is not the `budgetId` for a series. Always resolve it through `get`.
- Daily **without** rolling aggregation shows each day's spend against that day's slice of the budget. That is usually wrong for "pace vs budget", so keep the monthly rolling window.
- Align currency and cost metric with the budget (`costMetricId`, `currency` from `get`). A mismatch gives a wrong ratio without any error.
- `get_dashboard_widget_image` does not render table-only widgets. Check tables with `get_dashboard_widget_data` and `get`.

**Brief:** *"Budget monitoring dashboard on [budget name] ([budgetVersionId]), [CURRENT_YEAR|MTD|YTD]: gauges (value = cost, max = budget, thresholds 90/100), cumulated cost vs budget, pivoted cost/budget/variance table by [BUDGET_LINE_DIM]."*

**→ Hand off to `dashboards`** (create). For ad-hoc numbers only → `query` Workflow F.
