#' @title Perform Kruskal-Wallis test
#'
#' @description
#' Performs Kruskal-Wallis test to compare values between two or more groups.
#'
#' @param x A \code{SummarizedExperiment} object.
#' @param formula A formula where the LHS specifies the variable to test
#'   (assay name, colData, or rowData variable) and the RHS specifies the
#'   grouping variable, e.g., \code{counts ~ Group}.
#' @param ... Additional arguments passed to \code{kruskal_test}.
#'
#' @return A \code{data.frame} with test results.
#'
#' @examples
#' data(peerj13075, package = "mia")
#' tse <- peerj13075
#' tse <- mia::agglomerateByRank(tse, "phylum")
#' res <- getKruskal(tse, counts ~ Geographical_location)
#'
#' @name getKruskal
#' @usage getKruskal(x, formula, ...)
#' @importFrom rstatix kruskal_test
S7::method(getKruskal, methods::getClass("SummarizedExperiment")) <- function(x, formula, ...) {
    if (length(all.vars(formula[[3]])) != 1L) {
        stop("Formula RHS must specify exactly one grouping variable.",
            call. = FALSE
        )
    }
    df <- .get_long_data(x, formula)
    res <- .calculate_rstatix(
        df = df, formula = formula,
        FUN = kruskal_test, ...
    )
    return(res)
}
