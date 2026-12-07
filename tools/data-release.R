library(piggyback)

# A new tag for each release; never upload into an existing one. Releases up
# to v0.2.0 hold plain WKB; from wheredd 0.3.0 the file is GeoParquet 2.0
# with 1.0 metadata.
tag <- "v0.3.0"

# Write the release file in the working directory, replacing any older copy.
# This converts the v0.2.0 rows unchanged; to rebuild them from the source
# data instead, use `build_from = "source"` and drop `tag`.
db_path <- wheredd::carbon_proj_db(
  db_name = "wheredd_release",
  build_from = "release",
  tag = "v0.2.0",
  force = TRUE
)
wheredd::carbon_proj_db_to_file(
  "forest_carbon_boundaries.parquet",
  db_path = db_path
)

piggyback::pb_release_create(
  repo = "belian-earth/wheredd",
  tag = tag,
  prerelease = FALSE
)
# piggyback caches the release list, and a list read before GitHub shows the
# new release makes pb_upload() refuse it as not found: clear the cache,
# then confirm the tag is listed before uploading.
piggyback::.pb_cache_clear()
Sys.sleep(5)
releases <- piggyback::pb_releases(repo = "belian-earth/wheredd")
stopifnot(tag %in% releases$tag_name)

piggyback::pb_upload(
  file = fs::path("forest_carbon_boundaries.parquet"),
  repo = "belian-earth/wheredd",
  tag = tag
)
