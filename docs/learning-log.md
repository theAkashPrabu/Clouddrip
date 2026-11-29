# CloudDrip 💧 Learning Log

A short record of what I built, why, and how I'd explain it in an interview.

---

## Phase 0: Prepare tools & GitHub (18 Nov 2026)

### 0.1 Created the GitHub repo
- **What:** Created the public repo `Clouddrip` with a description, topics, README, Python `.gitignore` and MIT license.
- **Why:** To give the project a professional, searchable home from day one.
- **Interview Q&A:** *"Why use version control on a data project?"*
  → It tracks every change, so I can roll back mistakes, show how the project grew, and collaborate safely.

### 0.2 Installed the core tools (macOS)
- **What:** Installed the Command Line Developer Tools (Git 2.50), Python 3.15 and VS Code, and set up the `code` terminal command.
- **Why:** These are the core tools for writing, running and version-controlling the pipeline.
- **Interview Q&A:** *"Why not use the Mac's built-in Python?"*
  → It's old (3.9) and used by macOS itself. A separate, current version avoids breaking the system and gets security fixes.

### 0.3 Configured Git and cloned the repo
- **What:** Set my Git name and GitHub noreply email, then cloned the repo to `~/Projects/Clouddrip`.
- **Why:** The noreply email links commits to my GitHub profile while keeping my personal email private.
- **Interview Q&A:** *"What's the difference between Git and GitHub?"*
  → Git is the version-control tool on my machine; GitHub is the online host where the repo is stored and shared.

### 0.4 Created the folder structure
- **What:** Created `src/ingestion`, `src/transform`, `sql`, `adf`, `powerbi`, `docs`, `tests`, with `.gitkeep` files so Git tracks the empty folders.
- **Why:** Each pipeline stage has its own home, so the repo is easy to read and maintain.
- **Interview Q&A:** *"How do you organise a data engineering repo?"*
  → By pipeline stage: ingestion, transformation, SQL models, orchestration, reporting, docs and tests.

### 0.5 Set up a virtual environment and made the first commit
- **What:** Created `.venv`, installed `requests`, `pandas`, `python-dotenv`, saved versions to `requirements.txt`, then committed and pushed.
- **Why:** Keeps dependencies isolated and reproducible on any machine.
- **Interview Q&A:** *"How do you make a Python project reproducible?"*
  → A virtual environment for isolation, pinned versions in `requirements.txt`, and the venv kept out of Git. Anyone can rebuild with `pip install -r requirements.txt`.

---## Phase 1: Azure setup (19 Nov 2026)

### 1.1 Checked the existing Azure account
- **What:** Used my existing Azure free account (£150 credit, expires 4 Dec 2026) and confirmed no leftover resources were running.
- **Why:** Leftover resources quietly use credit, so the first job is always "what's already running?"
- **Interview Q&A:** *"What's the first thing you check in a cloud account?"*
  → What's already running and what it costs, before building anything new.

### 1.2 Created a £5 budget alert
- **What:** Created `clouddrip-budget` (£5/month) on the subscription, with alerts at 50% and 100% actual spend and 100% forecasted spend.
- **Why:** To get an early warning before costs grow. Budgets send alerts; they don't stop spending.
- **Interview Q&A:** *"Does an Azure budget stop resources when it's exceeded?"*
  → No. A budget only sends alerts. To stop spend you need actions like automation or the free account's spending limit.

### 1.3 Created a tagged resource group
- **What:** Created `rg-clouddrip-dev` in UK South with tags `project`, `owner` and `environment`.
- **Why:** One folder for all project resources: easy cost tracking, and one-click clean-up at the end. UK South keeps UK data in the UK.
- **Interview Q&A:** *"Why are tags important in FinOps?"*
  → Tags show who owns each resource and which project it belongs to, so costs can be tracked and untagged waste can be found.

---## Phase 2: Client brief (19 Nov 2026)
- **What:** Wrote a one-page client brief for a fictional UK insurer: problem, objectives, key questions, data sources, scope, deliverables and success criteria.
- **Why:** Real data projects start by agreeing the business problem, so the work answers the right questions and has clear "done" criteria.
- **Interview Q&A:** *"How do you start a new data project?"*
  → I agree the business problem and the key questions with stakeholders first, then define scope, data sources and success criteria before building anything.
## Phase 3.1 – Carbon intensity data 🌍 (19 Nov 2026)

