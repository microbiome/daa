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
#' If \code{adjust.by} is given, the effect of the covariates is removed
#' first. For Spearman correlation, both variables are ranked within each
#' feature before this, so the result is the partial Spearman correlation, i.e.,
#' the Pearson correlation of the ranks after adjustment. Both variables are
#' regressed on the covariates, and the correlation is calculated between the
#' residuals. A linear model is used, or a linear mixed model if
#' \code{adjust.by} is a formula with random effects, e.g.,
#' \code{~ Gender + (1 | Subject)}. Then the residuals are what is left after
#' removing both the fixed and random effects, which is useful for repeated
#' measurements. The p-values are from \code{cor_test} on the residuals, so they
#' do not account for the degrees of freedom used by the covariates and are
#' slightly optimistic. Kendall correlation is not supported with
#' \code{adjust.by}.
#'
#' @param x A \code{SummarizedExperiment} object.
#' @param formula A formula where the LHS specifies the variable to test
#'   (assay name, colData, or rowData variable) and the RHS specifies the
#'   numeric variable to correlate with, e.g., \code{counts ~ shannon}.
#' @param method \code{Character scalar}. Correlation coefficient,
#'   \code{"spearman"}, \code{"pearson"} or \code{"kendall"}.
#'   (Default: \code{"spearman"})
#' @param adjust.by \code{Character vector}, \code{formula} or \code{NULL}.
#'   Names of \code{colData} variables whose effect is removed before
#'   calculating the correlation. A formula without the LHS, e.g.,
#'   \code{~ Gender + (1 | Subject)}, can include random effects.
#'   (Default: \code{NULL})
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
#' @name getCorrelationTest
#' @usage getCorrelationTest(x, formula, method = c("spearman", "pearson", "kendall"), adjust.by = NULL, p.adjust.method = "BH", ...)
S7::method(getCorrelationTest, methods::getClass("SummarizedExperiment")) <- function(x, formula, method = c("spearman", "pearson", "kendall"),
                                                                                      adjust.by = NULL, p.adjust.method = "BH", ...) {
    if (length(all.vars(formula[[3]])) != 1L) {
        stop("Formula RHS must specify exactly one numeric variable.",
            call. = FALSE
        )
    }
    method <- match.arg(method)
    if (!is.null(adjust.by)) {
        if (method == "kendall") {
            stop("Kendall correlation is not supported with 'adjust.by'.",
                call. = FALSE
            )
        }
        res <- .get_adjusted_correlation(
            x, formula, method, adjust.by, p.adjust.method, ...
        )
    } else {
        res <- .get_unadjusted_correlation(
            x, formula, method, p.adjust.method, ...
        )
    }
    return(res)
}

