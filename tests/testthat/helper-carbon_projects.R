# A small `carbon_projects` database with the release's columns and types,
# so the writer and the release reader can be tested without the network
# sources. Rows are inserted in the order the database keeps
# (continent, country, id) and cover every geometry type in the release.
local_carbon_projects_db <- function(dir) {
  db_path <- fs::path(dir, "fixture.duckdb")
  con <- DBI::dbConnect(duckdb::duckdb(), dbdir = db_path)
  on.exit(DBI::dbDisconnect(con, shutdown = TRUE), add = TRUE)
  DBI::dbExecute(con, "INSTALL spatial; LOAD spatial;")
  DBI::dbExecute(
    con,
    "CREATE TABLE carbon_projects AS
     SELECT id, project_name, area_role, registry_name, methodology,
            project_type, continent, country, project_developer,
            project_start_date::DATE AS project_start_date,
            project_end_date::DATE AS project_end_date,
            entry_date::DATE AS entry_date,
            processing_approach, pd_declined, filename,
            ST_AsWKB(ST_GeomFromText(wkt))::BLOB AS geometry
       FROM (VALUES
         ('VCS1001', 'Kasigau', 'project', 'Verra', 'VM0009', 'AD',
          'africa', 'Kenya', 'Dev A', '2005-01-01', '2035-01-01', '2023-05-01',
          'Official', 'No', 'https://example.org/africa.parquet',
          'POLYGON((38.5 -3.8, 38.9 -3.8, 38.9 -3.4, 38.5 -3.4, 38.5 -3.8))'),
         ('VCS1001', 'Kasigau', 'accounting', 'Verra', 'VM0009', 'AD',
          'africa', 'Kenya', 'Dev A', '2005-01-01', '2035-01-01', '2023-05-01',
          'Official', 'No', 'https://example.org/africa.parquet',
          'MULTIPOLYGON(((38 -4, 39 -4, 39 -3, 38 -3, 38 -4), (38.2 -3.8, 38.4 -3.8, 38.4 -3.6, 38.2 -3.6, 38.2 -3.8)))'),
         ('GS2002', 'Woodlots', 'project', 'Gold Standard', NULL, 'ARR',
          'africa', 'Malawi', 'Dev B', NULL, NULL, '2023-06-01',
          'Georeferenced', 'N/A', 'https://example.org/africa.parquet',
          'MULTIPOINT((34.1 -13.5), (34.2 -13.6))'),
         ('VCS1477', 'Peatland', 'project', 'Verra', 'VM0007', 'AD',
          'asia', 'Indonesia', 'Dev C', '2010-11-01', '2070-10-31', '2023-05-01',
          'Linear', 'No', 'https://example.org/asia.parquet',
          'MULTIPOLYGON(((113 -2, 113.5 -2, 113.5 -1.5, 113 -1.5, 113 -2)), ((114 -2, 114.2 -2, 114.2 -1.8, 114 -1.8, 114 -2)))'),
         ('VCS1477', 'Peatland', 'reference', 'Verra', 'VM0007', 'AD',
          'asia', 'Indonesia', 'Dev C', '2010-11-01', '2070-10-31', '2023-05-01',
          'Method', 'No', 'https://example.org/asia.parquet',
          'POINT(113.2 -1.7)'),
         ('VCS0868', 'Alto Mayo', 'project', 'Verra', NULL, 'AD',
          'south_america', 'Peru', NULL, NULL, NULL, NULL,
          'Official', 'Yes', 'https://example.org/south_america.parquet',
          'POLYGON((-77.5 -5.9, -77.1 -5.9, -77.1 -5.5, -77.5 -5.5, -77.5 -5.9))')
       ) AS v(id, project_name, area_role, registry_name, methodology,
              project_type, continent, country, project_developer,
              project_start_date, project_end_date, entry_date,
              processing_approach, pd_declined, filename, wkt)"
  )
  db_path
}

# Query a parquet file or database through a fresh in-memory DuckDB
# connection with the spatial extension loaded (DuckDB 1.5 needs it to cast
# GEOMETRY to BLOB).
local_duckdb <- function(env = parent.frame()) {
  con <- DBI::dbConnect(duckdb::duckdb())
  withr::defer(DBI::dbDisconnect(con, shutdown = TRUE), envir = env)
  DBI::dbExecute(con, "INSTALL spatial; LOAD spatial;")
  con
}
