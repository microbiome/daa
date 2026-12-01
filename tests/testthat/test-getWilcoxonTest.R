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

effect_size_columns <- c("effsize", "conf.low", "conf.high", "magnitude")

test_that("getWilcoxonTest adds Cliff's delta by default", {
    res <- getWilcoxonTest(tse, counts ~ Geographical_location)
    es <- getEffectSize(tse, counts ~ Geographical_location)
    merged <- merge(
        as.data.frame(res)[, c("rownames", "group1", "group2", "effsize")],
        es[, c("rownames", "group1", "group2", "effsize")],
        by = c("rownames", "group1", "group2")
    )

    expect_true(all(effect_size_columns %in% names(res)))
    expect_equal(nrow(merged), nrow(res))
    expect_equal(merged$effsize.x, merged$effsize.y)
})

test_that("getWilcoxonTest has one row per feature and comparison", {
    res <- getWilcoxonTest(tse, counts ~ Geographical_location)
    keys <- paste(res$rownames, res$group1, res$group2)

    expect_false(anyDuplicated(keys) > 0L)
    expect_false(any(is.na(res$effsize)))
})

test_that("getWilcoxonTest adds Cohen's d", {
    res <- getWilcoxonTest(
        tse, counts ~ Geographical_location,
        effect.size = "cohen"
    )
    es <- getEffectSize(tse, counts ~ Geographical_location, method = "cohen")
    merged <- merge(
        as.data.frame(res)[, c("rownames", "group1", "group2", "effsize")],
        es[, c("rownames", "group1", "group2", "effsize")],
        by = c("rownames", "group1", "group2")
    )

    expect_true(all(effect_size_columns %in% names(res)))
    expect_equal(nrow(merged), nrow(res))
    expect_equal(merged$effsize.x, merged$effsize.y)
})

test_that("getWilcoxonTest rejects unknown effect sizes", {
    expect_error(
        getWilcoxonTest(tse, counts ~ Geographical_location,
            effect.size = "other"
        ),
        "should be one of"
    )
})

################################################################################
# Paired tests
################################################################################

paired_tse <- tse[, tse$Geographical_location %in% c("Ahmednagar", "Nashik")]
paired_tse$id <- ave(
    seq_len(ncol(paired_tse)), paired_tse$Geographical_location,
    FUN = seq_along
)

test_that("getWilcoxonTest warns and skips paired Cliff's delta", {
    expect_warning(
        res <- getWilcoxonTest(
            paired_tse, counts ~ Geographical_location,
            pair.by = "id"
        ),
        "Paired Cliff's delta is not supported"
    )
    expect_true("p" %in% names(res))
    expect_false(any(effect_size_columns %in% names(res)))
})

test_that("getWilcoxonTest adds paired Cohen's d", {
    res <- getWilcoxonTest(
        paired_tse, counts ~ Geographical_location,
        pair.by = "id", effect.size = "cohen"
    )
    es <- getEffectSize(
        paired_tse, counts ~ Geographical_location,
        method = "cohen", pair.by = "id"
    )
    merged <- merge(
        as.data.frame(res)[, c("rownames", "group1", "group2", "effsize")],
        es[, c("rownames", "group1", "group2", "effsize")],
        by = c("rownames", "group1", "group2")
    )

    expect_true(all(effect_size_columns %in% names(res)))
    expect_equal(merged$effsize.x, merged$effsize.y)
})
