# Olist: revenue retention, cohort churn and anomaly diagnostics

## Executive summary
Delivered item revenue for Jan–Aug 2018 was **141% higher** than for Jan–Aug 2017, but it was roughly flat through 2018, and it depends almost entirely on new buyers.

| Headline (Jan 2017 – Aug 2018) | Value |
|---|---|
| Item revenue, delivered orders | R$13.18M |
| Share of revenue from returning customers (after their cohort month) | 1.8% |
| Month-1 / month-6 customer retention | 0.48% / 0.23% |
| Month-1 / month-12 revenue retention | 0.47% / 0.16% |
| Quarterly NRR / GRR (range over 5 quarters) | 0.7–1.0% / 0.5–0.7% |
| 90-day / 180-day churn | 98.7% / 98.0% |

![Revenue](reports/figures/01_revenue_new_vs_returning.png)

## Findings

**1. Retention is very low in every cohort.** No monthly cohort has as much as 1% of its customers buying in any later month. Later purchases add only a few percent to first-month revenue.

<img width="1300" height="910" alt="02_cohort_retention_heatmap" src="https://github.com/user-attachments/assets/b1e47d51-547d-49b9-acd8-35e1dc687184" />
<img width="1300" height="585" alt="03_cumulative_revenue" src="https://github.com/user-attachments/assets/8d48137e-5021-40f8-84af-29e416b7042f" />
<img width="1300" height="585" alt="04_cohort_churn" src="https://github.com/user-attachments/assets/969b8ccd-63fe-4bf1-8c56-4c1b90f855cd" />


**2. Order anomalies cluster around identifiable periods.** 28 days have |robust z| ≥ 4.
- Black Friday, 24 Nov 2017: 1,147 orders against a same-weekday median of 134.
- 21–31 May 2018: orders were 44% below baseline. This coincides with Brazil's national truckers' strike, which is outside knowledge and not tested by this data.
- Other flags (for example 21 and 26 June 2017) have no explanation here; check them against platform logs.

<img width="1300" height="585" alt="05_daily_anomalies" src="https://github.com/user-attachments/assets/33bb50f1-c3b4-45ed-9800-90126117c87c" />


**3. The Feb–Mar 2018 lateness spike was mainly a transit problem.** Compared with Jun 2017–Jan 2018:
- The late rate rose from 6.1% to 16.6%.
- Carrier transit time rose from 9.8 to 13.2 days. Seller handling stayed at 3.4 days.
- RJ, SP and MG account for 58% of the excess late orders (summing states that got worse).
- Across the whole period, late orders average 2.27 stars and on-time orders 4.29.

<img width="1300" height="780" alt="06_late_rate_reviews" src="https://github.com/user-attachments/assets/06f51a43-0fe1-435a-9f0f-6226f8a8e18b" />

**4. A bad first experience goes with fewer repeats, but does not explain the low retention.**

| First order | 180-day repeat | Comparison | p-value |
|---|---|---|---|
| Review 4–5 stars vs 1–2 | 1.81% | 1.39% (n=6,261) | 0.017 |
| On time vs late | 1.77% | 1.35% (n=2,665) | 0.11 (not conclusive) |

Even the best group repeats at under 2%. These are associations, not causal effects.

<img width="1300" height="910" alt="07_repeat_drivers" src="https://github.com/user-attachments/assets/b68a9332-7890-42b9-92fd-c77561d36716" />


## Recommendations
| # | Action | Evidence | How to judge it |
|---|---|---|---|
| 1 | Plan acquisition to pay back on the first order; do not assume repeat revenue. | Returning share 1.8% | Contribution margin per first order (needs cost data) |
| 2 | A/B test a post-delivery second-purchase offer with a holdout, starting with sports/leisure and bed/bath/table. | Higher observed repeat in those categories (many categories compared, so treat as a lead) | 180-day repeat and margin after discount. About 3,500 customers per arm detects +1 point; about 24,000 detects +0.35 points (80% power, 5% two-sided) |
| 3 | Alert on carrier transit time by state, starting with RJ, SP and MG. Justify it by customer satisfaction, not promised retention. | Findings 3 and 4 | Late rate, review score |
| 4 | Agree carrier capacity and realistic delivery promises before Black Friday. | Orders 8.6× baseline; late rate 4.2% in Oct vs 12.4% in Nov 2017 | November late rate |
| 5 | Run the anomaly query daily, next to a calendar of promotions and outside events. | Finding 2 | Time to detect and explain a flag |

**Size of the prize (scenario, not forecast):** one extra point of repeat rate on about 76,000 new customers a year, at R$126 per second order, is about **R$97,000 a year** in item revenue (not margin). Budget retention work accordingly.

## Metric definitions
| Metric | Definition |
|---|---|
| Customer | `customer_unique_id` (`customer_id` changes on every order) |
| Revenue | Sum of item `price` on `delivered` orders, excluding freight; dated by purchase |
| Cohort | Month of first delivered purchase |
| Customer retention, month N | Cohort customers buying in month N ÷ cohort size |
| Revenue retention, month N | Cohort revenue in month N ÷ its month-0 revenue (pooled across observable cohorts) |
| Cumulative revenue multiple | Cohort revenue through month N ÷ month-0 revenue |
| NRR (marketplace analogue) | Next-quarter spend of this quarter's buyers ÷ their spend this quarter |
| GRR (analogue) | Same, with each customer's next-quarter spend capped at the current amount |
| N-day churn | No purchase on a later calendar day within N days of the first; only customers observable for all N days |
| 180-day repeat (drivers) | Clock starts after first order is delivered and reviewed |
| Late | Delivered after the estimated delivery date |
| Robust z | (orders − median of previous 8 same weekdays) ÷ max(1.4826·MAD, √median) |

## Reproduce
Tested with Python 3.12 on Linux. Needs internet access on the first run.
```bash
python3.12 -m venv .venv
source .venv/bin/activate          # Windows: .venv\Scripts\activate
pip install -r requirements.txt
python run_all.py                  # download, SQL, notebook, tests
```

## Layout
| Path | Contents |
|---|---|
| `sql/00`–`06` | Staging joins, data quality, KPIs, retention, churn, anomalies, drivers |
| `src/pipeline.py` | Checksummed download, DuckDB build, query runner |
| `analysis/eda.py` | Documented EDA (source of the notebook) |
| `notebooks/eda.ipynb` | Executed notebook, regenerated by `run_all.py` |
| `tests/` | Pandas recalculation of revenue, cohort and churn figures from the raw CSVs |
| `reports/` | Figures, result tables, `summary.json` |

## Data and limitations
- Source: [olist/work-at-olist-data](https://github.com/olist/work-at-olist-data), pinned to commit `d9e4980`. 99,441 orders; seven related tables used. Raw data is not included here.
- That repository carries an MIT licence. The Kaggle release of the Olist data is listed as CC BY-NC-SA 4.0, so check terms before commercial use.
- Historical public data (2016–2018). No marketing, cost or margin fields.
- 2,963 non-delivered orders are excluded. Months outside Jan 2017–Aug 2018 are left out of trend and cohort views.
- 547 orders have several reviews (latest kept). A few orders have impossible (negative) handling or transit times; they are counted in `summary.json` and left in.
- Same-day extra orders are not counted as repeats: 2,801 customers have 2+ orders, but only 2,015 came back on a later day.
