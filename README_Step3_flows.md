# Step3_flows: Quarterly Investor-Country Capital Flows

## FactSet Three-Layer Ownership Structure

FactSet collects portfolio holdings through two independent reporting channels, which are then aggregated to the institution level:

```
Raw Sources                  After Roll-Forward          Aggregated to Institution
─────────────                ───────────────────         ─────────────────────────
13F filings                  v1_holdings13f              v2_holdings13f
(own_inst_13f_detail_eq)     by factset_entity_id        rolled up via own_ent_13f_combined_inst
                                                                │
                                                                ├──► v1_holdingsall
                                                                │    (combined institution-level)
Fund reports                 v1_holdingsmf               v2_holdingsmf
(own_fund_detail_eq)         by factset_fund_id          rolled up via own_ent_funds
                                                                │
```

**13F filings** are mandatory quarterly disclosures by U.S. institutional investment managers with >$100M AUM. They report at the entity level (`factset_entity_id`). Multiple 13F filers can belong to the same institution and are rolled up using `own_ent_13f_combined_inst`.

**Fund reports** come from mutual funds globally (`factset_fund_id`). Multiple funds can belong to the same managing institution and are rolled up using `own_ent_funds` (via `factset_inst_entity_id`).

**Combined holdings** (`v1_holdingsall`) merge the two channels at the institution level. When an institution reports through both channels in the same quarter, 13F holdings are used for U.S. securities, and the larger of the 13F and fund holdings is used for non-U.S. securities.

All holdings tables go through a **roll-forward** procedure (Step1A) that imputes missing quarters by carrying forward the most recent report for up to 7 quarters, provided the entity's last report was filed within 3 quarters of the sample end.

## What Step3 Computes

Step3 calculates quarterly net capital flows by investor-destination country, at three levels:

| Section | Holdings Source | Grouping Key | Output Table |
|---------|---------------|--------------|--------------|
| A. Institutional | `v1_holdingsall` | `factset_entity_id` | `inst_ctry_flow` |
| B. Fund | `v1_holdingsmf` | `factset_fund_id` | `fund_ctry_flow` |
| C. 13F Entity | `v1_holdings13f` | `factset_entity_id` | `inst13f_ctry_flow` |

## Flow Methodology

Flows are estimated from changes in share holdings valued at **lagged (previous quarter-end) prices**, which isolates active trading from passive price movements:

```
flow_num  = sum across securities [ p_lag * (n_t - n_{t-1}) ]
aum_lag   = sum across securities [ p_lag * n_{t-1} ]
flow      = flow_num / aum_lag
```

Where `n` is `adj_holding` (split-adjusted shares) and `p_lag` comes from `own_sec_prices_eq` (one price per security per quarter-end month).

### Key Steps

1. **Current holdings** (`n_now`): holdings with security destination country from `own_basic`
2. **Lagged holdings** (`n_prev`): shift holdings back one quarter using `quarter_add()`
3. **Full join** (`holdings_union`): captures new positions (no prior holding) and liquidations (no current holding)
4. **Lagged prices** (`p_prev`): quarter-end prices from `own_sec_prices_eq`, shifted forward one quarter
5. **Aggregate**: sum flow and lagged AUM by investor x quarter x destination country
6. **History length** (`len_hist`): count of consecutive quarters each investor has been reporting (resets on gaps)
7. **Investor country**: joined from `edm_standard_entity` (Parts A, C) or `fswork.funds` (Part B)

## Input Tables

| Table | Source | Key Fields Used |
|-------|--------|----------------|
| `fswork.v1_holdingsall` | Step1A | `factset_entity_id`, `fsym_id`, `quarter`, `adj_holding`, `adj_price` |
| `fswork.v1_holdingsmf` | Step1A | `factset_fund_id`, `fsym_id`, `quarter`, `adj_holding`, `adj_price` |
| `fswork.v1_holdings13f` | Step1A | `factset_entity_id`, `fsym_id`, `quarter`, `adj_holding`, `adj_price` |
| `fswork.own_basic` | Step1A | `fsym_id`, `iso_country` (security domicile) |
| `factset.own_sec_prices_eq` | Raw FactSet | `fsym_id`, `price_date`, `adj_price` |
| `factset.edm_standard_entity` | Raw FactSet | `factset_entity_id`, `iso_country` (investor domicile) |
| `fswork.funds` | Step0A | `factset_fund_id`, `fund_iso`, `entity_iso` |

## Output Tables

| Table | Grain | Key Columns |
|-------|-------|-------------|
| `inst_ctry_flow` | institution x quarter x destination country | `flow_num`, `aum_lag`, `flow`, `len_hist`, `inst_country` |
| `fund_ctry_flow` | fund x quarter x destination country | `flow_num`, `aum_lag`, `flow`, `len_hist`, `fund_iso`, `entity_iso` |
| `inst13f_ctry_flow` | 13F entity x quarter x destination country | `flow_num`, `aum_lag`, `flow`, `len_hist`, `inst_country` |
