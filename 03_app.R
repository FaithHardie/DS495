# Driving time to birthing hospitals on Oahu


library(shiny)
library(bslib)
library(leaflet)
library(sf)
library(dplyr)
library(shinyWidgets)

dat  <- readRDS("data/app_data.rds")
hosp <- dat$hospitals

hour_labels <- sapply(0:23, function(h) {
  hh <- h %% 12
  if (hh == 0) hh <- 12
  paste(hh, if (h < 12) "AM" else "PM")
})

cols <- c(near = "#2c7bb6", mid = "#fdae61", far = "#d7191c")

hosp_choices <- c(
  "All birthing hospitals"          = "all",
  "All, excluding Tripler (military)" = "all_civ",
  setNames(hosp$key, hosp$label)
)

about_modal <- modalDialog(
  title = "About this map",
  easyClose = TRUE,
  p("This map shows how long it takes to drive to the five hospitals on Oʻahu that provide labor and delivery care: Queen's, Kapiʻolani, Kaiser Moanalua, Castle, and Tripler Army Medical Center. Blue areas are within 30 minutes of the selected hospital, orange areas are 30 to 60 minutes away, and red areas are more than 60 minutes away. Choosing one of the combined options shows the time to the nearest hospital in the group."),
  p("Drive times come from Mapbox and reflect typical traffic for the selected hour on a weekday or a weekend day, so the ranges grow and shrink through the day. The percentages count women aged 15 to 44 using 2020 to 2024 American Community Survey estimates, placing each census tract at the population-weighted center of its 2020 census blocks."),
  p("Tripler primarily serves military families and may not be available to every resident, so a combined option without Tripler is included. Travel time shows potential access only. It does not reflect insurance, provider choice, hospital capacity, or traffic during a specific emergency."),
  p(paste0("Data built ", format(dat$meta$built, "%B %d, %Y"), ".")),
  footer = modalButton("Close")
)

ui <- page_sidebar(
  title = "Drive Time to Birthing Hospitals on Oʻahu",
  theme = bs_theme(version = 5, bootswatch = "flatly"),
  sidebar = sidebar(
    width = 330,
    selectInput("hospital", "Hospital", choices = hosp_choices, selected = "all"),
    radioButtons("day", "Day", inline = TRUE,
                 choices = c("Weekday" = "weekday", "Weekend" = "weekend")),
    sliderTextInput("hour", "Departure time", choices = hour_labels,
                    selected = "8 AM", grid = TRUE,
                    animate = animationOptions(interval = 1500)),
    hr(),
    uiOutput("stats"),
    hr(),
    actionLink("about", "About this map and its limits")
  ),
  card(full_screen = TRUE, leafletOutput("map", height = "100%"))
)

server <- function(input, output, session) {
  
  observeEvent(input$about, showModal(about_modal))
  
  hour_val <- reactive(match(input$hour, hour_labels) - 1L)
  
  sel_bands <- reactive({
    dat$bands %>%
      filter(key == input$hospital, day == input$day, hour == hour_val(),
             !st_is_empty(geometry))
  })
  
  output$map <- renderLeaflet({
    bb <- st_bbox(dat$land)
    leaflet(options = leafletOptions(minZoom = 9)) %>%
      addProviderTiles(providers$Esri.WorldGrayCanvas) %>%
      addPolygons(data = dat$land, fillColor = cols[["far"]], fillOpacity = 0.45,
                  stroke = FALSE) %>%
      fitBounds(bb[["xmin"]], bb[["ymin"]], bb[["xmax"]], bb[["ymax"]]) %>%
      addLegend(position = "bottomright",
                colors = unname(cols),
                labels = c("30 minutes or less", "30 to 60 minutes", "Over 60 minutes"),
                title = "Drive time", opacity = 0.85)
  })
  
  # Redraw rings and hospital markers whenever a control changes
  observe({
    b <- sel_bands()
    sel <- input$hospital
    
    h <- hosp %>%
      mutate(selected = case_when(
        sel == "all"     ~ TRUE,
        sel == "all_civ" ~ key != "tripler",
        TRUE             ~ key == sel
      ))
    
    proxy <- leafletProxy("map") %>%
      clearGroup("bands") %>%
      clearGroup("hospitals")
    
    if (nrow(b) > 0) {
      b$fill  <- ifelse(b$band == "0 to 30", cols[["near"]], cols[["mid"]])
      b$lab   <- ifelse(b$band == "0 to 30", "30 minutes or less", "30 to 60 minutes")
      proxy <- proxy %>%
        addPolygons(data = b, fillColor = ~fill, fillOpacity = 1,
                    color = "white", weight = 0.5, label = ~lab, group = "bands")
    }
    
    proxy %>%
      addCircleMarkers(
        data = h, layerId = ~key, group = "hospitals",
        radius = ~6 + sqrt(beds) * 0.9,
        fillColor = ~ifelse(selected, "#111111", "#9e9e9e"),
        fillOpacity = 0.95, color = "white", weight = 2,
        label = ~label,
        popup = ~paste0("<b>", label, "</b><br>", FAC_NAME,
                        "<br>Labor &amp; delivery beds: ", beds,
                        ifelse(key == "tripler", "<br><i>Military facility</i>", ""))
      )
  })
  # Tapping a hospital on the map selects it
  observeEvent(input$map_marker_click, {
    id <- input$map_marker_click$id
    if (!is.null(id) && id %in% hosp$key) {
      updateSelectInput(session, "hospital", selected = id)
    }
  })
  
  output$stats <- renderUI({
    s <- dat$stats %>%
      filter(key == input$hospital, day == input$day, hour == hour_val())
    if (nrow(s) == 0) return(NULL)
    
    row <- function(color, label, n) {
      div(style = "display:flex; align-items:center; margin-bottom:8px;",
          span(style = paste0("display:inline-block; width:16px; height:16px; ",
                              "border-radius:3px; margin-right:10px; background:", color)),
          div(strong(sprintf("%.0f%%", n / s$total * 100)), " ", label, br(),
              span(class = "text-muted", style = "font-size:0.85em;",
                   paste0(format(round(n), big.mark = ","), " women"))))
    }
    
    tagList(
      tags$h6("Women aged 15 to 44 by drive time"),
      row(cols[["near"]], "within 30 minutes",   s$women_30),
      row(cols[["mid"]],  "30 to 60 minutes",    s$women_30_60),
      row(cols[["far"]],  "over 60 minutes",     s$women_over60)
    )
  })
}

shinyApp(ui, server)
