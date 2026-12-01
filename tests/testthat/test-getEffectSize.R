# Tests for getEffectSize
data(peerj13075, package = "mia")
tse <- peerj13075
tse <- mia::agglomerateByRank(tse, "phylum")

test_that("getEffectSize matches effsize for each feature and pair", {
    res <- getEffectSize(tse, counts ~ Geographical_location)
    row <- res[res$rownames == "Firmicutes" &
        res$group1 == "Ahmednagar" & res$group2 == "Pune", ]

    keep <- tse$Geographical_location %in% c("Ahmednagar", "Pune")
    expected <- effsize::cliff.delta(
        SummarizedExperiment::assay(tse, "counts")["Firmicutes", keep],
        factor(tse$Geographical_location[keep],
            levels = c("Ahmednagar", "Pune")
        )
    )

    expect_equal(row$effsize, unname(expected$estimate))
    expect_equal(c(row$conf.low, row$conf.high), unname(expected$conf.int))
    expect_equal(row$magnitude, as.character(expected$magnitude))
})

test_that("getEffectSize calculates Cohen's d", {
    res <- getEffectSize(tse, counts ~ Gender, method = "cohen")
    row <- res[res$rownames == "Firmicutes", ]

    expected <- effsize::cohen.d(
        SummarizedExperiment::assay(tse, "counts")["Firmicutes", ],
        factor(tse$Gender, levels = c(row$group1, row$group2))
    )

    expect_equal(row$effsize, unname(expected$estimate))
})

test_that("getEffectSize returns every feature and pair of groups", {
    res <- getEffectSize(tse, counts ~ Geographical_location)

    expect_identical(
        colnames(res),
        c(
            "rownames", "group1", "group2", "effsize", "conf.low",
            "conf.high", "magnitude"
        )
    )
    expect_equal(nrow(res), nrow(tse) * 3L)
})

test_that("getEffectSize requires one grouping variable", {
    expect_error(
        getEffectSize(tse, counts ~ Gender + Diet),
        "exactly one grouping variable"
    )
})

################################################################################
# Difference, ratio and log ratio
################################################################################

test_that("getEffectSize calculates the difference and ratio of means", {
    counts <- SummarizedExperiment::assay(tse, "counts")["Firmicutes", ]
    in_group <- function(group) {
        counts[tse$Geographical_location == group]
    }
    expected_means <- c(
        Ahmednagar = mean(in_group("Ahmednagar")),
        Pune = mean(in_group("Pune"))
    )

    get_row <- function(method) {
        res <- getEffectSize(
            tse, counts ~ Geographical_location,
            method = method
        )
        res[res$rownames == "Firmicutes" &
            res$group1 == "Ahmednagar" & res$group2 == "Pune", ]
    }

    expect_equal(
        get_row("difference")$effsize,
        expected_means[["Ahmednagar"]] - expected_means[["Pune"]]
    )
    expect_equal(
        get_row("ratio")$effsize,
        expected_means[["Ahmednagar"]] / expected_means[["Pune"]]
    )
    expect_equal(
        get_row("log_ratio")$effsize,
        log2(expected_means[["Ahmednagar"]] / expected_means[["Pune"]])
    )
})

test_that("getEffectSize has no interval or magnitude for ratios", {
    for (method in c("difference", "ratio", "log_ratio")) {
        res <- getEffectSize(
            tse, counts ~ Geographical_location,
            method = method
        )
        expect_true(all(is.na(res$conf.low)))
        expect_true(all(is.na(res$conf.high)))
        expect_true(all(is.na(res$magnitude)))
        expect_false(any(is.na(res$effsize) & res$rownames == "Firmicutes"))
    }
})

test_that("getEffectSize log ratio is the log2 of the ratio", {
    ratio <- getEffectSize(
        tse, counts ~ Geographical_location,
        method = "ratio"
    )
    log_ratio <- getEffectSize(
        tse, counts ~ Geographical_location,
        method = "log_ratio"
    )

    expect_equal(log_ratio$effsize, log2(ratio$effsize))
})

test_that("getEffectSize gives positive difference if group1 is higher", {
    counts <- SummarizedExperiment::assay(tse, "counts")
    counts["Firmicutes", ] <- ifelse(
        tse$Geographical_location == "Ahmednagar", 100, 10
    )
    SummarizedExperiment::assay(tse, "counts") <- counts

    res <- getEffectSize(
        tse, counts ~ Geographical_location,
        method = "difference"
    )
    row <- res[res$rownames == "Firmicutes" &
        res$group1 == "Ahmednagar" & res$group2 == "Pune", ]

    expect_equal(row$effsize, 90)
})

################################################################################
# NA handling and group checks
################################################################################

test_that("getEffectSize ignores missing values", {
    counts <- SummarizedExperiment::assay(tse, "counts")
    counts["Firmicutes", 1L] <- NA
    SummarizedExperiment::assay(tse, "counts") <- counts

    res <- getEffectSize(tse, counts ~ Geographical_location)
    row <- res[res$rownames == "Firmicutes" &
        res$group1 == "Ahmednagar" & res$group2 == "Pune", ]

    values <- counts["Firmicutes", ]
    keep <- tse$Geographical_location %in% c("Ahmednagar", "Pune") &
        !is.na(values)
    expected <- effsize::cliff.delta(
        values[keep],
        factor(tse$Geographical_location[keep],
            levels = c("Ahmednagar", "Pune")
        )
    )

    expect_equal(row$effsize, unname(expected$estimate))
})

