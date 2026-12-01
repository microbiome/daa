# Tests for getChisqTest
data(peerj13075, package = "mia")
tse <- peerj13075
tse <- mia::agglomerateByRank(tse, "phylum")

test_that("getChisqTest returns one row per tested feature", {
    res <- getChisqTest(tse, counts ~ Geographical_location)
    expect_s3_class(res, "data.frame")
    expect_true(all(c("rownames", "n", "statistic", "df", "p", "p.adj") %in%
        names(res)))
    expect_false(anyDuplicated(res$rownames) > 0)
})

test_that("getChisqTest matches chisq.test on presence", {
    res <- getChisqTest(tse, counts ~ Geographical_location)
    feature <- res$rownames[[1L]]

    counts <- SummarizedExperiment::assay(tse, "counts")[feature, ]
    expected <- chisq.test(table(tse$Geographical_location, counts > 0))

    expect_equal(res$statistic[[1L]], unname(expected$statistic))
    expect_equal(res$p[[1L]], expected$p.value)
    expect_equal(res$df[[1L]], unname(expected$parameter))
})

test_that("getChisqTest skips features without variation in presence", {
    counts <- SummarizedExperiment::assay(tse, "counts")
    counts["Firmicutes", ] <- 1
    SummarizedExperiment::assay(tse, "counts") <- counts

    res <- getChisqTest(tse, counts ~ Geographical_location)
    expect_false("Firmicutes" %in% res$rownames)
})

test_that("getChisqTest adjusts p-values", {
    res <- getChisqTest(tse, counts ~ Geographical_location)
    expect_equal(res$p.adj, stats::p.adjust(res$p, method = "BH"))
})

test_that("getChisqTest fails with multiple RHS vars", {
    expect_error(
        getChisqTest(tse, counts ~ Geographical_location + Gender),
        "exactly one"
    )
})
