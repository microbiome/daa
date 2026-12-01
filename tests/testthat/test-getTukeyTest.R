# Tests for getTukeyTest
data(peerj13075, package = "mia")
tse <- peerj13075
tse <- mia::agglomerateByRank(tse, "phylum")

test_that("getTukeyTest returns one row per feature and pair of groups", {
    res <- getTukeyTest(tse, counts ~ Geographical_location)
    expect_s3_class(res, "data.frame")
    expect_true(all(c("rownames", "group1", "group2", "estimate", "p.adj") %in%
        names(res)))
    expect_false(anyDuplicated(paste(res$rownames, res$group1, res$group2)) > 0)
})

test_that("getTukeyTest matches TukeyHSD", {
    res <- getTukeyTest(tse, counts ~ Geographical_location)
    row <- res[res$rownames == "Firmicutes" &
        res$group1 == "Ahmednagar" & res$group2 == "Nashik", ]

    counts <- SummarizedExperiment::assay(tse, "counts")["Firmicutes", ]
    fit <- aov(counts ~ factor(tse$Geographical_location)) |> TukeyHSD()
    expected <- fit[[1L]]["Nashik-Ahmednagar", ]

    expect_equal(row$estimate, unname(expected["diff"]))
    expect_equal(row$p.adj, unname(expected["p adj"]), tolerance = 1e-3)
})

test_that("getTukeyTest fails with multiple RHS vars", {
    expect_error(
        getTukeyTest(tse, counts ~ Geographical_location + Gender),
        "exactly one"
    )
})
