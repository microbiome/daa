# Tests for getCorrelationTest
data(peerj13075, package = "mia")
tse <- peerj13075
tse <- mia::agglomerateByRank(tse, "phylum")
tse <- mia::addAlpha(tse, index = "shannon")
# Numeric variable to correlate with
set.seed(1)
tse$score <- rnorm(ncol(tse))

test_that("getCorrelationTest with assay works", {
    res <- getCorrelationTest(tse, counts ~ score)
    expect_s3_class(res, "data.frame")
    expect_true(all(c("rownames", "cor", "p", "p.adj") %in% names(res)))
})

test_that("getCorrelationTest with colData variable works", {
    res <- getCorrelationTest(tse, shannon ~ score)
    expect_s3_class(res, "data.frame")
    expect_equal(nrow(res), 1L)
})

test_that("getCorrelationTest matches cor.test for each feature", {
    res <- getCorrelationTest(tse, counts ~ score, method = "pearson")
    row <- res[res$rownames == "Firmicutes", ]

    expected <- stats::cor.test(
        SummarizedExperiment::assay(tse, "counts")["Firmicutes", ],
        tse$score,
        method = "pearson"
    )

    # rstatix rounds the correlation coefficient to two decimals
    expect_equal(unname(row$cor), round(unname(expected$estimate), 2))
    expect_equal(row$p, expected$p.value)
})

test_that("getCorrelationTest uses Spearman correlation by default", {
    res <- getCorrelationTest(tse, counts ~ score)
    expect_true(all(res$method == "Spearman"))
})

test_that("getCorrelationTest adjusts p-values", {
    res <- getCorrelationTest(tse, counts ~ score)
    expect_equal(res$p.adj, stats::p.adjust(res$p, method = "BH"))

    res <- getCorrelationTest(
        tse, counts ~ score,
        p.adjust.method = "bonferroni"
    )
    expect_equal(res$p.adj, stats::p.adjust(res$p, method = "bonferroni"))
})

test_that("getCorrelationTest ignores missing values", {
    tse$score[1L] <- NA
    res <- getCorrelationTest(tse, counts ~ score, method = "pearson")
    row <- res[res$rownames == "Firmicutes", ]

    counts <- SummarizedExperiment::assay(tse, "counts")["Firmicutes", ]
    keep <- !is.na(tse$score)
    expected <- stats::cor.test(counts[keep], tse$score[keep])

    expect_equal(unname(row$cor), round(unname(expected$estimate), 2))
})

test_that("getCorrelationTest skips features without variance", {
    counts <- SummarizedExperiment::assay(tse, "counts")
    counts["Firmicutes", ] <- 1
    SummarizedExperiment::assay(tse, "counts") <- counts

    res <- getCorrelationTest(tse, counts ~ score)
    expect_false("Firmicutes" %in% res$rownames)
    expect_equal(nrow(res), nrow(tse) - 1L)
})

test_that("getCorrelationTest fails with multiple RHS vars", {
    expect_error(
        getCorrelationTest(tse, counts ~ score + Gender),
        "exactly one"
    )
})

test_that("getCorrelationTest fails with non-numeric RHS", {
    expect_error(
        getCorrelationTest(tse, counts ~ Geographical_location),
        "must be numeric"
    )
})

################################################################################
# Adjustment for covariates
################################################################################

test_that("getCorrelationTest correlates residuals with adjust.by", {
    res <- getCorrelationTest(
        tse, counts ~ score,
        method = "pearson", adjust.by = c("Gender", "Diet")
    )
    row <- res[res$rownames == "Firmicutes", ]

    counts <- SummarizedExperiment::assay(tse, "counts")["Firmicutes", ]
    counts_adjusted <- lm(counts ~ Gender + Diet, data = as.data.frame(
        SummarizedExperiment::colData(tse)
    )) |> residuals()
    score_adjusted <- lm(score ~ Gender + Diet, data = as.data.frame(
        SummarizedExperiment::colData(tse)
    )) |> residuals()
    expected <- stats::cor.test(counts_adjusted, score_adjusted)

    expect_equal(unname(row$cor), round(unname(expected$estimate), 2))
    expect_equal(row$p, expected$p.value)
})

test_that("getCorrelationTest removes the effect of a covariate", {
    # Both variables depend on Gender only
    set.seed(1)
    is_male <- as.numeric(tse$Gender == "Male")
    counts <- SummarizedExperiment::assay(tse, "counts")
    counts["Firmicutes", ] <- 10 * is_male + rnorm(ncol(tse))
    SummarizedExperiment::assay(tse, "counts") <- counts
    tse$score <- is_male + rnorm(ncol(tse), sd = 0.1)

    unadjusted <- getCorrelationTest(tse, counts ~ score, method = "pearson")
    adjusted <- getCorrelationTest(
        tse, counts ~ score,
        method = "pearson", adjust.by = "Gender"
    )

    expect_gt(unadjusted[unadjusted$rownames == "Firmicutes", ]$cor, 0.9)
    expect_lt(abs(adjusted[adjusted$rownames == "Firmicutes", ]$cor), 0.5)
})

test_that("getCorrelationTest ignores samples with missing covariates", {
    tse$Gender[1L] <- NA
    res <- getCorrelationTest(
        tse, counts ~ score,
        method = "pearson", adjust.by = "Gender"
    )

    expect_s3_class(res, "data.frame")
    expect_equal(nrow(res), nrow(tse))
})

test_that("getCorrelationTest fails with unknown covariate", {
    expect_error(
        getCorrelationTest(tse, counts ~ score, adjust.by = "nonexistent"),
        "not found"
    )
})
