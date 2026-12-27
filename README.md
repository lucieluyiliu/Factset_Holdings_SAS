# FactSet_Holdings
This repository contains SAS code that produces the same results as its companion postgreSQL code

## Citation

If you use this code, please cite:

> Lu, Lucie Yiliu (2026). "Institutional Investment and International Risk-sharing." Working paper, University of Melbourne.

## Scripts

| Script | Purpose |
|---|---|
| `Step0A_Factset_identifiers.sas` | Compiles identifiers for funds, institutions, companies and securities. Run it in two parts (see Run order). |
| `Step1A_institution_holdings.sas` | Aggregates 13F and fund-level reports to quarterly holdings and dollar holdings at the security level. |
| `Step1B_institution_characteristics.sas` | Calculates institution portfolio characteristics. |
| `Step1C_fund_characteristics.sas` | Calculates fund portfolio characteristics, including the number of securities per fund and quarter (`fswork.fund_nsecurities`). |
| `Step2_factset_ownership.sas` | Aggregates holdings to security-level and firm-level ownership, and imports the FactSet to Morningstar fund map. |
| `Step3_flows.sas` | Calculates quarterly flows by investor and destination country. See [README_Step3_flows.md](README_Step3_flows.md). |
| `functions.sas` | Helper functions. |
| `auxiliaries2024.sas` | Helper tables, used by all steps. Regions follow geography only, as in Jensen, Kelly and Pedersen (2023). |
| `auxiliaries2023.sas` | Earlier version, no longer used. Regions also split by development status. |

## Run order

1. `Step0A`, from the start to the section "Security and entity identifiers"
2. `Step1A`
3. `Step0A`, from "Security and entity identifiers" to the end, which uses tables from `Step1A`
4. `Step1B`, `Step1C` and `Step2`
5. `Step3_flows`

## Funds tables

`Step0A` saves the funds table at two levels:

| Level | Table | File in `F:\FSWORK` |
|---|---|---|
| One row per fund (`factset_fund_id`) | `fswork.funds` | `factset_funds.csv` |
| One row per share class (`factset_fund_id` and `fsym_id`) | `fswork.funds_shareclass` | `factset_funds_shareclass.csv` |

Join holdings or flows to `fswork.funds`. Joining them to the share-class table on `factset_fund_id` repeats every row once per share class.

## Folders on the research server

| Content | Folder |
|---|---|
| Code | `D:/dropbox/factset_holdings` |
| Raw FactSet data | `F:/FACTSET` (uppercase: the server storage is case sensitive) |
| Output tables (`fswork`) | `F:/FSWORK` |

## Data cleaning

The data cleaning procedure follows the SAS code of Ferreira and Matos (2008, JFE):

1. Last available reports are rolled over to fill in missing report if it is less than 8 quarters old. 

2. Fills in missing reports if the most recent report was filled after T-3

3. When both 13F reports and fund reports are available for a institution-security-quarter observation, use 13F for US securities, use the maximum holding of 13F and fund reports for non-US securities.

Amendment to Ferreira and Matos:

- Portfolio characteristics including AUM and number of securities across investment destinations (domestic, foreign DM, foreign EM) HHI, active share (Koijen et al 2023, RES), home bias (Bekaert and Wang, 2008), churn ratio (Stark et al 2023), investment horizon and portfolio concentration (Prado et al 2016, RFS)

- Optional filters a la Camanho et al (2022)