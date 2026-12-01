#' @title Perform Wilcoxon rank-sum test
#'
#' @description
#' Performs Wilcoxon rank-sum test (Mann-Whitney U) to compare values between
#' two groups.
#'
#' @details
#' Without \code{pair.by}, the unpaired Wilcoxon rank-sum test is used. With
#' \code{pair.by}, samples are matched and the paired signed-rank test is
#' used. If there are more than two groups, all pairs are compared.
#'
#' The test does not calculate an effect size. Use
#' \code{\link{getEffectSize}} as a separate step.
#'
#' @param x A \code{SummarizedExperiment} object.
#' @param formula A formula where the LHS specifies the variable to test
#'   (assay name, colData, or rowData variable) and the RHS specifies the
#'   grouping variable, e.g., \code{counts ~ Group}.
#' @param pair.by \code{Character scalar} or \code{NULL}. Column for pairing
#'   samples in paired tests. (Default: \code{NULL})
#' @param ... Additional arguments passed to \code{wilcox_test}.
#'
#' @return A \code{data.frame} with test results.
#'
#' @examples
#' data(peerj13075, package = "mia")
#' tse <- peerj13075
#' tse <- mia::agglomerateByRank(tse, "phylum")
#' res <- getWilcoxonTest(tse, counts ~ Geographical_location)
#'
#' @name getWilcoxonTest
#' @usage getWilcoxonTest(x, formula, pair.by = NULL, ...)
#' @importFrom rstatix wilcox_test
S7::method(getWilcoxonTest, methods::getClass("SummarizedExperiment")) <- function(x, formula, pair.by = NULL, ...) {
    if (length(all.vars(formula[[3]])) != 1L) {
        stop("Formula RHS must specify exactly one grouping variable.",
            call. = FALSE
        )
    }
    df <- .get_long_data(x, formula, pair.by)
    res <- .calculate_rstatix(
        df = df, formula = formula,
        pair.by = pair.by, FUN = wilcox_test, ...
    )
    return(res)
}