#' Calculate correlation without adjusting for covariates
#'
#' The data are fetched in long format, and the correlation is calculated for
#' all features with \code{cor_test}.
#'
#' @keywords internal
#' @noRd
#' @importFrom rstatix cor_test adjust_pvalue
#' @importFrom rlang .data
#' @importFrom dplyr group_by filter n
#' @importFrom stats var complete.cases
.get_unadjusted_correlation <- function(x, formula, method, p.adjust.method, ...) {
    lhs <- .get_lhs(formula)
    rhs <- .get_rhs(formula)
    df <- .get_long_data(x, formula)
    if (!is.numeric(df[[rhs]])) {
        stop("The independent variable must be numeric.", call. = FALSE)
    }
    # Only samples with values for both variables can be used
    df <- df[complete.cases(df[, c(lhs, rhs)]), , drop = FALSE]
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

#' Calculate correlation after adjusting for covariates
#'
#' The data are fetched in wide format, and the correlation is calculated per
#' feature with \code{.run_adjusted_correlation}.
#'
#' @keywords internal
#' @noRd
#' @importFrom rstatix adjust_pvalue
#' @importFrom stats reformulate
#' @importFrom SummarizedExperiment colData
.get_adjusted_correlation <- function(x, formula, method, adjust.by, p.adjust.method, ...) {
    # Covariates are given as names or as a formula, e.g., ~ Gender + (1 | ID)
    adjust_formula <- if (inherits(adjust.by, "formula")) {
        adjust.by
    } else {
        reformulate(adjust.by)
    }
    adjust_variables <- all.vars(adjust_formula)
    if (!all(adjust_variables %in% colnames(colData(x)))) {
        stop("Covariate(s) not found in colData(x): ",
            paste0("'", setdiff(adjust_variables, colnames(colData(x))),
                "'",
                collapse = ", "
            ),
            call. = FALSE
        )
    }
    # Covariates are sample variables, fetched in the same way as pair.by
    data_list <- .get_wide_data(x, formula, adjust_variables)
    if (!is.numeric(data_list[["sample_metadata"]][[.get_rhs(formula)]])) {
        stop("The independent variable must be numeric.", call. = FALSE)
    }
    res <- .train_model_per_feature(
        formula = formula,
        mat = data_list[["matrix"]],
        metadata = data_list[["sample_metadata"]],
        FUN = .run_adjusted_correlation,
        p_adjust_method = NULL,
        method = method,
        adjust_formula = adjust_formula,
        ...
    ) |> as.data.frame()
    # Correct for the number of features
    res <- adjust_pvalue(res, p.col = "p", method = p.adjust.method)
    return(res)
}

#' Calculate correlation of one feature after adjusting for covariates
#'
#' @param abundance A numeric vector with a value for each sample.
#' @param metadata A \code{data.frame} of sample variables with the numeric
#'   variable and the covariates.
#' @param formula The formula, e.g., \code{counts ~ score}.
#' @param method \code{"spearman"} or \code{"pearson"}.
#' @param adjust_formula Formula of the covariates, with or without random
#'   effects.
#' @param ... Additional arguments passed to \code{cor_test}.
#'
#' @return A \code{data.frame} with the correlation, or \code{NULL} if it
#'   cannot be calculated.
#'
#' @keywords internal
#' @noRd
#' @importFrom rstatix cor_test
#' @importFrom stats lm residuals update var complete.cases as.formula
#' @importFrom reformulas findbars
#' @importFrom lmerTest lmer
.run_adjusted_correlation <- function(abundance, metadata, formula, method, adjust_formula, ...) {
    lhs <- .get_lhs(formula)
    rhs <- .get_rhs(formula)
    # The tested variable (.y) and the numeric variable (.x) have fixed names
    # so that they cannot clash with the names of the covariates
    df <- cbind.data.frame(metadata, .y = abundance)
    df[[".x"]] <- df[[rhs]]
    # Only samples with values for all variables can be used
    df <- df[complete.cases(df[, c(".y", ".x", all.vars(adjust_formula))]), ,
        drop = FALSE
    ]
    if (nrow(df) < 3L) {
        return(NULL)
    }
    # Partial Spearman correlation is the Pearson correlation of the ranks
    if (method == "spearman") {
        df[[".y"]] <- rank(df[[".y"]])
        df[[".x"]] <- rank(df[[".x"]])
    }
    # Random effects, e.g., (1 | Subject), require a mixed model
    fit_function <- if (is.null(findbars(adjust_formula))) lm else lmer
    # Replace both variables by their residuals, i.e., remove the covariates
    for (variable in c(".y", ".x")) {
        df[[variable]] <- fit_function(
            update(adjust_formula, as.formula(paste(variable, "~ ."))),
            data = df
        ) |>
            residuals() |>
            unname()
    }
    # The correlation cannot be calculated without variance
    if (var(df[[".y"]]) == 0 || var(df[[".x"]]) == 0) {
        return(NULL)
    }
    # Ranks were already taken, so Pearson is used for Spearman as well
    res <- cor_test(df, vars = ".y", vars2 = ".x", method = "pearson", ...)
    res[["var1"]] <- lhs
    res[["var2"]] <- rhs
    return(res)
}
