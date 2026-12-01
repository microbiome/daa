#' @title Perform test for homogeneity of multivariate dispersions
#'
#' @description
#' Performs PERMDISP to test whether the dispersion (variability) of the
#' composition differs between groups.
#'
#' @details
#' PERMANOVA (\code{\link{getPermanova}}) is also sensitive to differences in
#' dispersion between groups, so PERMDISP is a useful companion test. A
#' distance matrix between samples is calculated from the assay with
#' \code{\link[vegan:vegdist]{vegan::vegdist}}, distances to the group centroids
#' are calculated with
#' \code{\link[vegan:betadisper]{vegan::betadisper}}, and the groups are
#' compared with a permutation test. The p-value is based on permutations, so
#' set a seed for reproducible results.
#'
#' @param x A \code{SummarizedExperiment} object.
#' @param formula A formula where the LHS specifies the assay name and the RHS
#'   specifies the grouping variable from \code{colData}, e.g.,
#'   \code{counts ~ Group}.
#' @param method \code{Character scalar}. Dissimilarity index passed to
#'   \code{vegdist}. (Default: \code{"bray"})
#' @param permutations \code{Integer scalar}. Number of permutations.
#'   (Default: \code{999})
#' @param ... Additional arguments passed to \code{permutest}.
#'
#' @return A \code{data.frame} with columns \code{n}, \code{Df}, \code{F} and
#'   \code{p}.
#'
#' @examples
#' data(peerj13075, package = "mia")
#' tse <- peerj13075
#' tse <- mia::agglomerateByRank(tse, "phylum")
#' set.seed(1)
#' res <- getPermdisp(tse, counts ~ Geographical_location)
#'
#' @seealso \code{\link[vegan:betadisper]{vegan::betadisper}}
#'
#' @name getPermdisp
#' @usage getPermdisp(x, formula, method = "bray", permutations = 999L, ...)
S7::method(getPermdisp, methods::getClass("SummarizedExperiment")) <- function(x, formula, method = "bray", permutations = 999L, ...) {
    if (length(all.vars(formula[[3]])) != 1L) {
        stop("Formula RHS must specify exactly one grouping variable.",
            call. = FALSE
        )
    }
    group_column <- .get_rhs(formula)
    # Samples (rows) with a group, and their groups
    samples <- .get_permdisp_samples(x, formula, group_column)
    # Distances to group centroids and a permutation test for the difference
    .calculate_permdisp(
        samples[["abundance"]], samples[["groups"]], method, permutations, ...
    )
}

#' Get samples and groups for PERMDISP
#'
#' Samples without a group cannot be used.
#'
#' @return A list with the abundance matrix (samples as rows, as required by
#'   vegdist) and the groups of the samples.
#'
#' @keywords internal
#' @noRd
.get_permdisp_samples <- function(x, formula, group_column) {
    data_list <- .get_wide_data(x, formula)
    abundance <- data_list[["matrix"]] |> t()
    sample_data <- data_list[["sample_metadata"]]
    has_values <- stats::complete.cases(sample_data)
    sample_data <- sample_data[has_values, , drop = FALSE]
    # Check that there are at least two groups
    .get_group_names(sample_data, group_column)
    list(
        abundance = abundance[has_values, , drop = FALSE],
        groups = sample_data[[group_column]]
    )
}

#' Run PERMDISP
#'
#' @return A one-row \code{data.frame}.
#'
#' @keywords internal
#' @noRd
#' @importFrom vegan vegdist betadisper permutest
.calculate_permdisp <- function(abundance, groups, method, permutations, ...) {
    fit <- vegdist(abundance, method) |> betadisper(groups)
    test <- permutest(fit, permutations = permutations, ...)[["tab"]]
    # The first row of the table is the grouping variable
    data.frame(
        n = length(groups), Df = test[["Df"]][[1L]], F = test[["F"]][[1L]],
        p = test[["Pr(>F)"]][[1L]]
    )
}
