p <- c("btw","commons","ellmer","shinychat","ragnar","duckdb","PracTools","tidymodels","survey","srvyr","pins","vctrs","rsconnect")
i <- installed.packages()
print(i[intersect(p, rownames(i)), "Version"]); print(setdiff(p, rownames(i)))
