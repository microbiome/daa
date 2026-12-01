#' @title Perform Dunn's post-hoc test
#'
#' @description
#' Performs Dunn's test to compare all pairs of groups after Kruskal-Wallis
#' test.
#'
#' @param tse A \code{SummarizedExperiment} object.
#' @param formula A formula where the LHS specifies the variable to test
#'   (assay name, colData, or rowData variable) and the RHS specifies the
#'   grouping variable, e.g., \code{counts ~ Group}.
#' @param ... Additional arguments passed to \code{dunn_test}.
#'
#' @return A \code{data.frame} with test results.
#'
#' @examples
#' data(peerj13075, package = "mia")
#' tse <- peerj13075
#' tse <- mia::agglomerateByRank(tse, "phylum")
#' res <- getDunnTest(tse, counts ~ Geographical_location)
#'
#' @seealso \code{\link{getKruskal}}
#'
#' @importFrom rstatix dunn_test
#' @export
getDunnTest <- function(tse, formula, ...) {
    if (length(all.vars(formula[[3]])) != 1L) {
        stop("Formula RHS must specify exactly one grouping variable.",
            call. = FALSE
        )
    }
    df <- .get_long_data(tse, formula)
    res <- .calculate_rstatix(
        df = df, formula = formula,
        FUN = dunn_test, ...
    )
    return(res)
}
