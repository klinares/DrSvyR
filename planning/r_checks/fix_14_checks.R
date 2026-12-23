x <- c("<<>>><", ">><<<>")
print(gsub("<<<|>>>", "", x))
# 95% upper bound on a rate when 0 of n items fail
n <- c(50, 60, 75)
print(data.frame(items = n, upper = round(1 - 0.05^(1 / n), 3)))
