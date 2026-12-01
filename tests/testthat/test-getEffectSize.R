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

# Two groups with the same number of samples; samples are paired by order
paired_tse <- tse[, tse$Geographical_location %in% c("Ahmednagar", "Nashik")]
paired_tse$id <- ave(
    seq_len(ncol(paired_tse)), paired_tse$Geographical_location,
    FUN = seq_along
)

test_that("getEffectSize calculates paired Cohen's d", {
    res <- getEffectSize(
        paired_tse, counts ~ Geographical_location,
        method = "cohen", pair.by = "id"
    )
    row <- res[res$rownames == "Firmicutes", ]

    counts <- SummarizedExperiment::assay(paired_tse, "counts")["Firmicutes", ]
    is_first <- paired_tse$Geographical_location == "Ahmednagar"
    expected <- effsize::cohen.d(
        counts[is_first][order(paired_tse$id[is_first])],
        counts[!is_first][order(paired_tse$id[!is_first])],
        paired = TRUE
    )

    expect_equal(nrow(res), nrow(paired_tse))
    expect_equal(row$group1, "Ahmednagar")
    expect_equal(row$group2, "Nashik")
    expect_equal(row$effsize, unname(expected$estimate))
    expect_equal(c(row$conf.low, row$conf.high), unname(expected$conf.int))
})

test_that("getEffectSize uses only pairs present in both groups", {
    # Remove one sample so that its pair has no partner
    removed <- paired_tse[, -1L]
    res <- getEffectSize(
        removed, counts ~ Geographical_location,
        method = "cohen", pair.by = "id"
    )
    row <- res[res$rownames == "Firmicutes", ]

    counts <- SummarizedExperiment::assay(paired_tse, "counts")["Firmicutes", ]
    is_first <- paired_tse$Geographical_location == "Ahmednagar"
    first <- counts[is_first][order(paired_tse$id[is_first])]
    second <- counts[!is_first][order(paired_tse$id[!is_first])]
    expected <- effsize::cohen.d(first[-1L], second[-1L], paired = TRUE)

    expect_equal(row$effsize, unname(expected$estimate))
})

test_that("getEffectSize does not support paired Cliff's delta", {
    expect_warning(
        res <- getEffectSize(
            paired_tse, counts ~ Geographical_location,
            method = "cliff", pair.by = "id"
        ),
        "Paired Cliff's delta is not supported"
    )
    expect_null(res)
})
