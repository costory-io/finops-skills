# Gauge and pivot-table widgets

Loaded from the `dashboards` skill. Both widgets render broken (not rejected) when a setting is left to its default, so set every field shown here.

## Gauge

The "budget + cost pair needs no config" default only works when the cost query is the budget's *related cost*: same metric, `groupBy` equal to the budget's line dimension, no extra filter, same `rollingAggregation`. A plain cost query next to a budget query does not match, so the gauge has no max and renders empty. Set the roles explicitly:

```json
{
  "title": "Budget consumption",
  "w": 4, "h": 4,
  "queries": [
    { "type": "cost", "name": "a", "alias": "Cost", "chartType": "GAUGE" },
    { "type": "budget", "name": "b", "alias": "Budget", "budgetId": "<budgetVersionId>", "chartType": "GAUGE" }
  ],
  "displayOptions": {
    "gauge": {
      "value": "a",
      "max": { "kind": "query", "query": "b" },
      "thresholds": {
        "base": { "status": "good", "label": "On track" },
        "steps": [
          { "from": 90, "status": "warning", "label": "Close to budget" },
          { "from": 100, "status": "bad", "label": "Over budget" }
        ]
      }
    }
  }
}
```

With no budget, use `"max": { "kind": "fixed", "value": 50000 }` (in the value's unit; for `%` values 1 = 100%). Threshold `from` is a % of the max (80 = 80%). Statuses: `good` / `warning` / `bad` / `neutral`.

## Pivot table

A `TABLE` with a `groupBy` and two or more series (e.g. cost vs budget by budget line) needs `displayOptions.pivot`, otherwise the series are not laid out side by side. Widgets have no `groupBy` field: set it on the cost **and** budget queries (budget queries never inherit the dashboard `groupBy`).

```json
{
  "title": "Cost vs budget by line",
  "aggBy": "Period",
  "w": 12, "h": 5,
  "queries": [
    { "type": "cost", "name": "a", "alias": "Cost", "groupBy": "<budget line dimension>", "chartType": "TABLE" },
    { "type": "budget", "name": "b", "alias": "Budget", "budgetId": "<budgetVersionId>", "groupBy": "<budget line dimension>", "chartType": "TABLE" },
    { "type": "formula", "name": "c", "alias": "Variance %", "formula": "a / b - 1", "unitOverride": "%", "chartType": "TABLE" }
  ],
  "displayOptions": { "pivot": { "rows": ["groupBy"], "columns": ["query"] }, "showTotal": true }
}
```

Each of `groupBy` / `query` / `time` may appear at most once across `rows` + `columns`. A grouped table must place `groupBy` on one axis.

## Verify after saving

- `get_dashboard_widget_image` on each gauge: the needle and the max must be drawn. An empty gauge or "Pick a max" text means the max did not resolve.
- `get_dashboard_widget_data` and `get` on each pivot table (tables do not render as PNG): the series are present and `displayOptions.pivot` is saved.
