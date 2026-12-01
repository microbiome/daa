# Tests for getTTest
data(peerj13075, package = "mia")
tse <- peerj13075
tse <- mia::agglomerateByRank(tse, "phylum")
tse <- mia::addAlpha(tse, index = "shannon")

test_that("getTTest with assay works", {
    res <- getTTest(tse, counts ~ Geographical_location)
    expect_s3_class(res, "data.frame")
    expect_true("p" %in% names(res))
})

test_that("getTTest with colData variable works", {
    res <- getTTest(tse, shannon ~ Geographical_location)
    expect_s3_class(res, "data.frame")
})

test_that("getTTest fails with multiple RHS vars", {
    expect_error(
        getTTest(tse, counts ~ Geographical_location + Age),
        "exactly one"
    )
})

test_that("getTTest compares paired samples", {
    # Subjects measured at two timepoints
    data(Kumaraswamy2024, package = "miaTime")
    paired_tse <- Kumaraswamy2024
    paired_tse$timepoint <- factor(paired_tse$timepoint)
    paired_tse <- paired_tse[, paired_tse$timepoint %in% c("1", "2")]

    res <- getTTest(
        paired_tse, signal ~ timepoint,
        pair.by = "subject"
    )
    feature <- rownames(paired_tse)[[1L]]
    row <- res[res$rownames == feature, ]

    values <- SummarizedExperiment::assay(paired_tse, "signal")[feature, ]
    first <- paired_tse$timepoint == "1"
    second <- paired_tse$timepoint == "2"
    subjects <- intersect(
        paired_tse$subject[first], paired_tse$subject[second]
    )
    expected <- t.test(
        values[first][match(subjects, paired_tse$subject[first])],
        values[second][match(subjects, paired_tse$subject[second])],
        paired = TRUE
    )

    expect_equal(unname(row$statistic), unname(expected$statistic))
    expect_equal(row$p, expected$p.value)
})
