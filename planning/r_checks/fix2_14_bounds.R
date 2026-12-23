# One-sided upper 95% limit (Clopper-Pearson) on a rate when 0 of n fail
n <- c(sentences_one_run = 40, replies_pooled_three_runs = 120, earlier_illustration = 50)
upper <- vapply(n, function(k) binom.test(0, k, alternative = "less")$conf.int[2], numeric(1))
print(round(upper, 4))
print(round(1 - 0.05^(1 / n), 4))
