# Mapping Maternity Care Access on Oʻahu

**Faith Hardie**\
DS-495 Data Science Directed Research\
Chaminade University of Honolulu\
Fall 2026

Advisor: Dr. Amber Camp

**Summary.** This project asks whether measuring access to birthing hospitals by census tract instead of county reveals gaps that a county rating hides. I combined hospital locations, American Community Survey counts of women aged 15 to 44, and Mapbox traffic-based drive times for Oʻahu's five birthing hospitals. On a weekday at 4 PM, about 40% of women aged 15 to 44 live more than 30 minutes from a birthing hospital, even though Honolulu County is rated full access. On a weekend at 4 PM, that share drops to about 11%.

---

## Research Questions

**Primary:** Does measuring access by census tract instead of county reveal gaps in reaching a birthing hospital on Oʻahu?

**Secondary:**

1. What percent of women aged 15 to 44 live more than 30 or 60 minutes from a birthing hospital?
2. Are tracts rated full access at the county level actually low access?

**Why it matters:** Oʻahu is one county, so a all residents get the same rating, no matter where they live. Hospitals and health planners can use tract-level, time-of-day measures to target prenatal care and transportation support where drives are longest.

---

## Data

| Item | Details |
|----|----|
| **Source** | CMS [Provider of Services file](https://data.cms.gov/provider-characteristics/hospitals-and-other-facilities/provider-of-services-file-hospital-non-hospital-facilities); OpenStreetMap (hospital locations); U.S. Census Bureau [American Community Survey](https://www.census.gov/programs-surveys/acs) 5-year estimates and 2020 decennial census blocks; [Mapbox Isochrone API](https://docs.mapbox.com/api/navigation/isochrone/) |
| **Years / coverage** | ACS 2020 to 2024; 2020 census blocks; Oʻahu only |
| **Unit of observation** | A census tract (drive times and women counts); a hospital (5 birthing hospitals) |
| **Sample size** | [N] Oʻahu census tracts and 5 birthing hospitals after cleaning |
| **Outcome** | Drive time to the nearest birthing hospital (within 30, 30 to 60, over 60 minutes) |
| **Predictors** | Hospital location, day type (weekday or weekend), departure hour; women aged 15 to 44 per tract as population weights |

**Cleaning and filtering:**

- Filtered the CMS file to active Honolulu County hospitals that report an obstetric service.
- Added Tripler Army Medical Center by hand (11 labor and delivery beds), because it is a military hospital missing from the CMS file.
- Replaced CMS licensed bed counts with labor and delivery bed counts from hospital sources.
- Kept only tracts on Oʻahu and removed tracts with no residents.
- Placed each tract's starting point at the population-weighted center of its 2020 census blocks for the dashboard.

### Data Availability

**Included:** `data/cmshawaii.csv` (CMS file), the saved Mapbox isochrones in `iso_cache/`, and the dashboard data `data/app_data.rds` are in this repository [under license or terms]. Census and OpenStreetMap data are public and are downloaded by the script through the tidycensus, tigris, and osmdata packages. Rebuilding the isochrones from scratch requires a free Mapbox token.

---

## Methods

**Approach:** I modeled drive time with Mapbox isochrones, which are areas reachable from a hospital within a set number of minutes, then measured access by weighting each tract by the women who live in it. This fits the question because it replaces one county-wide rating with a measure for every tract and every time of day.

| Model / technique | What it answered | Outcome | Predictors / features | How it was evaluated |
|----|----|----|----|----|
| Traffic-based isochrones (10 to 60 minutes) merged across five hospitals | Secondary RQ 2 | Shortest drive time to any hospital | Hospital location, weekday or weekend, 4 PM departure | Maps with tracts over 30 minutes outlined |
| Population-weighted cumulative curve | Secondary RQ 1 | Percent of women reachable by drive time | Women aged 15 to 44 per tract | Compared with the statewide 23.4% benchmark (Fontenot et al., 2023) |
| Interactive Shiny dashboard | Primary RQ | Women within 30, 30 to 60, over 60 minutes | Day, hour, hospital (including a no-Tripler option) | Reader exploration |

**Key decisions:**

- Each tract is assigned the drive time band that contains its center point.
- 4 PM was chosen because it is a busy travel time on Oʻahu.
- A no-Tripler option is included because Tripler primarily serves military families.

---

## Results

- On a weekday at 4 PM, about 40% of women aged 15 to 44 live more than 30 minutes from a birthing hospital, and about 10% live more than 60 minutes away.
- On a weekend at 4 PM, only about 11% live beyond 30 minutes.
- 114 tracts are more than 30 minutes away on a weekday, compared with 35 on a weekend.
- Long drives are concentrated on the Waiʻanae Coast, in Kapolei and ʻEwa, across Central Oʻahu, and on the North Shore and Windward side. The east side, where hospitals cluster, has the shortest drives.
- The weekday share is above the statewide 23.4% and the weekend share is below it, so access depends on when a woman travels, not only where she lives.

**Interactive dashboard:** [https://faithhardie.shinyapps.io/obstetrics/] 

**Poster:** [`Maternity_access_poster.pptx.pdf`](Maternity_access_poster.pptx.pdf)

---

## Limitations

**What this analysis can't tell you:** Travel time shows potential access, not insurance, provider choice, or hospital capacity. Drive times use typical traffic, not traffic during a specific emergency. Each tract is placed in a single band by its center point, so tracts that cross a boundary are simplified.

**Don't use it for:** Choosing a hospital for an individual birth, routing emergency transport, or judging hospital capacity or quality.

---

## Repository Structure

```
├── README.md
├── 01_maternity_poster.qmd      # builds the hospital data, maps, and curve
├── 02_prep_isochrones.R         # builds the dashboard data (needs Mapbox token)
├── 03_app.R                     # Shiny dashboard
├── data/
│   ├── cmshawaii.csv            # CMS Provider of Services extract
│   └── app_data.rds             # prepared dashboard data
├── iso_cache/                   # saved Mapbox isochrones (weekday and weekend, 4 PM)
└── Maternity_access_poster.pptx.pdf
```

## How to Reproduce

1. **Software:** R with tidyverse, sf, here, tigris, tidycensus, osmdata, mapboxapi, lubridate, ggrepel, patchwork, shiny, bslib, leaflet, and shinyWidgets. Quarto is needed to render the qmd. You also need a free Census API key for tidycensus.
2. **Get the data:** See Data Availability above. A Mapbox token (`MAPBOX_PUBLIC_TOKEN` in `.Renviron`) is needed only to rebuild isochrones that are not already in `iso_cache/`.
3. **Run the scripts in order:** `01_maternity_poster.qmd` → `02_prep_isochrones.R` (optional, only to rebuild the dashboard data) → `03_app.R`
4. **Outputs:** The qmd renders the weekday and weekend maps and the cumulative curve and saves `data/app_inputs.rds`. The prep script writes `data/app_data.rds`. The app runs the interactive map.

---

## Next Steps

Compare hospital capacity to population density, test whether low access tracts differ by poverty, vehicle access, or ethnicity, compare them with prenatal care indicators from the Hawaiʻi Health Data Warehouse, and use machine learning to combine distance metrics with March of Dimes measurements.

## Acknowledgments

Thank you to Dr. Amber Camp and Connor Flynn for their mentorship, to my classmates, and to the U.S. Census Bureau and Mapbox for the data and tools. Presented at the Data Science Directed Research Symposium, Chaminade University of Honolulu, December 2, 2026.

## Project Summary 

> Built a tract-level model of drive-time access to birthing hospitals on Oʻahu in R using Mapbox traffic isochrones and ACS data, finding that about 40% of women aged 15 to 44 live more than 30 minutes from a birthing hospital on weekday afternoons despite a county "full access" rating; published an interactive Shiny dashboard and presented findings at the Chaminade DS-495 Symposium.

## Contact

Faith Hardie · faith.hardie@student.chaminade.edu 

## References

Fontenot, J., Lucas, R., Stoneburner, A., Brigance, C., Hubbard, K., Jones, E., & Mishkin, K. (2023). *Where you live matters: Maternity care deserts and the crisis of access and equity in Hawaii*. March of Dimes. https://www.marchofdimes.org/peristats/assets/s3/reports/mcd/Maternity-Care-Report-Hawaii.pdf
