# Tests for getPermanova
data(peerj13075, package = "mia")
tse <- peerj13075
tse <- mia::agglomerateByRank(tse, "phylum")

test_that("getPermanova returns a single test for all groups", {
    set.seed(1)
    res <- getPermanova(tse, counts ~ Geographical_location)

    expect_s3_class(res, "data.frame")
    expect_identical(colnames(res), c("n", "Df", "R2", "F", "p"))
    expect_equal(nrow(res), 1L)
    expect_equal(res$n, sum(!is.na(tse$Geographical_location)))
    # Two degrees of freedom for three groups
    expect_equal(res$Df, 2)
})

test_that("getPermanova matches adonis2 for all groups", {
    set.seed(1)
    res <- getPermanova(tse, counts ~ Geographical_location)

    abundance <- t(SummarizedExperiment::assay(tse, "counts"))
    set.seed(1)
    expected <- vegan::adonis2(
        vegan::vegdist(abundance, method = "bray") ~ group,
        data = data.frame(group = tse$Geographical_location)
    )

    expect_equal(res$R2, expected$R2[[1L]])
    expect_equal(res$F, expected$F[[1L]])
    expect_equal(res$p, expected[["Pr(>F)"]][[1L]])
})

test_that("getPermanova returns one row per pair of groups if pairwise", {
    set.seed(1)
    res <- getPermanova(tse, counts ~ Geographical_location, pairwise = TRUE)

    expect_s3_class(res, "data.frame")
    expect_identical(
        colnames(res),
        c("group1", "group2", "n", "Df", "R2", "F", "p", "p.adj")
    )
    expect_equal(nrow(res), 3L)
    expect_equal(
        res$n,
        c(
            sum(tse$Geographical_location %in% c("Ahmednagar", "Nashik")),
            sum(tse$Geographical_location %in% c("Ahmednagar", "Pune")),
            sum(tse$Geographical_location %in% c("Nashik", "Pune"))
        )
    )
})

test_that("getPermanova matches adonis2 for each pair of groups", {
    set.seed(1)
    res <- getPermanova(tse, counts ~ Geographical_location, pairwise = TRUE)
    row <- res[res$group1 == "Ahmednagar" & res$group2 == "Pune", ]

    keep <- tse$Geographical_location %in% c("Ahmednagar", "Pune")
    abundance <- t(SummarizedExperiment::assay(tse, "counts"))[keep, ]
    set.seed(1)
    expected <- vegan::adonis2(
        vegan::vegdist(abundance, method = "bray") ~ group,
        data = data.frame(group = factor(
            tse$Geographical_location[keep],
            levels = c("Ahmednagar", "Pune")
        ))
    )

    expect_equal(row$R2, expected$R2[[1L]])
    expect_equal(row$F, expected$F[[1L]])
    expect_equal(row$Df, expected$Df[[1L]])
})

test_that("getPermanova is reproducible with a seed", {
    set.seed(1)
    first <- getPermanova(tse, counts ~ Geographical_location, pairwise = TRUE)
    set.seed(1)
    second <- getPermanova(tse, counts ~ Geographical_location, pairwise = TRUE)

    expect_equal(first, second)
})

test_that("getPermanova adjusts p-values", {
    set.seed(1)
    res <- getPermanova(tse, counts ~ Geographical_location, pairwise = TRUE)
    expect_equal(res$p.adj, stats::p.adjust(res$p, method = "BH"))

    set.seed(1)
    res <- getPermanova(
        tse, counts ~ Geographical_location,
        pairwise = TRUE, p.adjust.method = "bonferroni"
    )
    expect_equal(res$p.adj, stats::p.adjust(res$p, method = "bonferroni"))
})

test_that("getPermanova uses the method and permutations arguments", {
    set.seed(1)
    bray <- getPermanova(tse, counts ~ Geographical_location, pairwise = TRUE)
    set.seed(1)
    euclidean <- getPermanova(
        tse, counts ~ Geographical_location,
        pairwise = TRUE, method = "euclidean", permutations = 99L
    )

    expect_false(isTRUE(all.equal(bray$R2, euclidean$R2)))
    # The smallest possible p-value is 1 / (permutations + 1)
    expect_gte(min(euclidean$p), 1 / 100)
})

