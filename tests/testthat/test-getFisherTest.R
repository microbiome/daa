# Tests for getFisherTest
data(peerj13075, package = "mia")
tse <- peerj13075
tse <- mia::agglomerateByRank(tse, "phylum")

test_that("getFisherTest returns one row per tested feature", {
    res <- getFisherTest(tse, counts ~ Geographical_location)
    expect_s3_class(res, "data.frame")
    expect_true(all(c("rownames", "n", "p", "p.adj") %in% names(res)))
    expect_false(anyDuplicated(res$rownames) > 0)
})

test_that("getFisherTest matches fisher.test on presence", {
    res <- getFisherTest(tse, counts ~ Geographical_location)
    feature <- res$rownames[[1L]]

    counts <- SummarizedExperiment::assay(tse, "counts")[feature, ]
    expected <- fisher.test(table(tse$Geographical_location, counts > 0))

    expect_equal(res$p[[1L]], expected$p.value)
    expect_equal(res$n[[1L]], ncol(tse))
})

test_that("getFisherTest skips features without variation in presence", {
    counts <- SummarizedExperiment::assay(tse, "counts")
    counts["Firmicutes", ] <- 1
    SummarizedExperiment::assay(tse, "counts") <- counts

    res <- getFisherTest(tse, counts ~ Geographical_location)
    expect_false("Firmicutes" %in% res$rownames)
})

test_that("getFisherTest uses the detection threshold", {
    low <- getFisherTest(tse, counts ~ Geographical_location)
    high <- getFisherTest(tse, counts ~ Geographical_location, detection = 100)

    feature <- high$rownames[[1L]]
    counts <- SummarizedExperiment::assay(tse, "counts")[feature, ]
    expected <- fisher.test(table(tse$Geographical_location, counts > 100))

    expect_equal(high$p[[1L]], expected$p.value)
    expect_false(isTRUE(all.equal(low$p, high$p)))
})

test_that("getFisherTest adjusts p-values", {
    res <- getFisherTest(tse, counts ~ Geographical_location)
    expect_equal(res$p.adj, stats::p.adjust(res$p, method = "BH"))
})

test_that("getFisherTest fails with multiple RHS vars", {
    expect_error(
        getFisherTest(tse, counts ~ Geographical_location + Gender),
        "exactly one"
    )
})
