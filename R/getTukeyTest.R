#' @title Perform Tukey's HSD post-hoc test
#'
#' @description
#' Performs Tukey's honest significant difference test to compare all pairs of
#' groups after ANOVA.
#'
#' @param x A \code{SummarizedExperiment} object.
#' @param formula A formula where the LHS specifies the variable to test
#'   (assay name, colData, or rowData variable) and the RHS specifies the
#'   grouping variable, e.g., \code{counts ~ Group}.
#' @param ... Additional arguments passed to \code{tukey_hsd}.
#'
#' @return A \code{data.frame} with test results.
#'
#' @examples
#' data(peerj13075, package = "mia")
#' tse <- peerj13075
#' tse <- mia::agglomerateByRank(tse, "phylum")
#' res <- getTukeyTest(tse, counts ~ Geographical_location)
#'
#' @seealso \code{\link{getAnova}}
#'
#' @name getTukeyTest
#' @usage getTukeyTest(x, formula, ...)
#' @importFrom rstatix tukey_hsd
S7::method(getTukeyTest, methods::getClass("SummarizedExperiment")) <- function(x, formula, ...) {
    if (length(all.vars(formula[[3]])) != 1L) {
        stop("Formula RHS must specify exactly one grouping variable.",
            call. = FALSE
        )
    }
    df <- .get_long_data(x, formula)
    res <- .calculate_rstatix(
        df = df, formula = formula,
        FUN = tukey_hsd, ...
    )
    return(res)
}
