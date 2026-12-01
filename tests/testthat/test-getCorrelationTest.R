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

    # rstatix rounds the correlation coefficient to two significant digits
    expect_equal(unname(row$cor), signif(unname(expected$estimate), 2))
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

    expect_equal(unname(row$cor), signif(unname(expected$estimate), 2))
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

    expect_equal(unname(row$cor), signif(unname(expected$estimate), 2))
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

test_that("getCorrelationTest calculates partial Spearman correlation", {
    res <- getCorrelationTest(
        tse, counts ~ score,
        adjust.by = c("Gender", "Diet")
    )
    row <- res[res$rownames == "Firmicutes", ]

    md <- as.data.frame(SummarizedExperiment::colData(tse))
    md$counts <- rank(SummarizedExperiment::assay(tse, "counts")["Firmicutes", ])
    md$score <- rank(tse$score)
    counts_adjusted <- lm(counts ~ Gender + Diet, data = md) |> residuals()
    score_adjusted <- lm(score ~ Gender + Diet, data = md) |> residuals()
    expected <- stats::cor.test(counts_adjusted, score_adjusted)

    expect_equal(unname(row$cor), signif(unname(expected$estimate), 2))
    expect_equal(row$p, expected$p.value)
    expect_true(all(c("p.adj", "var1", "var2") %in% names(res)))
})

test_that("getCorrelationTest rejects Kendall with adjust.by", {
    expect_error(
        getCorrelationTest(
            tse, counts ~ score,
            method = "kendall", adjust.by = "Gender"
        ),
        "Kendall"
    )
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

################################################################################
# Adjustment with a mixed model
################################################################################

# Subjects measured at three timepoints; subset of features for speed
data(Kumaraswamy2024, package = "miaTime")
time_tse <- Kumaraswamy2024[1:10, ]
time_tse$timepoint <- factor(time_tse$timepoint)
set.seed(1)
time_tse$score <- rnorm(ncol(time_tse))

test_that("getCorrelationTest correlates residuals of a mixed model", {
    res <- getCorrelationTest(
        time_tse, signal ~ score,
        method = "pearson", adjust.by = ~ timepoint + (1 | subject)
    )
    feature <- rownames(time_tse)[[1L]]
    row <- res[res$rownames == feature, ]

    data_model <- data.frame(
        signal = SummarizedExperiment::assay(time_tse, "signal")[feature, ],
        score = time_tse$score,
        timepoint = time_tse$timepoint,
        subject = time_tse$subject
    )
    signal_adjusted <- lme4::lmer(
        signal ~ timepoint + (1 | subject),
        data = data_model
    ) |> residuals()
    score_adjusted <- lme4::lmer(
        score ~ timepoint + (1 | subject),
        data = data_model
    ) |> residuals()
    expected <- stats::cor.test(signal_adjusted, score_adjusted)

    expect_equal(unname(row$cor), signif(unname(expected$estimate), 2))
    expect_equal(row$p, expected$p.value)
})

test_that("getCorrelationTest accepts a formula without random effects", {
    from_formula <- getCorrelationTest(
        time_tse, signal ~ score,
        method = "pearson", adjust.by = ~timepoint
    )
    from_names <- getCorrelationTest(
        time_tse, signal ~ score,
        method = "pearson", adjust.by = "timepoint"
    )

    expect_equal(from_formula, from_names)
})

test_that("getCorrelationTest mixed model differs from a linear model", {
    mixed <- getCorrelationTest(
        time_tse, signal ~ score,
        method = "pearson", adjust.by = ~ timepoint + (1 | subject)
    )
    linear <- getCorrelationTest(
        time_tse, signal ~ score,
        method = "pearson", adjust.by = "timepoint"
    )

    expect_false(isTRUE(all.equal(mixed$p, linear$p)))
})
