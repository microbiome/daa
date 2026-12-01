# Tests for getGlm
data(peerj13075, package = "mia")
tse <- peerj13075
tse <- mia::agglomerateByRank(tse, "phylum")
tse <- mia::transformAssay(tse, method = "pa")

test_that("getGlm returns data frame", {
    res <- getGlm(tse, counts ~ Geographical_location)
    expect_s3_class(res, "data.frame")
    expect_true(all(c(
        "rownames", "variable", "estimate", "p_value",
        "q_value"
    ) %in% names(res)))
    expect_false("(Intercept)" %in% res$variable)
})

test_that("getGlm allows disabling p-value adjustment", {
    res <- getGlm(tse, counts ~ Geographical_location, p_adjust_method = NULL)
    expect_false("q_value" %in% names(res))
})

test_that("getGlm matches glm with the Poisson family", {
    res <- getGlm(tse, counts ~ Geographical_location)
    feature <- rownames(tse)[[2L]]
    row <- res[res$rownames == feature &
        res$variable == "Geographical_locationNashik", ]
    data_model <- data.frame(
        abundance = SummarizedExperiment::assay(tse, "counts")[feature, ],
        group = tse$Geographical_location
    )
    fit <- summary(glm(abundance ~ group, poisson(), data_model))$coefficients
    expect_equal(row$estimate, unname(fit["groupNashik", "Estimate"]))
    expect_equal(row$p_value, unname(fit["groupNashik", "Pr(>|z|)"]))
})

test_that("getGlm matches glm.nb with the negative binomial family", {
    res <- getGlm(tse, counts ~ Geographical_location, family = "negbin")
    feature <- rownames(tse)[[2L]]
    row <- res[res$rownames == feature &
        res$variable == "Geographical_locationNashik", ]
    data_model <- data.frame(
        abundance = SummarizedExperiment::assay(tse, "counts")[feature, ],
        group = tse$Geographical_location
    )
    fit <- summary(MASS::glm.nb(abundance ~ group, data = data_model))
    expect_equal(row$estimate, unname(fit$coefficients["groupNashik", "Estimate"]))
    expect_equal(row$p_value, unname(fit$coefficients["groupNashik", "Pr(>|z|)"]))
})

test_that("getGlm with the Gaussian family matches getLm", {
    res_glm <- getGlm(
        tse, counts ~ Geographical_location,
        family = gaussian()
    )
    res_lm <- getLm(tse, counts ~ Geographical_location)
    expect_equal(res_glm$estimate, res_lm$estimate)
    expect_equal(res_glm$p_value, res_lm$p_value)
})

test_that("getGlm fits a logistic regression with the binomial family", {
    res <- getGlm(
        tse, pa ~ Geographical_location + Gender,
        family = binomial(),
        p_adjust_method = NULL
    )
    feature <- "Bacteroidetes"
    row <- res[res$rownames == feature & res$variable == "GenderMale", ]
    data_model <- data.frame(
        abundance = SummarizedExperiment::assay(tse, "pa")[feature, ],
        group = tse$Geographical_location, gender = tse$Gender
    )
    fit <- summary(glm(abundance ~ group + gender, binomial(), data_model))
    expect_equal(row$estimate, unname(fit$coefficients["genderMale", "Estimate"]))
    expect_equal(row$p_value, unname(fit$coefficients["genderMale", "Pr(>|z|)"]))
})

test_that("getGlm uses an offset from colData or a vector", {
    tse$log_total <- log(colSums(SummarizedExperiment::assay(tse, "counts")))
    res <- getGlm(
        tse, counts ~ Geographical_location,
        offset = "log_total",
        p_adjust_method = NULL
    )
    feature <- rownames(tse)[[2L]]
    row <- res[res$rownames == feature &
        res$variable == "Geographical_locationNashik", ]
    data_model <- data.frame(
        abundance = SummarizedExperiment::assay(tse, "counts")[feature, ],
        group = tse$Geographical_location, log_total = tse$log_total
    )
    fit <- summary(glm(
        abundance ~ group + offset(log_total), poisson(), data_model
    ))$coefficients
    expect_equal(row$estimate, unname(fit["groupNashik", "Estimate"]))
    expect_equal(row$p_value, unname(fit["groupNashik", "Pr(>|z|)"]))
    # A vector gives the same result as the column
    res_vector <- getGlm(
        tse, counts ~ Geographical_location,
        offset = tse$log_total,
        p_adjust_method = NULL
    )
    expect_equal(res_vector, res)
    # The offset changes the result
    res_none <- getGlm(tse, counts ~ Geographical_location)
    expect_false(isTRUE(all.equal(res$estimate, res_none$estimate)))
})

test_that("getGlm uses an offset with the negative binomial family", {
    tse$log_total <- log(colSums(SummarizedExperiment::assay(tse, "counts")))
    res <- getGlm(
        tse, counts ~ Geographical_location,
        family = "negbin",
        offset = "log_total"
    )
    expect_s3_class(res, "data.frame")
    expect_true(all(is.finite(res$estimate)))
})

test_that("getGlm checks the offset", {
    expect_error(
        getGlm(tse, counts ~ Geographical_location, offset = "missing"),
        "'offset' must be a column"
    )
    expect_error(
        getGlm(tse, counts ~ Geographical_location, offset = c(1, 2)),
        "'offset' must be a numeric vector"
    )
})
