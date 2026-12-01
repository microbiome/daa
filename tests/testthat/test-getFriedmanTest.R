# Tests for getFriedmanTest
# Subjects measured at three timepoints
data(Kumaraswamy2024, package = "miaTime")
tse <- Kumaraswamy2024
tse$timepoint <- factor(tse$timepoint)

# Subjects measured at all timepoints
complete_subjects <- Reduce(
    intersect,
    lapply(levels(tse$timepoint), function(timepoint) {
        tse$subject[tse$timepoint == timepoint]
    })
)

test_that("getFriedmanTest returns one row per feature", {
    res <- getFriedmanTest(tse, signal ~ timepoint, pair.by = "subject")
    expect_s3_class(res, "data.frame")
    expect_true(all(c("rownames", "n", "statistic", "df", "p") %in%
        names(res)))
    expect_false(anyDuplicated(res$rownames) > 0)
    expect_equal(nrow(res), nrow(tse))
})

test_that("getFriedmanTest matches friedman.test", {
    res <- getFriedmanTest(tse, signal ~ timepoint, pair.by = "subject")
    feature <- rownames(tse)[[1L]]
    row <- res[res$rownames == feature, ]

    keep <- tse$subject %in% complete_subjects
    values <- tapply(
        SummarizedExperiment::assay(tse, "signal")[feature, keep],
        list(tse$subject[keep], tse$timepoint[keep]),
        sum
    )
    expected <- friedman.test(values[complete_subjects, ])

    expect_equal(unname(row$statistic), unname(expected$statistic))
    expect_equal(row$p, expected$p.value)
})

test_that("getFriedmanTest uses only pairing IDs present in all groups", {
    res <- getFriedmanTest(tse, signal ~ timepoint, pair.by = "subject")

    # Subjects with missing timepoints are left out
    expect_lt(length(complete_subjects), length(unique(tse$subject)))
    expect_true(all(res$n == length(complete_subjects)))
})

test_that("getFriedmanTest fails with multiple RHS vars", {
    expect_error(
        getFriedmanTest(tse, signal ~ timepoint + sex, pair.by = "subject"),
        "exactly one"
    )
})

test_that("getFriedmanTest fails with unknown pair.by", {
    expect_error(
        getFriedmanTest(tse, signal ~ timepoint, pair.by = "nonexistent"),
        "not found"
    )
})