test_that("getPermanova ignores samples with missing group", {
    tse$Geographical_location[1L] <- NA
    set.seed(1)
    res <- getPermanova(tse, counts ~ Geographical_location, pairwise = TRUE)

    expect_equal(
        sum(res$n[res$group1 == "Nashik" & res$group2 == "Pune"]),
        sum(tse$Geographical_location %in% c("Nashik", "Pune"))
    )
})

test_that("getPermanova requires at least two groups", {
    one_group <- tse[, tse$Geographical_location == "Pune"]
    expect_error(
        getPermanova(one_group, counts ~ Geographical_location),
        "at least two groups"
    )
})

test_that("getPermanova fails with multiple RHS vars", {
    expect_error(
        getPermanova(tse, counts ~ Geographical_location + Gender),
        "exactly one"
    )
})

test_that("getPermanova fails with unknown assay or variable", {
    expect_error(
        getPermanova(tse, nonexistent ~ Geographical_location),
        "All formula variables must be in"
    )
    expect_error(
        getPermanova(tse, counts ~ nonexistent),
        "All formula variables must be in"
    )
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

test_that("getPermanova permutes within pairs with pair.by", {
    set.seed(1)
    res <- getPermanova(
        paired_tse, counts ~ Geographical_location,
        pairwise = TRUE, pair.by = "id"
    )

    abundance <- t(SummarizedExperiment::assay(paired_tse, "counts"))
    set.seed(1)
    expected <- vegan::adonis2(
        vegan::vegdist(abundance, method = "bray") ~ group,
        data = data.frame(group = factor(
            paired_tse$Geographical_location,
            levels = c("Ahmednagar", "Nashik")
        )),
        permutations = permute::how(
            nperm = 999L, blocks = factor(paired_tse$id)
        )
    )

    expect_equal(nrow(res), 1L)
    expect_equal(res$n, ncol(paired_tse))
    expect_equal(res$F, expected$F[[1L]])
    expect_equal(res$p, expected[["Pr(>F)"]][[1L]])
})

test_that("getPermanova uses only pairs present in both groups", {
    removed <- paired_tse[, -1L]
    set.seed(1)
    res <- getPermanova(
        removed, counts ~ Geographical_location,
        pairwise = TRUE, pair.by = "id"
    )

    # The sample without a partner is also left out
    expect_equal(res$n, ncol(paired_tse) - 2L)
})

test_that("getPermanova pair.by gives different p-values than unpaired", {
    set.seed(1)
    unpaired <- getPermanova(paired_tse, counts ~ Geographical_location)
    set.seed(1)
    paired <- getPermanova(
        paired_tse, counts ~ Geographical_location,
        pair.by = "id"
    )

    # The test statistic is the same, only the permutations differ
    expect_equal(paired$F, unpaired$F)
    expect_false(isTRUE(all.equal(paired$p, unpaired$p)))
})

test_that("getPermanova uses only IDs present in all groups with pair.by", {
    # Three groups paired by order within the group
    three_groups <- tse
    three_groups$id <- ave(
        seq_len(ncol(three_groups)), three_groups$Geographical_location,
        FUN = seq_along
    )
    set.seed(1)
    res <- getPermanova(
        three_groups, counts ~ Geographical_location,
        pair.by = "id"
    )

    # Nashik has the fewest samples (11), so 11 IDs in each of 3 groups
    expect_equal(res$n, 3L * min(table(tse$Geographical_location)))
    expect_equal(nrow(res), 1L)
})

test_that("getPermanova returns NA if no pairs are shared", {
    # No pairing ID is present in both groups
    no_pairs <- paired_tse
    no_pairs$id[no_pairs$Geographical_location == "Nashik"] <-
        no_pairs$id[no_pairs$Geographical_location == "Nashik"] + 100L
    set.seed(1)
    res <- getPermanova(
        no_pairs, counts ~ Geographical_location,
        pairwise = TRUE, pair.by = "id"
    )

    expect_equal(res$n, 0L)
    expect_true(is.na(res$p))
    expect_true(is.na(res$R2))
})

test_that("getPermanova fails with unknown pair.by", {
    expect_error(
        getPermanova(
            tse, counts ~ Geographical_location,
            pair.by = "nonexistent"
        ),
        "'pair.by' must be a column in colData"
    )
})
