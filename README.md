# CloudDrip 💧 Azure Cost & Carbon Leak Finder

> An end-to-end Azure data engineering project that finds wasted cloud spend **and** the CO₂ that comes with it.

**Result:** found **£9,918/month (24.8%)** of avoidable Azure spend and **~60 kg CO₂/month** of avoidable emissions for a (simulated) UK insurance company.

---

## 🧩 The problem
Harbourline Insurance (a fictional UK company, ~800 staff) spends about **£40,000 a month** on Azure. They had two problems:
1. No visibility of **where money is wasted**. Industry studies say about 29% of cloud spend is wasted (Flexera 2026).
2. No way to **report the carbon footprint** of their IT.

So I built a pipeline that brings together their bill, real Azure prices and real UK grid carbon data, then used SQL to find the waste.

📄 [Client brief](docs/client-brief.md) · 📊 [Findings report](docs/findings-report.md)

---

## 🏗️ Architecture

```
 Azure Retail Prices API ─┐
 UK Carbon Intensity API ─┼─► Python + Azure Data Factory ─► ADLS Gen2 ─► Azure SQL ─► Power BI
 FOCUS billing data ──────┘      (daily ingestion)         Bronze/Silver/   (star schema   (3-page
                                                            Gold            + DQ log)     dashboard)
```

- **Bronze**: raw API responses and the bill, saved as they arrived
- **Silver**: cleaned, typed and standardised (Parquet)
- **Gold**: a star schema in Azure SQL (facts + dimensions) for analysis

---

## 💡 What I found

| # | Recommendation | Resources | £ saved / month | kg CO₂ saved |
|---|---|---|---|---|
| A | Switch off idle VMs (avg CPU 1.7%) | 10 VMs | 3,568.82 | 24.1 |
| B | Resize oversized VMs (D16 → D4) | 10 VMs | 3,725.21 | 17.1 |
| D | Schedule dev VMs (weekdays, 10 h) | 30 VMs | 2,623.67 | 16.2 |
| F | Keep non-DR workloads in UK South | 1 DB | 0.00 | 2.3 |
| | **Total** | | **9,917.70** | **59.7** |

---

## 🛠️ Tech stack
**Python** (pandas, requests, SQLAlchemy, pyodbc) · **Azure Data Factory** · **ADLS Gen2** · **Azure SQL Database** (serverless) · **SQL** · **Power BI** · **Parquet** · **Git/GitHub**

---

## ✅ Data quality
Before any analysis, I ran **12 automated checks** (nulls, duplicates, negative costs, totals match the source, CPU range, orphan keys, carbon ranges) and logged them to a `dq_log` table. All 12 passed.

---

## 📁 Repo structure# Clouddrip
CloudDrip 💧 Finds the "drips" of wasted Azure spend and CO₂. End-to-end data pipeline: Python, ADF, ADLS, Azure SQL, Power BI
