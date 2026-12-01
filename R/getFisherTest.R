#' @title Perform Fisher's exact test
#'
#' @description
#' Performs Fisher's exact test to compare the prevalence (presence or absence)
#' of features between groups.
#'
#' @details
#' A feature is present in a sample if its value is higher than
#' \code{detection}. The test is performed separately for each feature using the
#' table of groups and presence. Features that are present in all samples or
#' absent in all samples are skipped. P-values are adjusted for the number of
#' features and added to column \code{p.adj}.
#'
#' @param x A \code{SummarizedExperiment} object.
#' @param formula A formula where the LHS specifies the variable to test
#'   (assay name, colData, or rowData variable) and the RHS specifies the
#'   grouping variable, e.g., \code{counts ~ Group}.
#' @param detection \code{Numeric scalar}. Values above this threshold are
#'   considered present. (Default: \code{0})
#' @param p.adjust.method \code{Character scalar}. Method passed to
#'   \code{p.adjust} for multiple testing correction. (Default: \code{"BH"})
#' @param ... Additional arguments passed to \code{fisher_test}.
#'
#' @return A \code{data.frame} with test results.
#'
#' @examples
#' data(peerj13075, package = "mia")
#' tse <- peerj13075
#' tse <- mia::agglomerateByRank(tse, "phylum")
#' res <- getFisherTest(tse, counts ~ Geographical_location)
#'
#' @seealso \code{\link{getChisqTest}}
#'
#' @name getFisherTest
#' @usage getFisherTest(x, formula, detection = 0, p.adjust.method = "BH", ...)
#' @importFrom rstatix fisher_test
S7::method(getFisherTest, methods::getClass("SummarizedExperiment")) <- function(x, formula, detection = 0, p.adjust.method = "BH", ...) {
    .calculate_contingency_test(
        x, formula, detection, p.adjust.method,
        FUN = fisher_test, ...
    )
}
