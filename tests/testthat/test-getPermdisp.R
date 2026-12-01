# Tests for getPermdisp
data(peerj13075, package = "mia")
tse <- peerj13075
tse <- mia::agglomerateByRank(tse, "phylum")

test_that("getPermdisp returns a single test for all groups", {
    set.seed(1)
    res <- getPermdisp(tse, counts ~ Geographical_location)

    expect_s3_class(res, "data.frame")
    expect_identical(colnames(res), c("n", "Df", "F", "p"))
    expect_equal(nrow(res), 1L)
    expect_equal(res$n, sum(!is.na(tse$Geographical_location)))
    # Two degrees of freedom for three groups
    expect_equal(res$Df, 2)
})

test_that("getPermdisp matches betadisper and permutest", {
    set.seed(1)
    res <- getPermdisp(tse, counts ~ Geographical_location)

    abundance <- t(SummarizedExperiment::assay(tse, "counts"))
    set.seed(1)
    fit <- vegan::betadisper(
        vegan::vegdist(abundance, method = "bray"),
        tse$Geographical_location
    )
    expected <- vegan::permutest(fit, permutations = 999L)$tab

    expect_equal(res$F, expected$F[[1L]])
    expect_equal(res$p, expected[["Pr(>F)"]][[1L]])
})

test_that("getPermdisp uses the method and permutations arguments", {
    set.seed(1)
    bray <- getPermdisp(tse, counts ~ Geographical_location)
    set.seed(1)
    euclidean <- getPermdisp(
        tse, counts ~ Geographical_location,
        method = "euclidean", permutations = 99L
    )

    expect_false(isTRUE(all.equal(bray$F, euclidean$F)))
    # The smallest possible p-value is 1 / (permutations + 1)
    expect_gte(euclidean$p, 1 / 100)
})

test_that("getPermdisp ignores samples with missing group", {
    tse$Geographical_location[1L] <- NA
    set.seed(1)
    res <- getPermdisp(tse, counts ~ Geographical_location)

    expect_equal(res$n, sum(!is.na(tse$Geographical_location)))
})

test_that("getPermdisp requires at least two groups", {
    one_group <- tse[, tse$Geographical_location == "Pune"]
    expect_error(
        getPermdisp(one_group, counts ~ Geographical_location),
        "at least two groups"
    )
})

test_that("getPermdisp fails with multiple RHS vars", {
    expect_error(
        getPermdisp(tse, counts ~ Geographical_location + Gender),
        "exactly one"
    )
})
