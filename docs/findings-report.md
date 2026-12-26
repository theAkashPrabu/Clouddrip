# CloudDrip 💧 Findings Report: Harbourline Insurance

**Prepared by:** Akash Prabu
**Data period:** October 2026 (simulated bill priced with real Azure retail prices)
**Date:** December 2026

---

## 1. Summary

Harbourline spends about **£40,000 a month** on Azure and has no way to see where money is wasted or report its IT carbon footprint.

I built a pipeline that brings together the bill, real Azure prices and real UK grid carbon data, and I used SQL to look for waste.

**What I found:**
- 💷 **£9,918 a month (24.8% of the bill)** could be saved
- 🌱 **About 60 kg CO₂ a month** could be avoided (a conservative lower bound)
- ⚡ **About 243 kWh** of energy could be saved each month
- Around **£119,000 a year** in savings if nothing changes

This is close to the industry figure of about 29% wasted cloud spend (Flexera 2026).

---

## 2. Recommendations

| # | Recommendation | Resources | Saving £/month | kWh saved | kg CO₂ saved |
|---|---|---|---|---|---|
| A | Switch off idle VMs | 10 VMs | 3,568.82 | 82.0 | 24.1 |
| B | Resize oversized VMs (D16 → D4) | 10 VMs | 3,725.21 | 82.5 | 17.1 |
| D | Schedule dev VMs (weekdays, 10 h/day) | 30 VMs | 2,623.67 | 78.3 | 16.2 |
| F | Keep non-DR workloads in UK South | 1 SQL DB | 0.00 | 0.0 | 2.3 |
| | **Total** | | **9,917.70** | **242.8** | **59.7** |

### A. Switch off idle VMs 🔌
10 VMs (`hl-legacy`, `hl-report`) averaged only **1.7% CPU** for the whole month, but they still cost £3,569.
**Action:** check with the owners, take a backup snapshot, then shut them down.
**Why the CO₂ saving is highest:** these VMs are in UK West (South Wales), where the grid had higher carbon intensity.

### B. Resize oversized VMs 📉
10 `hl-pricing` VMs are D16 size (16 vCPUs) but use only about **8.5% CPU**.
**Action:** move to D4 (a quarter of the price). Test under peak load first.
**Risk:** if a peak needs more power, scale back up. That takes a few minutes.

### D. Schedule dev VMs ⏰
30 dev VMs run 24/7, but developers only use them in working hours.
**Action:** auto-shutdown outside weekdays 08:00–18:00, using Azure Automation or a VM schedule.
Weekends are saved fully, plus 14 of the 24 hours on weekdays.

### F. Prefer UK South for new workloads 🌍
`sql-finance` runs in UK West without a disaster-recovery reason. In this month UK South's grid was cleaner.
**Saving:** £0 (same price), but a small CO₂ win and a good policy for new workloads.

---

## 3. How I worked it out

**Data sources**
1. Azure Retail Prices API (real)
2. UK Carbon Intensity API, National Grid ESO (real, half-hourly, by region)
3. FOCUS-format billing: FinOps Foundation sample (real, CC BY 4.0) + a **simulated** Harbourline bill

**Pipeline:** Python + Azure Data Factory → ADLS Gen2 (Bronze/Silver/Gold) → Azure SQL star schema → Power BI

**Data quality:** I ran 12 automated checks (nulls, duplicates, negative costs, totals match the source, CPU in the 0–100 range, orphan keys, carbon ranges). **All 12 passed** before the analysis.

**CO₂ method:** I used Cloud Carbon Footprint coefficients:
- Power per vCPU = 0.78 W + (CPU% × 2.98 W), × PUE 1.185
- kWh × average regional grid intensity (g CO₂/kWh)

---

## 4. Assumptions and limits ⚠️

- The Harbourline bill is **simulated** (real prices, made-up usage). The method works on a real bill.
- CO₂ counts **CPU energy only** (no memory, storage, network or hardware manufacturing), so **60 kg is a lower bound**.
- One month of data, so seasonal patterns aren't covered.
- "Idle" means average CPU below 5%. Some idle VMs might still be needed (for example, standby), so owners must confirm.
- Prices are pay-as-you-go retail. Reserved instances or discounts would change the £ figures.

---

## 5. Next steps

1. Confirm the idle VMs with their owners → quick win (£3.6k/month)
2. Turn on dev auto-shutdown → low risk, 1 day of work
3. Load-test the pricing app on D4 before resizing
4. Add memory and storage to the CO₂ model
5. Run the pipeline monthly and track savings in the dashboard