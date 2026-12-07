# wheredd 0.3.0

* `carbon_proj_db_to_file()` writes GeoParquet. The `geometry` column has
  Parquet's GEOMETRY logical type (GeoParquet 2.0), and the file also carries
  GeoParquet 1.0 `geo` metadata for older readers. No coordinate reference
  system is written, so readers take the coordinates as WGS 84 longitude and
  latitude. Every other column and the row order are unchanged.
* The next data release is written in this form. Release v0.2.0 stays as
  published: plain WKB with no `geo` metadata.
* `carbon_proj_db()` reads a release in either form and stores the geometry
  as a WKB BLOB, as before. Building from a release now loads DuckDB's
  spatial extension, which DuckDB 1.5 needs to cast GEOMETRY to BLOB.
* wheredd 0.2.0 copies a release's columns as read, so its database built
  from a GeoParquet release holds GEOMETRY rather than BLOB. With 0.2.0, pass
  `tag = "v0.2.0"` to keep the WKB table.
