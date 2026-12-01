# Tests for getWilcoxonTest
data(peerj13075, package = "mia")
tse <- peerj13075
tse <- mia::agglomerateByRank(tse, "phylum")
tse <- mia::addAlpha(tse, index = "shannon")

test_that("getWilcoxonTest with assay works", {
    res <- getWilcoxonTest(tse, counts ~ Geographical_location)
    expect_s3_class(res, "data.frame")
    expect_true("p" %in% names(res))
})

test_that("getWilcoxonTest with colData variable works", {
    res <- getWilcoxonTest(tse, shannon ~ Geographical_location)
    expect_s3_class(res, "data.frame")
})

test_that("getWilcoxonTest has one row per feature and comparison", {
    res <- getWilcoxonTest(tse, counts ~ Geographical_location)
    keys <- paste(res$rownames, res$group1, res$group2)

    expect_false(anyDuplicated(keys) > 0L)
})

################################################################################
# Paired tests
################################################################################

# Subjects measured at several timepoints
data(Kumaraswamy2024, package = "miaTime")
time_tse <- Kumaraswamy2024
time_tse$timepoint <- factor(time_tse$timepoint)
paired_tse <- time_tse[, time_tse$timepoint %in% c("1", "2")]

test_that("getWilcoxonTest compares paired samples", {
    res <- getWilcoxonTest(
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
    expected <- wilcox.test(
        values[first][match(subjects, paired_tse$subject[first])],
        values[second][match(subjects, paired_tse$subject[second])],
        paired = TRUE
    )

    expect_equal(row$p, expected$p.value)
})
