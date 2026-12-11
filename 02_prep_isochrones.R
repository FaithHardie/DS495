# 02_prep_isochrones.R


library(tidyverse)
library(sf)
library(mapboxapi)
library(lubridate)
library(here)

token <- Sys.getenv("MAPBOX_PUBLIC_TOKEN")
stopifnot("MAPBOX_PUBLIC_TOKEN is not set" = nzchar(token))
mb_access_token(token)

utm <- 32604   # UTM zone 4N, meters

#
inputs_file <- here("data", "app_inputs.rds")   # saved by the last chunk of the qmd
app_dir     <- here()                           

inp <- readRDS(inputs_file)

hospitals_ll <- st_transform(inp$hospitals, 4326)

land <- inp$tracts %>%
  st_transform(utm) %>%
  st_union() %>%
  st_make_valid()

origins <- inp$origins %>%
  st_transform(utm) %>%
  left_join(st_drop_geometry(inp$tracts) %>% select(GEOID, women_15_44),
            by = "GEOID")

# Typical traffic is requested for a future Tuesday (weekday) and Saturday (weekend)
next_day <- function(target) {          
  d <- Sys.Date() + 7
  d + ((target - wday(d, week_start = 1)) %% 7)
}
dates <- c(weekday = format(next_day(2)), weekend = format(next_day(6)))

dir.create(here("data", "iso_cache"), recursive = TRUE, showWarnings = FALSE)

fetch_iso <- function(k, d, h) {
  f <- here("data", "iso_cache", sprintf("%s_%s_%02d.rds", k, d, h))
  if (file.exists(f)) return(readRDS(f))

  pt  <- filter(hospitals_ll, key == k)
  dep <- sprintf("%sT%02d:00", dates[[d]], h)

  out <- NULL
  for (attempt in 1:3) {
    out <- tryCatch(
      mb_isochrone(pt, profile = "driving-traffic", time = c(30, 60), depart_at = dep),
      error = function(e) NULL
    )
    if (!is.null(out)) break
    Sys.sleep(2)
  }
  if (is.null(out)) stop("Isochrone request failed for ", k, " ", d, " ", h)

  saveRDS(out, f)
  Sys.sleep(0.25)
  out
}

grid <- expand_grid(key = hospitals_ll$key, day = names(dates), hour = 0:23)

pick <- function(iso, t) {
  iso %>% st_transform(utm) %>% filter(time == t) %>% st_union() %>% st_make_valid()
}

geoms <- grid %>%
  mutate(iso = pmap(list(key, day, hour), fetch_iso),
         g30 = map(iso, pick, t = 30),
         g60 = map(iso, pick, t = 60)) %>%
  select(-iso)

# Combined options: nearest of all hospitals, and nearest excluding Tripler (military)
combine <- function(df, new_key) {
  df %>%
    group_by(day, hour) %>%
    summarise(g30 = list(st_union(do.call(c, g30))),
              g60 = list(st_union(do.call(c, g60))),
              .groups = "drop") %>%
    mutate(key = new_key)
}

all_rows <- bind_rows(
  geoms,
  combine(geoms, "all"),
  combine(filter(geoms, key != "tripler"), "all_civ")
)

clean <- function(g) {
  g %>% st_make_valid() %>%
    (\(x) suppressWarnings(st_collection_extract(x, "POLYGON")))() %>%
    st_union()
}

total_women <- sum(origins$women_15_44, na.rm = TRUE)

build_row <- function(g30, g60, key, day, hour) {
  g30c <- clean(st_intersection(g30, land))
  g60c <- clean(st_intersection(st_union(g60, g30), land))
  ring <- clean(st_difference(g60c, g30c))

  bands <- st_sf(key = key, day = day, hour = hour,
                 band = c("0 to 30", "30 to 60"),
                 geometry = c(g30c, ring))

  in30 <- lengths(st_intersects(origins, g30c)) > 0
  in60 <- (lengths(st_intersects(origins, g60c)) > 0) | in30
  w30  <- sum(origins$women_15_44[in30], na.rm = TRUE)
  w60  <- sum(origins$women_15_44[in60 & !in30], na.rm = TRUE)

  list(
    bands = bands,
    stats = tibble(key = key, day = day, hour = hour,
                   women_30 = w30, women_30_60 = w60,
                   women_over60 = total_women - w30 - w60,
                   total = total_women)
  )
}

results <- pmap(list(all_rows$g30, all_rows$g60, all_rows$key, all_rows$day, all_rows$hour),
                build_row)

bands <- map(results, "bands") %>%
  bind_rows() %>%
  st_simplify(dTolerance = 40, preserveTopology = TRUE) %>%
  st_transform(4326)

stats <- map(results, "stats") %>% bind_rows()

land_out <- st_sf(geometry = st_simplify(land, dTolerance = 40, preserveTopology = TRUE)) %>%
  st_transform(4326)

app_data <- list(
  hospitals = hospitals_ll,
  bands     = bands,
  stats     = stats,
  land      = land_out,
  meta      = list(dates = dates, built = Sys.Date())
)

out_file <- file.path(app_dir, "data", "app_data.rds")
dir.create(dirname(out_file), recursive = TRUE, showWarnings = FALSE)
saveRDS(app_data, out_file)

message("Saved ", nrow(bands), " ring polygons to ", out_file, "; size: ",
        round(file.size(out_file) / 1e6, 1), " MB")