**What I did**
Today I wrote my first ingestion script, `carbon_intensity.py`.
It calls the National Grid Carbon Intensity API and gets the last 24 hours
of data for all UK regions. That's 48 half-hour slots. Then it saves the raw
JSON file in `data/bronze/carbon_intensity/` inside a folder with today's date.

**Why I did it this way**
Bronze is like keeping the original receipt 🧾. I don't change anything in it.
If I make a mistake later when cleaning the data, I can just go back to
these files. No need to call the API again.

**My decision**
I chose to save the files on my laptop first, not straight into Azure.
It felt like the safer option instead of going to Azure and getting stuck
in the middle. So I started with the easier one. I'll move it to Azure
storage in Phase 6.

**Problems I faced (and how I fixed them) 🛠️**
- I typed the terminal prompt itself as a command 😅 and got
  `zsh: parse error`. Now I know the prompt is just the terminal saying
  "I'm ready". Also, I have to turn on `.venv` every time I open a new terminal.
- I ran the script before saving it and got `No such file or directory`.
  The white dot ● on the tab means the file isn't saved yet. Cmd + S first!
- I got `IndentationError: unexpected indent` because I put extra spaces
  on one line. In Python, spaces really matter. The red squiggle line
  warns you before you even run it.

**Something interesting I noticed 💡**
At 2am, North Scotland's carbon intensity was 0, because it was mostly wind
and hydro power. So where and when you run something really does change
the CO₂.

**Interview Q&A 🎤**
Q: Why didn't you clean the data as soon as you downloaded it?
A: I keep the raw data as it is in Bronze, so I can always go back to it
and check where any number came from. Cleaning happens in the next step,
Silver.

## Phase 3.2 – Azure prices + FOCUS sample 💷🧾 (20 Nov 2026)

**What I did**
I wrote two more ingestion scripts.
- `azure_prices.py` downloads Azure prices in £ for UK South and UK West,
  for Virtual Machines, Storage and SQL Database. I got 16,706 prices.
- `focus_sample.py` downloads a real sample cloud bill in FOCUS format
  (10,000 rows) from the FinOps Foundation GitHub.
Now all 3 real data sources are saved in Bronze 🥉

**New things I learned**
- **Pages:** the Azure API only gives 1,000 rows at a time, like a book.
  Each page has a link to the next page. My `while` loop keeps going until
  there's no next link, then it stops by itself 📖
- **Loop inside a loop:** for each region, go through each service.
  2 regions × 3 services = 6 combinations.
- **"wb":** saves the file byte for byte, so it's an exact copy of the real data.

**My decisions**
1. Prices: I picked VMs + Storage + SQL (not just VMs). Companies waste money
   in all of these, I learn more Azure, and the dashboard looks better.
2. Too many requests: I picked pause + retry. The small pause stops most
   errors, and the retry handles the rest, so the script doesn't crash
   halfway. Prevention + cure 💊
3. Bill data: I checked the real FOCUS sample first. Only 491 rows were Azure,
   all in US regions, in USD, from 2024. No UK at all 😕 So I'll use the real
   file to learn the proper column names, and make a simulated bill for my
   UK client using the same columns and real Azure prices.

**Problems I faced 🛠️**
- `429 Too Many Requests`. I ran the script twice quickly and Azure told
  me to slow down. The script stopped and saved nothing broken, so
  `raise_for_status()` did its job. Then I added wait + retry.
- I put `import time` at the bottom of the file. Imports must go at the top,
  because Python reads from top to bottom 🧰
- `NameError`: I used `folder` before creating it (the lines were only comments).
- `AttributeError`: I typed the `______` blanks into the code literally 😅
- A few times I ran old code because I didn't save. Always check the ● first!
- Bonus surprise: the Carbon API gave **200 OK even for a wrong web address**.
  So a 200 doesn't always mean good data. I need data checks later.

**Interview Q&A 🎤**
Q: How do you handle API rate limits?
A: I add a small pause between requests, and if the API still returns 429,
my script waits and retries the same page instead of crashing.

## Phase 3.3 – Making Harbourline's bill 🏢🧾 (21 Nov 2026)

**What I did**
I explored the Azure prices with pandas 🐼 and then wrote
`generate_harbourline_bill.py`. It creates one month (October 2026) of
Azure bills for my client, using the real FOCUS column names and real
Azure prices. Result: 8,263 rows, about £40k for the month.
This bill is simulated, but the prices are real.

**My decisions**
- Bill size: about £40k a month, the same as my client brief, with around
  £10k of hidden waste (close to the 29% from Flexera).
