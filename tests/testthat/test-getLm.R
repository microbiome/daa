# Tests for getLm
data(peerj13075, package = "mia")
tse <- peerj13075
tse <- mia::agglomerateByRank(tse, "phylum")
tse <- mia::transformAssay(tse, method = "pa")
tse <- mia::transformAssay(tse, method = "rclr")

test_that("getLm returns data frame", {
    res <- getLm(tse, rclr ~ Geographical_location)
    expect_s3_class(res, "data.frame")
    expect_true(all(c("rownames", "variable", "estimate", "p_value", "q_value") %in% names(res)))
})

test_that("getLm allows disabling p-value adjustment", {
    res <- getLm(tse, rclr ~ Geographical_location, p_adjust_method = NULL)
    expect_s3_class(res, "data.frame")
    expect_false("q_value" %in% names(res))
})

################################################################################
# Mixed models
################################################################################

# Subjects measured at three timepoints; subset of features for speed
data(Kumaraswamy2024, package = "miaTime")
time_tse <- Kumaraswamy2024[1:10, ]
time_tse$timepoint <- factor(time_tse$timepoint)
time_tse <- mia::transformAssay(
    time_tse,
    assay.type = "signal", method = "rclr"
)

test_that("getLm fits a mixed model with random effects", {
    res <- getLm(time_tse, rclr ~ timepoint + (1 | subject))
    expect_s3_class(res, "data.frame")
    expect_true(all(c(
        "rownames", "variable", "estimate", "p_value",
        "q_value"
    ) %in% names(res)))
    # One coefficient for each timepoint except the reference
    expect_equal(nrow(res), nrow(time_tse) * 2L)
    expect_false("(Intercept)" %in% res$variable)
})

test_that("getLm matches lmer for each feature", {
    res <- getLm(time_tse, rclr ~ timepoint + (1 | subject))
    feature <- rownames(time_tse)[[1L]]
    row <- res[res$rownames == feature & res$variable == "timepoint2", ]

    data_model <- data.frame(
        abundance = SummarizedExperiment::assay(time_tse, "rclr")[feature, ],
        timepoint = time_tse$timepoint,
        subject = time_tse$subject
    )
    fit <- lmerTest::lmer(
        abundance ~ timepoint + (1 | subject),
        data = data_model
    )
    expected <- summary(fit)$coefficients["timepoint2", ]

    expect_equal(row$estimate, unname(expected["Estimate"]))
    expect_equal(row$p_value, unname(expected["Pr(>|t|)"]))
})

test_that("getLm uses a linear model without random effects", {
    res <- getLm(time_tse, rclr ~ timepoint)
    feature <- rownames(time_tse)[[1L]]
    row <- res[res$rownames == feature & res$variable == "timepoint2", ]

    data_model <- data.frame(
        abundance = SummarizedExperiment::assay(time_tse, "rclr")[feature, ],
        timepoint = time_tse$timepoint
    )
    expected <- summary(lm(abundance ~ timepoint, data = data_model))
    expected <- expected$coefficients["timepoint2", ]

    expect_equal(row$estimate, unname(expected["Estimate"]))
    expect_equal(row$p_value, unname(expected["Pr(>|t|)"]))
})

test_that("getLm allows disabling p-value adjustment of mixed models", {
    res <- getLm(
        time_tse, rclr ~ timepoint + (1 | subject),
        p_adjust_method = NULL
    )
    expect_false("q_value" %in% names(res))
})
