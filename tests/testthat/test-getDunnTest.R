# Tests for getDunnTest
data(peerj13075, package = "mia")
tse <- peerj13075
tse <- mia::agglomerateByRank(tse, "phylum")

test_that("getDunnTest returns one row per feature and pair of groups", {
    res <- getDunnTest(tse, counts ~ Geographical_location)
    expect_s3_class(res, "data.frame")
    expect_true(all(c("rownames", "group1", "group2", "p", "p.adj") %in%
        names(res)))
    expect_false(anyDuplicated(paste(res$rownames, res$group1, res$group2)) > 0)
})

test_that("getDunnTest matches dunn_test for each feature", {
    res <- getDunnTest(tse, counts ~ Geographical_location)
    row <- res[res$rownames == "Firmicutes" &
        res$group1 == "Ahmednagar" & res$group2 == "Pune", ]

    df <- data.frame(
        counts = SummarizedExperiment::assay(tse, "counts")["Firmicutes", ],
        group = tse$Geographical_location
    )
    expected <- rstatix::dunn_test(df, counts ~ group)
    expected <- expected[expected$group1 == "Ahmednagar" &
        expected$group2 == "Pune", ]

    expect_equal(row$statistic, expected$statistic)
    expect_equal(row$p, expected$p)
    expect_equal(row$p.adj, expected$p.adj)
})

test_that("getDunnTest fails with multiple RHS vars", {
    expect_error(
        getDunnTest(tse, counts ~ Geographical_location + Gender),
        "exactly one"
    )
})
