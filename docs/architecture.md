# CloudDrip 💧 Architecture

~~~mermaid
flowchart LR
    subgraph Sources["📥 Data sources"]
        A1[Azure Retail<br/>Prices API]
        A2[UK Carbon<br/>Intensity API]
        A3[FOCUS billing<br/>data]
    end

    subgraph Ingest["⚙️ Ingestion"]
        B1[Python scripts]
        B2[Azure Data Factory<br/>daily pipeline]
    end

    subgraph Lake["🗄️ ADLS Gen2 - Medallion"]
        C1[🥉 Bronze<br/>raw JSON/CSV]
        C2[🥈 Silver<br/>clean Parquet]
    end

    subgraph Warehouse["🏛️ Azure SQL"]
        D1[⭐ Star schema<br/>facts + dimensions]
        D2[✅ dq_log<br/>12 quality checks]
        D3[💡 gold_recommendations]
    end

    E[📊 Power BI<br/>3-page dashboard]

    A1 --> B1
    A2 --> B2
    A3 --> B1
    B1 --> C1
    B2 --> C1
    C1 --> C2
    C2 --> D1
    D1 --> D2
    D1 --> D3
    D1 --> E
    D3 --> E
~~~

**How it flows:** real APIs and billing data → Bronze (raw, as it arrived) → Silver (cleaned and typed) → Gold star schema in Azure SQL with data-quality checks → SQL finds the waste → Power BI shows the savings.