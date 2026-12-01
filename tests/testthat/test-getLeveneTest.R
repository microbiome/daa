# Tests for getLeveneTest
data(peerj13075, package = "mia")
tse <- peerj13075
tse <- mia::agglomerateByRank(tse, "phylum")

test_that("getLeveneTest returns one row per feature", {
    res <- getLeveneTest(tse, counts ~ Geographical_location)
    expect_s3_class(res, "data.frame")
    expect_true(all(c("rownames", "df1", "df2", "statistic", "p") %in%
        names(res)))
    expect_false(anyDuplicated(res$rownames) > 0)
})

test_that("getLeveneTest matches the test on deviations from the median", {
    res <- getLeveneTest(tse, counts ~ Geographical_location)
    row <- res[res$rownames == "Firmicutes", ]

    counts <- SummarizedExperiment::assay(tse, "counts")["Firmicutes", ]
    group <- factor(tse$Geographical_location)
    deviation <- abs(counts - ave(counts, group, FUN = median))
    expected <- anova(lm(deviation ~ group))

    expect_equal(row$statistic, expected[["F value"]][[1L]])
    expect_equal(row$p, expected[["Pr(>F)"]][[1L]])
})

test_that("getLeveneTest does not warn about the grouping variable", {
    expect_no_warning(getLeveneTest(tse, counts ~ Geographical_location))
})

test_that("getLeveneTest fails with multiple RHS vars", {
    expect_error(
        getLeveneTest(tse, counts ~ Geographical_location + Gender),
        "exactly one"
    )
})
