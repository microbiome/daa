#' @title Fit linear model per feature
#'
#' @description
#' Fits a linear model per feature using wide-format data and sample metadata.
#' Random effects can be added to the formula to fit a linear mixed model, e.g.,
#' for repeated measurements from the same subject.
#'
#' @details
#' If the formula has random effects, as in \code{lme4}, e.g.,
#' \code{rclr ~ Group + (1 | Subject)}, a linear mixed model is fitted with
#' \code{lmerTest::lmer}, which provides p-values for the fixed effects.
#' Otherwise, a linear model is fitted with \code{lm}.
#'
#' @param x A \code{SummarizedExperiment} object.
#' @param formula A formula where the LHS specifies the assay or colData
#'   variable and the RHS specifies variables from \code{colData(tse)},
#'   e.g., \code{rclr ~ Group}. Random effects are given as in \code{lme4},
#'   e.g., \code{rclr ~ Group + (1 | Subject)}.
#' @param p_adjust_method \code{Character scalar} or \code{NULL}. Method passed
#'   to \code{p.adjust} for multiple testing correction. If \code{NULL}, no
#'   adjusted p-values are added. (Default: \code{"BH"})
#' @param ... Additional arguments (reserved for future use).
#'
#' @return A \code{data.frame} with per-feature model coefficients, p-values,
#'   and optionally adjusted p-values in column \code{q_value}.
#'
#' @examples
#' data(peerj13075, package = "mia")
#' tse <- peerj13075
#' tse <- mia::agglomerateByRank(tse, "phylum")
#' tse <- mia::transformAssay(tse, method = "rclr")
#' res <- getLm(tse, rclr ~ Geographical_location)
#'
#' # Mixed model for subjects measured at several timepoints
#' data(Kumaraswamy2024, package = "miaTime")
#' tse <- Kumaraswamy2024[1:10, ]
#' tse$timepoint <- factor(tse$timepoint)
#' tse <- mia::transformAssay(tse, assay.type = "signal", method = "rclr")
#' res <- getLm(tse, rclr ~ timepoint + (1 | subject))
#'
#' @name getLm
#' @usage getLm(x, formula, p_adjust_method = "BH", ...)
#' @importFrom broom tidy
#' @importFrom stats lm
#' @importFrom reformulas findbars
S7::method(getLm, methods::getClass("SummarizedExperiment")) <- function(x, formula, p_adjust_method = "BH", ...) {
    data_list <- .get_wide_data(x, formula)
    # Random effects, e.g., (1 | Subject), require a mixed model
    FUN <- if (is.null(findbars(formula))) .run_lm else .run_lmm
    res <- .train_model_per_feature(
        formula = formula,
        mat = data_list[["matrix"]],
        metadata = data_list[["sample_metadata"]],
        FUN = FUN,
        p_adjust_method = p_adjust_method
    )
    return(res)
}

#' @keywords internal
#' @noRd
.run_lm <- function(abundance, metadata, formula) {
    mm <- .create_design_matrix(formula, metadata)
    mm <- cbind.data.frame(mm, abundance = abundance)

    fit <- lm(abundance ~ ., data = mm)
    res <- tidy(fit)

    res <- res[res$term != "(Intercept)", c("term", "estimate", "p.value"),
        drop = FALSE
    ]
    colnames(res) <- c("variable", "estimate", "p_value")
    rownames(res) <- NULL
    return(res)
}

#' @keywords internal
#' @noRd
#' @importFrom lmerTest lmer
#' @importFrom stats update
.run_lmm <- function(abundance, metadata, formula) {
    data_model <- cbind.data.frame(metadata, abundance = abundance)
    # The LHS is the abundance of the feature
    fit <- lmer(update(formula, abundance ~ .), data = data_model)
    res <- summary(fit)[["coefficients"]] |> as.data.frame()

    res <- data.frame(
        variable = rownames(res),
        estimate = res[["Estimate"]],
        p_value = res[["Pr(>|t|)"]]
    )
    res <- res[res$variable != "(Intercept)", , drop = FALSE]
    rownames(res) <- NULL
    return(res)
}
