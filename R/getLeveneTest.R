#' @title Perform Levene's test
#'
#' @description
#' Performs Levene's test to check whether the variances are equal between
#' groups.
#'
#' @param x A \code{SummarizedExperiment} object.
#' @param formula A formula where the LHS specifies the variable to test
#'   (assay name, colData, or rowData variable) and the RHS specifies the
#'   grouping variable, e.g., \code{counts ~ Group}.
#' @param ... Additional arguments passed to \code{levene_test}.
#'
#' @return A \code{data.frame} with test results.
#'
#' @examples
#' data(peerj13075, package = "mia")
#' tse <- peerj13075
#' tse <- mia::agglomerateByRank(tse, "phylum")
#' res <- getLeveneTest(tse, counts ~ Geographical_location)
#'
#' @name getLeveneTest
#' @usage getLeveneTest(x, formula, ...)
#' @importFrom rstatix levene_test
S7::method(getLeveneTest, methods::getClass("SummarizedExperiment")) <- function(x, formula, ...) {
    if (length(all.vars(formula[[3]])) != 1L) {
        stop("Formula RHS must specify exactly one grouping variable.",
            call. = FALSE
        )
    }
    df <- .get_long_data(x, formula)
    # Levene's test requires a factor
    df[[.get_rhs(formula)]] <- factor(df[[.get_rhs(formula)]])
    res <- .calculate_rstatix(
        df = df, formula = formula,
        FUN = levene_test, ...
    )
    return(res)
}
