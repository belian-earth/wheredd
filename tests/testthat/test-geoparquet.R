test_that("carbon_proj_db_to_file writes GeoParquet 2.0 with one 1.0 geo key and no CRS", {
  dir <- withr::local_tempdir()
  db_path <- local_carbon_projects_db(dir)
  out <- carbon_proj_db_to_file(fs::path(dir, "release.parquet"), db_path = db_path)

  con <- local_duckdb()

  # The 2.0 form: Parquet's GEOMETRY logical type, without a CRS.
  logical_type <- DBI::dbGetQuery(
    con,
    glue::glue_sql(
      "SELECT logical_type FROM parquet_schema({out}) WHERE name = 'geometry'",
      .con = con
    )
  )$logical_type
  expect_match(logical_type, "^GeometryType\\(")
  expect_match(logical_type, "crs=<null>", fixed = TRUE)

  # A CRS would read as GEOMETRY('<crs>').
  type <- DBI::dbGetQuery(
    con,
    glue::glue_sql(
      "SELECT DISTINCT typeof(geometry) AS type FROM read_parquet({out})",
      .con = con
    )
  )$type
  expect_identical(type, "GEOMETRY")

  # The 1.0 metadata: one `geo` key, WKB, and no `crs` member, which
  # GeoParquet reads as OGC:CRS84 (WGS 84 longitude and latitude).
  geo <- DBI::dbGetQuery(
    con,
    glue::glue_sql(
      "SELECT decode(value)::JSON ->> '$.version' AS version,
              decode(value)::JSON ->> '$.primary_column' AS primary_column,
              decode(value)::JSON ->> '$.columns.geometry.encoding' AS encoding,
              json_exists(decode(value)::JSON, '$.columns.geometry.crs') AS has_crs
         FROM parquet_kv_metadata({out})
        WHERE decode(key) = 'geo'",
      .con = con
    )
  )
  expect_identical(nrow(geo), 1L)
  expect_identical(geo$version, "1.0.0")
  expect_identical(geo$primary_column, "geometry")
  expect_identical(geo$encoding, "WKB")
  expect_false(geo$has_crs)
})

test_that("carbon_proj_db_to_file keeps every column, value and the row order", {
  dir <- withr::local_tempdir()
  db_path <- local_carbon_projects_db(dir)
  out <- carbon_proj_db_to_file(fs::path(dir, "release.parquet"), db_path = db_path)

  con <- local_duckdb()
  DBI::dbExecute(
    con,
    glue::glue_sql("ATTACH {db_path} AS fixture (READ_ONLY)", .con = con)
  )
  expected <- DBI::dbGetQuery(con, "SELECT * FROM fixture.carbon_projects")
  written <- DBI::dbGetQuery(
    con,
    glue::glue_sql(
      "SELECT * REPLACE (geometry::BLOB AS geometry) FROM read_parquet({out})",
      .con = con
    )
  )
  expect_identical(written, expected)
})

test_that("carbon_proj_db_to_file reads a table that holds GEOMETRY", {
  # wheredd 0.2.0 copies the release's columns as read, so a database it
  # builds from a GeoParquet release holds GEOMETRY rather than WKB.
  dir <- withr::local_tempdir()
  first <- carbon_proj_db_to_file(
    fs::path(dir, "first.parquet"),
    db_path = local_carbon_projects_db(dir)
  )

  legacy_db <- fs::path(dir, "legacy.duckdb")
  legacy <- DBI::dbConnect(duckdb::duckdb(), dbdir = legacy_db)
  DBI::dbExecute(
    legacy,
    glue::glue_sql(
      "CREATE TABLE carbon_projects AS SELECT * FROM read_parquet({first})",
      .con = legacy
    )
  )
  legacy_type <- DBI::dbGetQuery(
    legacy,
    "SELECT data_type FROM information_schema.columns
      WHERE table_name = 'carbon_projects' AND column_name = 'geometry'"
  )$data_type
  DBI::dbDisconnect(legacy, shutdown = TRUE)
  expect_identical(legacy_type, "GEOMETRY")

  second <- carbon_proj_db_to_file(
    fs::path(dir, "second.parquet"),
    db_path = legacy_db
  )

  con <- local_duckdb()
  read_back <- function(path) {
    DBI::dbGetQuery(
      con,
      glue::glue_sql(
        "SELECT * REPLACE (geometry::BLOB AS geometry) FROM read_parquet({path})",
        .con = con
      )
    )
  }
  expect_identical(read_back(second), read_back(first))
})

test_that("the release reader stores WKB from the plain v0.2.0 form and from GeoParquet", {
  dir <- withr::local_tempdir()
  db_path <- local_carbon_projects_db(dir)
  geoparquet <- carbon_proj_db_to_file(
    fs::path(dir, "geoparquet.parquet"),
    db_path = db_path
  )

  con <- local_duckdb()
  DBI::dbExecute(
    con,
    glue::glue_sql("ATTACH {db_path} AS fixture (READ_ONLY)", .con = con)
  )

  # The v0.2.0 release was written by this COPY: WKB in a BLOB column, no
  # `geo` key.
  plain <- fs::path(dir, "plain.parquet")
  DBI::dbExecute(
    con,
    glue::glue_sql(
      "COPY fixture.carbon_projects TO {plain} (FORMAT 'parquet', COMPRESSION 'zstd')",
      .con = con
    )
  )
  expect_identical(
    DBI::dbGetQuery(
      con,
      glue::glue_sql(
        "SELECT DISTINCT typeof(geometry) AS type FROM read_parquet({plain})",
        .con = con
      )
    )$type,
    "BLOB"
  )
  expect_identical(
    nrow(DBI::dbGetQuery(
      con,
      glue::glue_sql(
        "SELECT 1 FROM parquet_kv_metadata({plain}) WHERE decode(key) = 'geo'",
        .con = con
      )
    )),
    0L
  )

  continents <- c("africa", "asia")
  expected <- DBI::dbGetQuery(
    con,
    glue::glue_sql(
      "SELECT * FROM fixture.carbon_projects
        WHERE continent IN ({continents*})
        ORDER BY continent, country, id, area_role",
      .con = con
    )
  )

  for (path in c(plain, geoparquet)) {
    db <- DBI::dbConnect(duckdb::duckdb())
    carbon_proj_db_from_parquet(db, path, continents)
    type <- DBI::dbGetQuery(
      db,
      "SELECT data_type FROM information_schema.columns
        WHERE table_name = 'carbon_projects' AND column_name = 'geometry'"
    )$data_type
    built <- DBI::dbGetQuery(
      db,
      "SELECT * FROM carbon_projects ORDER BY continent, country, id, area_role"
    )
    DBI::dbDisconnect(db, shutdown = TRUE)

    expect_identical(type, "BLOB", label = fs::path_file(path))
    expect_identical(built, expected, label = fs::path_file(path))
  }
})
