#' @title Perform Wilcoxon rank-sum test
#'
#' @description
#' Performs Wilcoxon rank-sum test (Mann-Whitney U) to compare values between
#' two groups. An effect size is added to the results.
#'
#' @details
#' Without \code{pair.by}, the unpaired Wilcoxon rank-sum test is used. With
#' \code{pair.by}, samples are matched and the paired signed-rank test is
#' used. If there are more than two groups, all pairs are compared.
#'
#' The effect size from \code{\link{getEffectSize}} is added to the results.
#' Paired Cliff's delta is not supported.
#'
#' @param tse A \code{SummarizedExperiment} object.
#' @param formula A formula where the LHS specifies the variable to test
#'   (assay name, colData, or rowData variable) and the RHS specifies the
#'   grouping variable, e.g., \code{counts ~ Group}.
#' @param pair.by \code{Character scalar} or \code{NULL}. Column for pairing
#'   samples in paired tests. (Default: \code{NULL})
#' @param effect.size \code{Character scalar}. Effect size from
#'   \code{\link{getEffectSize}} added to the results, \code{"cliff"} or
#'   \code{"cohen"}. Paired Cliff's delta is not supported. (Default:
#'   \code{"cliff"})
#' @param ... Additional arguments passed to \code{wilcox_test}.
#'
#' @return A \code{data.frame} with test results and effect size.
#'
#' @examples
#' data(peerj13075, package = "mia")
#' tse <- peerj13075
#' tse <- mia::agglomerateByRank(tse, "phylum")
#' res <- getWilcoxonTest(tse, counts ~ Geographical_location)
#'
#' # Use Cohen's d instead of Cliff's delta
#' res <- getWilcoxonTest(
#'     tse, counts ~ Geographical_location,
#'     effect.size = "cohen"
#' )
#'
#' @importFrom rstatix wilcox_test
#' @importFrom dplyr left_join
#' @export
getWilcoxonTest <- function(
        tse, formula, pair.by = NULL, effect.size = c("cliff", "cohen"), ...) {
    effect.size <- match.arg(effect.size)
    if (length(all.vars(formula[[3]])) != 1L) {
        stop("Formula RHS must specify exactly one grouping variable.",
            call. = FALSE
        )
    }
    df <- .get_long_data(tse, formula, pair.by)
    res <- .calculate_rstatix(
        df = df, formula = formula,
        pair.by = pair.by, FUN = wilcox_test, ...
    )
    if (!is.null(pair.by) && effect.size == "cliff") {
        warning("Paired Cliff's delta is not supported; effect size was ",
            "not calculated. Use effect.size = 'cohen' for paired data.",
            call. = FALSE
        )
        return(res)
    }
    es <- .calculate_effect_size(df, formula, effect.size, pair.by)
    res <- left_join(res, es, by = c("rownames", "group1", "group2"))
    return(res)
}
