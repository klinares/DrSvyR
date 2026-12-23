library(mcptools); print(getNamespaceExports("mcptools")); for (f in getNamespaceExports("mcptools")) {cat("\n==",f,"\n"); print(args(get(f)))}
