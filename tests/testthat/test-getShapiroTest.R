# Tests for getShapiroTest
data(peerj13075, package = "mia")
tse <- peerj13075
tse <- mia::agglomerateByRank(tse, "phylum")

test_that("getShapiroTest returns one row per feature", {
    res <- getShapiroTest(tse, counts ~ Geographical_location)
    expect_s3_class(res, "data.frame")
    expect_true(all(c("rownames", "statistic", "p", "p.adj") %in% names(res)))
    expect_false(anyDuplicated(res$rownames) > 0)
})

test_that("getShapiroTest tests the residuals of the group model", {
    res <- getShapiroTest(tse, counts ~ Geographical_location)
    row <- res[res$rownames == "Firmicutes", ]

    counts <- SummarizedExperiment::assay(tse, "counts")["Firmicutes", ]
    residuals <- lm(counts ~ factor(tse$Geographical_location)) |> residuals()
    expected <- shapiro.test(residuals)

    expect_equal(unname(row$statistic), unname(expected$statistic))
    expect_equal(row$p, expected$p.value)
})

test_that("getShapiroTest does not test the values themselves", {
    res <- getShapiroTest(tse, counts ~ Geographical_location)
    row <- res[res$rownames == "Firmicutes", ]

    counts <- SummarizedExperiment::assay(tse, "counts")["Firmicutes", ]
    values <- shapiro.test(counts)

    expect_false(isTRUE(all.equal(
        unname(row$statistic), unname(values$statistic)
    )))
})

test_that("getShapiroTest adjusts p-values", {
    res <- getShapiroTest(tse, counts ~ Geographical_location)
    expect_equal(res$p.adj, stats::p.adjust(res$p, method = "BH"))

    res <- getShapiroTest(
        tse, counts ~ Geographical_location,
        p.adjust.method = "bonferroni"
    )
    expect_equal(res$p.adj, stats::p.adjust(res$p, method = "bonferroni"))
})

test_that("getShapiroTest ignores missing values", {
    counts <- SummarizedExperiment::assay(tse, "counts")
    counts["Firmicutes", 1L] <- NA
    SummarizedExperiment::assay(tse, "counts") <- counts

    res <- getShapiroTest(tse, counts ~ Geographical_location)
    row <- res[res$rownames == "Firmicutes", ]

    keep <- !is.na(counts["Firmicutes", ])
    residuals <- lm(
        counts["Firmicutes", keep] ~ factor(tse$Geographical_location[keep])
    ) |> residuals()

    expect_equal(row$p, shapiro.test(residuals)$p.value)
})

test_that("getShapiroTest skips features without variation in residuals", {
    counts <- SummarizedExperiment::assay(tse, "counts")
    counts["Firmicutes", ] <- 1
    SummarizedExperiment::assay(tse, "counts") <- counts

    res <- getShapiroTest(tse, counts ~ Geographical_location)
    expect_false("Firmicutes" %in% res$rownames)
    expect_equal(nrow(res), nrow(tse) - 1L)
})

test_that("getShapiroTest supports several variables", {
    res <- getShapiroTest(tse, counts ~ Geographical_location + Gender)
    row <- res[res$rownames == "Firmicutes", ]

    counts <- SummarizedExperiment::assay(tse, "counts")["Firmicutes", ]
    residuals <- lm(
        counts ~ factor(tse$Geographical_location) + factor(tse$Gender)
    ) |> residuals()

    expect_equal(row$p, shapiro.test(residuals)$p.value)
})

# Subjects measured at several timepoints
data(Kumaraswamy2024, package = "miaTime")
paired_tse <- Kumaraswamy2024[1:10, ]
paired_tse$timepoint <- factor(paired_tse$timepoint)

test_that("getShapiroTest supports random effects", {
    res <- getShapiroTest(
        paired_tse, signal ~ timepoint + (1 | subject)
    )
    row <- res[res$rownames == rownames(paired_tse)[[1L]], ]

    d <- data.frame(
        values = SummarizedExperiment::assay(paired_tse, "signal")[1L, ],
        timepoint = paired_tse$timepoint, subject = paired_tse$subject
    )
    fit <- lmerTest::lmer(values ~ timepoint + (1 | subject), data = d)
    expect_equal(row$p, shapiro.test(residuals(fit))$p.value)
})