test_that("getEffectSize returns NA if a group has no values", {
    counts <- SummarizedExperiment::assay(tse, "counts")
    counts["Firmicutes", tse$Geographical_location == "Nashik"] <- NA
    SummarizedExperiment::assay(tse, "counts") <- counts

    res <- getEffectSize(tse, counts ~ Geographical_location)
    firmicutes <- res[res$rownames == "Firmicutes", ]
    has_nashik <- firmicutes$group1 == "Nashik" | firmicutes$group2 == "Nashik"

    expect_true(all(is.na(firmicutes$effsize[has_nashik])))
    expect_true(all(is.na(firmicutes$magnitude[has_nashik])))
    expect_false(any(is.na(firmicutes$effsize[!has_nashik])))
    # The number of rows does not depend on missing values
    expect_equal(nrow(res), nrow(tse) * 3L)
})

test_that("getEffectSize requires at least two groups", {
    one_group <- tse[, tse$Geographical_location == "Pune"]
    expect_error(
        getEffectSize(one_group, counts ~ Geographical_location),
        "at least two groups"
    )
})

test_that("getEffectSize gives positive values if group1 is higher", {
    counts <- SummarizedExperiment::assay(tse, "counts")
    is_pune <- tse$Geographical_location == "Pune"
    counts["Firmicutes", ] <- ifelse(is_pune, 1000, 1) +
        seq_len(ncol(counts))
    SummarizedExperiment::assay(tse, "counts") <- counts

    res <- getEffectSize(tse, counts ~ Geographical_location)
    row <- res[res$rownames == "Firmicutes" &
        res$group1 == "Ahmednagar" & res$group2 == "Pune", ]

    expect_equal(row$effsize, -1)
    expect_equal(row$magnitude, "large")
})

################################################################################
# Paired data
################################################################################

# Subjects measured at several timepoints
data(Kumaraswamy2024, package = "miaTime")
time_tse <- Kumaraswamy2024
time_tse$timepoint <- factor(time_tse$timepoint)
paired_tse <- time_tse[, time_tse$timepoint %in% c("1", "2")]

# Values of the first two timepoints for subjects measured at both
get_paired_values <- function(tse, feature) {
    values <- SummarizedExperiment::assay(tse, "signal")[feature, ]
    first <- tse$timepoint == "1"
    second <- tse$timepoint == "2"
    subjects <- intersect(tse$subject[first], tse$subject[second])
    list(
        first = values[first][match(subjects, tse$subject[first])],
        second = values[second][match(subjects, tse$subject[second])]
    )
}

test_that("getEffectSize calculates paired Cohen's d", {
    res <- getEffectSize(
        paired_tse, signal ~ timepoint,
        method = "cohen", pair.by = "subject"
    )
    feature <- rownames(paired_tse)[[1L]]
    row <- res[res$rownames == feature, ]

    values <- get_paired_values(paired_tse, feature)
    expected <- effsize::cohen.d(values$first, values$second, paired = TRUE)

    expect_equal(nrow(res), nrow(paired_tse))
    expect_equal(row$group1, "1")
    expect_equal(row$group2, "2")
    expect_equal(row$effsize, unname(expected$estimate))
    expect_equal(c(row$conf.low, row$conf.high), unname(expected$conf.int))
})

test_that("getEffectSize uses only pairs present in both groups", {
    # Remove one sample so that its pair has no partner
    removed <- paired_tse[, -1L]
    res <- getEffectSize(
        removed, signal ~ timepoint,
        method = "cohen", pair.by = "subject"
    )
    feature <- rownames(paired_tse)[[1L]]
    row <- res[res$rownames == feature, ]

    values <- get_paired_values(removed, feature)
    expected <- effsize::cohen.d(values$first, values$second, paired = TRUE)

    expect_lt(
        length(values$first),
        length(get_paired_values(paired_tse, feature)$first)
    )
    expect_equal(row$effsize, unname(expected$estimate))
})

test_that("getEffectSize does not support paired Cliff's delta", {
    expect_warning(
        res <- getEffectSize(
            paired_tse, signal ~ timepoint,
            method = "cliff", pair.by = "subject"
        ),
        "Paired Cliff's delta is not supported"
    )
    expect_null(res)
})

test_that("getEffectSize calculates paired differences and ratios", {
    feature <- rownames(paired_tse)[[1L]]
    values <- get_paired_values(paired_tse, feature)

    get_effect_size <- function(method) {
        res <- getEffectSize(
            paired_tse, signal ~ timepoint,
            method = method, pair.by = "subject"
        )
        res[res$rownames == feature, ]$effsize
    }

    expect_equal(
        get_effect_size("difference"),
        mean(values$first - values$second)
    )
    expect_equal(
        get_effect_size("ratio"),
        mean(values$first) / mean(values$second)
    )
    expect_equal(
        get_effect_size("log_ratio"),
        log2(mean(values$first) / mean(values$second))
    )
})
