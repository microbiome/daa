#' @title Perform correlation test
#'
#' @description
#' Performs correlation test to assess the association between values and a
#' numeric variable.
#'
#' @details
#' The test is performed separately for each feature with
#' \code{\link[rstatix:cor_test]{rstatix::cor_test}}. Only samples with values
#' for both variables (and covariates) are used. Features are tested only if
#' at least three samples remain and both variables vary. P-values are adjusted
#' for the number of features and added to column \code{p.adj}.
#'
#' If \code{adjust.by} is given, the effect of the covariates is removed first:
#' both variables are regressed on the covariates with a linear model, and the
#' correlation is calculated between the residuals. The p-values are from
#' \code{cor_test} on the residuals, so they do not account for the degrees of
#' freedom used by the covariates and are slightly optimistic.
#'
#' @param tse A \code{SummarizedExperiment} object.
#' @param formula A formula where the LHS specifies the variable to test
#'   (assay name, colData, or rowData variable) and the RHS specifies the
#'   numeric variable to correlate with, e.g., \code{counts ~ shannon}.
#' @param method \code{Character scalar}. Correlation coefficient,
#'   \code{"spearman"}, \code{"pearson"} or \code{"kendall"}.
#'   (Default: \code{"spearman"})
#' @param adjust.by \code{Character vector} or \code{NULL}. Names of
#'   \code{colData} variables whose effect is removed before calculating the
#'   correlation. (Default: \code{NULL})
#' @param p.adjust.method \code{Character scalar}. Method passed to
#'   \code{p.adjust} for multiple testing correction. (Default: \code{"BH"})
#' @param ... Additional arguments passed to \code{cor_test}.
#'
#' @return A \code{data.frame} with test results.
#'
#' @examples
#' data(peerj13075, package = "mia")
#' tse <- peerj13075
#' tse <- mia::agglomerateByRank(tse, "phylum")
#' tse <- mia::addAlpha(tse, index = "shannon")
#' res <- getCorrelationTest(tse, counts ~ shannon)
#'
#' # Correlation after removing the effect of covariates
#' res <- getCorrelationTest(tse, counts ~ shannon, adjust.by = "Gender")
#'
#' @importFrom rstatix cor_test adjust_pvalue
#' @importFrom rlang .data
#' @importFrom dplyr group_by filter ungroup n
#' @importFrom stats var
#' @export
getCorrelationTest <- function(tse, formula, method = c("spearman", "pearson", "kendall"),
                               adjust.by = NULL, p.adjust.method = "BH", ...) {
    if (length(all.vars(formula[[3]])) != 1L) {
        stop("Formula RHS must specify exactly one numeric variable.",
            call. = FALSE
        )
    }
    method <- match.arg(method)
    lhs <- .get_lhs(formula)
    rhs <- .get_rhs(formula)
    # Covariates are fetched in the same way as pairing variables
    df <- .get_long_data(tse, formula, adjust.by)
    if (!is.numeric(df[[rhs]])) {
        stop("The independent variable must be numeric.", call. = FALSE)
    }
    # Only samples with values for all variables can be used
    df <- df[stats::complete.cases(df[, c(lhs, rhs, adjust.by)]), ,
        drop = FALSE
    ]
    # Remove the effect of covariates from both variables
    if (!is.null(adjust.by)) {
        df <- .adjust_for_covariates(df, lhs, rhs, adjust.by)
    }
    # Feature filtering: there must be enough samples and variance in both
    # variables, otherwise the correlation cannot be calculated
    df <- df |>
        group_by(.data[["rownames"]]) |>
        filter(
            n() >= 3L,
            var(.data[[lhs]]) > 0,
            var(.data[[rhs]]) > 0
        )
    res <- cor_test(df, vars = lhs, vars2 = rhs, method = method, ...) |>
        adjust_pvalue(method = p.adjust.method)
    return(res)
}

#' Replace values by residuals after regressing out covariates
#'
#' Within each feature, both the tested variable and the numeric variable are
#' regressed on the covariates with a linear model.
#'
#' @keywords internal
#' @noRd
#' @importFrom stats lm.fit model.matrix reformulate
.adjust_for_covariates <- function(df, lhs, rhs, adjust.by) {
    df <- lapply(split(df, df[["rownames"]]), function(feature_data) {
        design_matrix <- model.matrix(reformulate(adjust.by), feature_data)
        for (variable in c(lhs, rhs)) {
            fit <- lm.fit(design_matrix, feature_data[[variable]])
            feature_data[[variable]] <- fit[["residuals"]]
        }
        feature_data
    })
    df <- do.call(rbind, df)
    rownames(df) <- NULL
    return(df)
}