- Hidden waste: idle VMs 😴, oversized VMs 🐘, dev machines left on at
  night and weekends 🌙, and VMs in two regions so I can compare carbon 🌍.

**New things I learned**
- VM price doubles when the CPUs double. UK West is about 4–5% more
  expensive than UK South.
- The SQL price list was messy: different hardware types, extras and
  even duplicate rows. Real data needs careful filtering.
- `random.seed(42)` makes the random numbers the same every run, so my
  results don't change 🎲
- The "behaviour" column is my answer key. It's not in the bill, because
  real bills don't say which VMs are wasted. My analysis has to find it 🕵️
- Disks still cost money even when the VM is switched off 💾

**Problems I faced 🛠️**
- `NameError` again: I put `save_to_bronze` after the `if __name__` block.
  Python reads top to bottom, so functions first, run code last.
- The VS Code terminal froze with a white bar. Fixed it with
  Cmd + Shift + P → Reload Window. Not every problem is in my code 😄

**Interview Q&A 🎤**
Q: Your client data is simulated. Why should I trust it?
A: I checked the public FOCUS sample first, but it was US regions and USD,
with no UK data. So I generated a bill with the real FOCUS columns and real
Azure UK prices, and I'm clear in my README that it's simulated.


---

## Phase 4: Cleaning (Silver) 🥈
*22–25 Nov 2026*

### What I did
I turned my 4 raw Bronze datasets into clean, typed Silver tables, saved as Parquet in `data/silver/`.

| Script | What it does | Result |
|---|---|---|
| `src/transform/clean_harbourline_bill.py` | Dates from text to real dates, split the Tags JSON into columns, quality checks | 8,263 rows, £39,985.10, 0 duplicates |
| `src/transform/clean_carbon_intensity.py` | Flattened the nested JSON (boxes inside boxes 📦) into 2 tables | Intensity 864 rows + generation mix 7,776 rows |
| `src/transform/clean_azure_prices.py` | Filtered 16,706 price rows down to just what Harbourline uses | 42 rows, one price per item |
| `tests/check_focus_columns.py` | Checked my bill against the real FOCUS standard | ✅ 31 columns match, my 4 extras all start with `x_` |

### Why Silver?
Bronze is like the shopping bags straight from the shop 🛍️. I never change it, so I can always go back. Silver is the veg washed, chopped and put in the fridge box 🧺: clean and ready to cook. That's why Bronze gets a new timestamped file each run (history), but Silver just overwrites (latest clean copy).

### My decisions 🧭
1. **Parquet, not CSV**, because it's the Azure standard and dates stay as dates. I proved it: I read the file back and it was still `datetime`. With CSV it would come back as text.
2. **UK South → London (region 13), UK West → South Wales (region 7)**, because those are the exact data centre locations, more precise than "England" or "Wales".
3. **Kept the generation mix** as a second table, so the dashboard can show *why* a region is green or dirty.
4. **Followed the FOCUS `x_` rule** for my own columns (`x_ChargeDate`, `x_Environment`, `x_Team`), to stay with the standard.

### Things I found in the data 🔍
- **UK West is about 4.5% more expensive than UK South** for the same VM.
- **UK West also had dirtier electricity**: 334 g CO₂/kWh vs 187 in London at the same time. So moving workloads from UK West to UK South saves money AND carbon 💷🌍
- North Scotland was **0 g/kWh** with 99.6% wind 🌬️
- I expected 17 carbon regions but the real data had **18** (the extra one is GB as a whole). Lesson: check the real data, don't just trust what you expect.
- I checked my row counts by hand: dev 2,187 + prod 6,076 = 8,263 ✅, matching exactly what the generator should make.

### Problems I hit and how I fixed them 🐛
- **Mac overheating**: I hadn't shut down in 3 weeks. I saved and committed everything first, then did a proper shutdown.
- **AttributeError: pandas has no attribute `______`**: I typed the placeholder blank literally (again 😅). "Has no attribute X" means it can't find anything called X.
- **Old output showing**: I ran the file before saving (● on the tab).
- **Stuck in the git diff screen**: it was the `less` viewer. Press `q` to quit, or use `git --no-pager diff`.
- **`[Errno 2] No such file or directory`**: I'd saved my new file in the project root, not in `src/transform`. Fixed with `mv` and `rm`. Now I check the path above the code before saving.
- **IndentationError: expected an indented block**: I pasted one function inside another function. Every `def` must start at the far left.
- **7 problems after pasting**: pasting messed up the spaces. Python uses spaces to know what's inside a function.
- **NameError: function not defined**: I deleted a function and forgot to put it back.

