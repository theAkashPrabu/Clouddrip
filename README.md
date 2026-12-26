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

## 📁 Repo structure
~~~
adf/        Data Factory pipeline JSON
data/       Bronze / Silver / Gold data (git-ignored)
docs/       Client brief, findings report, learning log
powerbi/    Dashboard file
sql/        Table creation, quality checks, waste analysis
src/        Python: ingestion, transform, load
~~~

---

## ▶️ How to run it
~~~bash
git clone https://github.com/theAkashPrabu/Clouddrip.git
cd Clouddrip
python -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt

python src/ingestion/carbon_intensity.py        # 1. Bronze
python src/ingestion/azure_prices.py
python src/transform/clean_harbourline_bill.py  # 2. Silver
python src/load/build_powerbi_csv.py            # 3. Gold CSVs for Power BI
~~~
Azure SQL loading (`src/load/load_to_sql.py`) needs your own database details in a `.env` file.

---

## ⚠️ Assumptions & limits
- The Harbourline **bill is simulated** (real Azure prices, made-up usage). The prices and carbon data are real.
- CO₂ counts **CPU energy only**, so **60 kg is a lower bound**.
- One month of data only.

---

## 📚 What I learned
The real problems I hit and how I fixed them are in my [learning log](docs/learning-log.md). For example: a "mystery VM" that turned out to be a SQL database, and a CO₂ estimate I had to re-check by hand.

---

## 🙏 Credits
- FOCUS sample data: [FinOps Foundation](https://focus.finops.org/) (CC BY 4.0)
- Carbon data: [National Grid ESO Carbon Intensity API](https://carbonintensity.org.uk/)
- CO₂ coefficients: [Cloud Carbon Footprint](https://www.cloudcarbonfootprint.org/)

I used AI tools (Claude) as a learning aid for explanations and code review. I built, ran, debugged and analysed everything myself and can explain every part of it.

---

**Akash Prabu** · MSc Data Science, University of Hertfordshire · [GitHub](https://github.com/theAkashPrabu)