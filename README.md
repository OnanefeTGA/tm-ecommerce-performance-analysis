# T&M E-commerce Performance Analysis (MySQL + Power BI)

**Business question:** Determine why the company's e-commerce performance has deteriorated and identify the highest-impact opportunities to improve revenue, customer retention and operational efficiency.

Analysis period: **Q1 2026 vs Q2 2026**, with a Q1/Q2 2025 seasonality check.

## Headline results
| KPI | Q1 2026 | Q2 2026 | Change |
|---|---|---|---|
| Revenue | 413,059,933.09 | 404,722,832.57 | -2.02% (-8.34M) |
| Completed orders | 1,189 | 1,178 | -0.93% |
| Customers | 771 | 746 | -3.24% (-25) |
| Returned orders | 61 | 61 | 0.00% |
| Payment failure rate | 6.95% | 6.94% | -0.01 pp |
| Repeat customer rate | 39.82% | 40.21% | +0.39 pp |

**302 of the 771 Q1 customers (39.17%) did not complete an order in Q2.**

## Hypotheses tested
Each Q1 customer was flagged for whether they experienced an issue in Q1, and churn rates were compared between exposed and unexposed customers.

| Hypothesis | Result |
|---|---|
| Late delivery | Supported association |
| Returns | Supported association |
| Product availability decline | Supported, modest association |
| Cancelled orders | Supported association |
| Price increases | Not supported |
| Payment failures | Not supported |
| Seasonality | Not supported |

These are associations, not proven causes. Customers often experienced more than one issue, so the overlap between issues was also analysed.

## Approach
1. **Load and clean (MySQL):** seven raw tables (customers, orders, order items, products, returns, delivery, inventory) loaded from CSV; cleaned views remove duplicates, fix invalid dates, standardise text and reject non-numeric prices.
2. **Data-quality checks:** invalid dates and prices, missing quantities, orders without customers, returned orders without return records.
3. **KPIs:** revenue, orders, customers, purchase frequency, repeat rate, payment failure and returns by quarter.
4. **Churn analysis:** fixed base of 771 Q1 customers; churn tested against delivery, returns, cancellations, payment failures, availability and price.
5. **Enhanced analysis:** revenue decomposition (customers x frequency x AOV), Q1 revenue from churned customers, channel, category, delivery, returns and inventory diagnostics, and sample-size guardrails on churn profiles.
6. **Dashboards (Power BI):** customer retention and churn; revenue and operational efficiency.

## Dashboards
### Customer retention & churn
![Customer retention and churn dashboard](photo_5776205876518653943_y.jpg)

### Revenue & operational efficiency
![Revenue and operational efficiency dashboard](photo_5776205876518653941_y.jpg)

## Files
| File | What it is |
|---|---|
| [tm_ecommerce_rebuild.sql](tm_ecommerce_rebuild.sql) | Main script: tables, loading, cleaning, KPIs and hypothesis tests |
| [tm_ecommerce_enhanced_analysis.sql](tm_ecommerce_enhanced_analysis.sql) | Additional diagnostics; run after the main script |
| [tm_ecommerce_complete.sql](tm_ecommerce_complete.sql) | Both scripts combined in one file |

## Tools
MySQL · Power BI
