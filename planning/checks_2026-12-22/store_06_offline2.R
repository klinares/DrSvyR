S <- commandArgs(TRUE)[1]
con <- DBI::dbConnect(duckdb::duckdb(shared_home=FALSE))
print(DBI::dbGetQuery(con,"select name, value from duckdb_settings() where name in ('extension_directory','custom_extension_repository','allow_extensions','home_directory')"))
print(DBI::dbGetQuery(con,"select extension_name, installed, install_path from duckdb_extensions() where extension_name in ('fts','vss')"))
DBI::dbDisconnect(con, shutdown=TRUE)