### Interview Q&A 🎤
**Q: Why did you use Parquet instead of CSV for your Silver layer?**
A: Parquet keeps the data types, so dates stay dates and numbers stay numbers. It's compressed and faster to read, and it's the standard format in Azure Data Lake and Fabric. I tested it by reading the file back and checking the date column was still a datetime.

**Q: How did you handle the nested JSON from the Carbon Intensity API?**
A: I used `pd.json_normalize`. `record_path` tells it which list to unpack into rows (the regions), and `meta` copies the parent values (the half-hour start and end time) onto every row. For the generation mix, which is two levels deep, I gave `record_path` two steps: regions, then generationmix.

## Phase 5: Gold layer in Azure SQL ⭐ (25–27 Nov 2026)

**What I did**
I created a free Azure SQL database (serverless) and built a star schema in it 🌟
Then I wrote a Python loader that moves my 4 Silver Parquet files into 7 tables, and checks the row counts automatically.

**My decisions (and why)**
- 🌍 **Region = Sweden Central.** UK South, UK West and North Europe were all blocked for my trial subscription. Sweden worked first. The DB location doesn't change my analysis, because I still compare the client's VMs in uksouth vs ukwest.
- 🛠️ **SQL in VS Code, Python only for loading (B).** I want to really practise SQL, so I write and run the SQL myself. Python is just the "delivery van" for 8,000+ rows.
- 🍺 **Homebrew + ODBC Driver 18 (A).** pyodbc is the standard way companies connect Python to SQL Server.
- 📅 **Cost fact = one resource per day (A).** I need daily patterns, like dev machines left on at weekends.
- 🌱 **Carbon = half-hourly fact + a daily view (B).** More detail, plus I got to practise writing a SQL view.
- 💷 **Separate dim_price table (A).** So later I can calculate in SQL what a smaller VM would cost.

**Result**
| Table | Rows |
|---|---|
| dim_date | 33 |
| dim_region | 18 |
| dim_price | 42 |
| dim_resource | 268 |
| fact_daily_cost | 8,263 |
| fact_carbon_intensity | 864 |
| fact_generation_mix | 7,776 |

All 7 checks passed ✅ and the results are saved in my `dq_log` table.
Total in SQL £39,985.15 vs Silver £39,985.10: a 5p difference because SQL rounds every row to 4 decimal places (DECIMAL(18,4)).

**Problems I hit (and fixed) 🐛**
- Azure said "your subscription does not have access" for UK regions, so I tried other regions until Sweden Central worked.
- First connection timed out at "post-login". The serverless DB was asleep (auto-pause), so I raised the timeout to 90 seconds. It happened again the next day with Python ("Login timeout expired"), and running it again fixed it.
- `brew: command not found`: I had no Homebrew, so I installed it and ran the PATH "next steps".
- Homebrew refused the Microsoft tap as "untrusted", so I trusted only the msodbcsql18 formula.
- A typo got stuck onto the next line in the terminal (`msodbcsql1brew`). Lesson: click an empty prompt before pasting.
- I accidentally saved my test query as a file in the root, so I deleted it (the red strikethrough tab = deleted file).
- VS Code showed 14 "Invalid object name" errors, but the query worked! The IntelliSense cache was older than my tables, so I refreshed it.
- pandas 3 warning: `dayofweek` is deprecated, so I changed it to `day_of_week`.
- My password showed in a screenshot (eye icon on), so I'll keep it hidden next time 🔐

**Interview Q&A 🎤**
**Q: What's the difference between a fact table and a dimension table?**
A: A fact table stores the events with numbers, like one row per resource per day with the cost and hours. Dimension tables describe those events, like the date, the region and the resource details. The fact sits in the middle and joins to the dimensions, which is why it's called a star schema.

🔎 My first SQL insight: dev machines cost **£1,514 at weekends** when nobody is working. 67 dev resources still run at weekends vs 72 on weekdays (only the 5 scheduled hl-test VMs switch off). That's waste type D, and Phase 7 will measure it properly.


AZURE
## Phase 6 — Automation with Azure Data Factory (29 Nov 2026) ⚙️

