#' @title Perform chi-square test
#'
#' @description
#' Performs chi-square test to compare the prevalence (presence or absence) of
#' features between groups.
#'
#' @details
#' A feature is present in a sample if its value is higher than
#' \code{detection}. The test is performed separately for each feature using the
#' table of groups and presence. Features that are present in all samples or
#' absent in all samples are skipped. P-values are adjusted for the number of
#' features and added to column \code{p.adj}. The chi-square approximation can
#' be inaccurate if there are few samples; use \code{\link{getFisherTest}} then.
#'
#' @param x A \code{SummarizedExperiment} object.
#' @param formula A formula where the LHS specifies the variable to test
#'   (assay name, colData, or rowData variable) and the RHS specifies the
#'   grouping variable, e.g., \code{counts ~ Group}.
#' @param detection \code{Numeric scalar}. Values above this threshold are
#'   considered present. (Default: \code{0})
#' @param p.adjust.method \code{Character scalar}. Method passed to
#'   \code{p.adjust} for multiple testing correction. (Default: \code{"BH"})
#' @param ... Additional arguments passed to \code{chisq_test}.
#'
#' @return A \code{data.frame} with test results.
#'
#' @examples
#' data(peerj13075, package = "mia")
#' tse <- peerj13075
#' tse <- mia::agglomerateByRank(tse, "phylum")
#' res <- getChisqTest(tse, counts ~ Geographical_location)
#'
#' @seealso \code{\link{getFisherTest}}
#'
#' @name getChisqTest
#' @usage getChisqTest(x, formula, detection = 0, p.adjust.method = "BH", ...)
#' @importFrom rstatix chisq_test
S7::method(getChisqTest, methods::getClass("SummarizedExperiment")) <- function(x, formula, detection = 0, p.adjust.method = "BH", ...) {
    .calculate_contingency_test(
        x, formula, detection, p.adjust.method,
        FUN = chisq_test, ...
    )
}
