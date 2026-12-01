#' @title Perform Shapiro-Wilk test on residuals
#'
#' @description
#' Performs Shapiro-Wilk test to check whether the residuals of a model are
#' normally distributed.
#'
#' @details
#' The normality assumption concerns the residuals, not the values. For each
#' feature, a model is fitted as in \code{\link{getLm}}, and its residuals are tested. By default, a linear
#' model \code{variable ~ group} is fitted, and the residuals are the
#' differences from the group means. The formula can have several variables and,
#' as in \code{getLm}, random effects, e.g., \code{counts ~ Group + (1 | Subject)},
#' which fits a linear mixed model.
#'
#' Features are tested only if they have at least three values and the
#' residuals vary. Features where the model cannot be fitted are skipped with a
#' warning. P-values are adjusted for the number of features and added to column
#' \code{p.adj}.
#'
#' @param x A \code{SummarizedExperiment} object.
#' @param formula A formula where the LHS specifies the variable to test
#'   (assay name or colData variable) and the RHS specifies variables from
#'   \code{colData(tse)}, e.g., \code{counts ~ Group}. Random effects are
#'   given as in \code{lme4}.
#' @param p.adjust.method \code{Character scalar}. Method passed to
#'   \code{p.adjust} for multiple testing correction. (Default: \code{"BH"})
#'
#' @return A \code{data.frame} with test results.
#'
#' @examples
#' data(peerj13075, package = "mia")
#' tse <- peerj13075
#' tse <- mia::agglomerateByRank(tse, "phylum")
#' res <- getShapiroTest(tse, counts ~ Geographical_location)
#'
#' # Mixed model for subjects measured at several timepoints
#' data(Kumaraswamy2024, package = "miaTime")
#' tse <- Kumaraswamy2024[1:10, ]
#' tse$timepoint <- factor(tse$timepoint)
#' res <- getShapiroTest(tse, signal ~ timepoint + (1 | subject))
#'
#' @seealso \code{\link{getLeveneTest}}, \code{\link{getLm}}
#'
#' @name getShapiroTest
#' @usage getShapiroTest(x, formula, p.adjust.method = "BH")
#' @importFrom rstatix shapiro_test adjust_pvalue
#' @importFrom stats lm residuals var update complete.cases
#' @importFrom lmerTest lmer
#' @importFrom reformulas findbars
S7::method(getShapiroTest, methods::getClass("SummarizedExperiment")) <- function(x, formula, p.adjust.method = "BH") {
    data_list <- .get_wide_data(x, formula)
    res <- .train_model_per_feature(
        formula = formula,
        mat = data_list[["matrix"]],
        metadata = data_list[["sample_metadata"]],
        FUN = .run_shapiro,
        p_adjust_method = NULL
    ) |> as.data.frame()
    res[["p.adj"]] <- p.adjust(res[["p"]], method = p.adjust.method)
    return(res)
}

#' Test the residuals of the model of a feature
#'
#' @return A \code{data.frame} or \code{NULL} if the feature cannot be tested.
#'
#' @keywords internal
#' @noRd
#' @importFrom stats p.adjust
.run_shapiro <- function(abundance, metadata, formula) {
    data_model <- cbind.data.frame(metadata, abundance = abundance)
    data_model <- data_model[complete.cases(data_model), , drop = FALSE]
    model_formula <- update(formula, abundance ~ .)

    # Random effects, e.g., (1 | Subject), require a mixed model
    FUN <- if (is.null(findbars(formula))) lm else lmer
    res <- FUN(model_formula, data = data_model) |> residuals()

    # Test needs at least three values that are not all the same
    if (length(res) < 3L || isTRUE(var(res) == 0)) {
        return(NULL)
    }
    shapiro_test(data.frame(residual = unname(res)), vars = "residual")
}