**What I did**
I made the project run by itself in the cloud. First I created an ADLS Gen2
storage account (stclouddripakash, Sweden Central, LRS) and uploaded my Bronze
files into a container called `clouddrip`. Then I created a Data Factory
(adf-clouddrip-akash), two linked services (one for the carbon intensity API,
one for my data lake), two Binary datasets, and a pipeline
`pl_ingest_carbon_daily` with one Copy activity. I ran it in Debug and it
succeeded in 20 seconds 🎉 Finally I added a daily 06:00 schedule trigger, but
I left it switched off to protect my free credit.

**Why I did it this way**
I picked the lean version (carbon API only) because my Azure free credit ends
on 4 Dec and I wanted a working, honest pipeline rather than a half-finished
big one. I used **Binary** datasets so the raw JSON is copied exactly as it
comes from the API — that's what Bronze is supposed to be, untouched raw data.
The folder and file names use dynamic expressions with `utcNow()`, so tomorrow
the pipeline writes into tomorrow's folder without me changing anything.

**Problems I hit** 🧩
- The new storage account form had no "hierarchical namespace" option, so my
  account was created as plain Blob storage. I fixed it with **Data Lake Gen2
  upgrade** while the account was still empty. It can't be reversed.
- Minimum TLS version was 1.0, which is old and insecure. I changed it to 1.2.
- ADF Studio showed *"You do not have permission to view this directory or
  page"*. It wasn't real permissions, just a stuck sign-in redirect. Reloading
  the clean URL fixed it.
- I accidentally created an empty `pipeline1` and almost attached the trigger
  to it. I deleted it and attached the trigger to the right pipeline.

**Interview Q&A** 💬
*Q: How did you schedule your ingestion, and how did you keep the cost down?*
A: I used an Azure Data Factory schedule trigger set to run daily at 06:00. The
pipeline copies the UK Carbon Intensity API response into the Bronze layer of
ADLS Gen2, using dynamic expressions so each run lands in its own dated folder.
Because this was a portfolio build on a free trial, I created the trigger but
left it deactivated and proved the pipeline with Debug runs instead — the
automation is real and provable, without burning credit on data I don't need.


## Phase 7: Quality checks + waste analysis (29 Nov 2026) 🔎

**What I did**
- Wrote 12 data quality checks in SQL (nulls, duplicates, negative costs, totals vs Silver, missing days, orphan keys, carbon ranges, fuel mix = 100%). All 12 passed and every run is saved in `dq_log` ✅
- Found the waste with one SQL query per type:
  - A Idle VMs (CPU < 5%): 10 VMs, **£3,568.82/month**
  - B Oversized D16 → D4 (CPU ~8.5%): 10 VMs, **£3,725.21/month**
  - D Dev VMs on 24/7 → weekdays 10h: 30 VMs, **£2,623.67/month**
  - F Move sql-finance from UK West to UK South: £0, but 2.3 kg CO₂
- Total **£9,917.70/month (~25% of the £40k bill)**, close to the Flexera 29% figure.
- Estimated CO₂ with Cloud Carbon Footprint coefficients: kWh × grid g/kWh. Saves ~60 kg CO₂/month (~17% of VM compute CO₂).
- Saved everything in one table, `gold_recommendations`, for Power BI.

**Why**
You can't tell a client "you're wasting £10k" until you prove the data is right. That's why quality checks came first.

**My decisions**
- CO₂ model: **A, simple CPU-only model**, labelled as a conservative lower bound, because it's easy to explain and honest about its limits.
- Region recommendation F: **A, fix the bug and keep F**. £0 saving, but a real CO₂ finding.

**Real problems I hit 🐛**
- My column-list screenshot cut off the first 20 rows, so I had to scroll up to see `dim_price`.
- I assumed "CPU is not null = VMs only". Wrong! SQL databases also report CPU. A mystery "VM" in UK West turned out to be `sql-finance` (GP_Gen5_8). Fixed by adding vCores for `GP_Gen5_*` SKUs.
- My expected CO₂ numbers were ~5× too high. I checked by hand (112 vCPUs × 744 h × ~0.83 W × 1.185 ÷ 1000 ≈ 82 kWh), and SQL was right.
- The B saving (£3,725.21) matched the dev cost exactly. Not a bug: 10 × D16 × 75% = the same compute as 30 × D4.

**Interview Q&A**
- **Q:** Idle and oversized VMs save the same energy. Why does idle save more CO₂?
- **A:** The idle VMs run in UK West (South Wales), where the grid is dirtier per kWh than London. So the same kWh means more CO₂. That's why region choice matters.