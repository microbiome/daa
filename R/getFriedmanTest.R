#' @title Perform Friedman test
#'
#' @description
#' Performs Friedman test to compare values between two or more paired groups,
#' e.g., repeated measurements from the same subjects.
#'
#' @details
#' The test is performed separately for each feature. Only pairing IDs present
#' in all groups of the feature are used.
#'
#' @param x A \code{SummarizedExperiment} object.
#' @param formula A formula where the LHS specifies the variable to test
#'   (assay name, colData, or rowData variable) and the RHS specifies the
#'   grouping variable, e.g., \code{counts ~ Time}.
#' @param pair.by \code{Character scalar}. Column for pairing samples.
#' @param ... Additional arguments passed to \code{friedman_test}.
#'
#' @return A \code{data.frame} with test results.
#'
#' @examples
#' # Subjects measured at three timepoints
#' data(Kumaraswamy2024, package = "miaTime")
#' tse <- Kumaraswamy2024
#' tse$timepoint <- factor(tse$timepoint)
#' res <- getFriedmanTest(tse, signal ~ timepoint, pair.by = "subject")
#'
#' @name getFriedmanTest
#' @usage getFriedmanTest(x, formula, pair.by, ...)
S7::method(getFriedmanTest, methods::getClass("SummarizedExperiment")) <- function(x, formula, pair.by, ...) {
    if (length(all.vars(formula[[3]])) != 1L) {
        stop("Formula RHS must specify exactly one grouping variable.",
            call. = FALSE
        )
    }
    lhs <- .get_lhs(formula)
    rhs <- .get_rhs(formula)
    df <- .get_long_data(x, formula, pair.by) |>
        .get_complete_blocks(lhs, rhs, pair.by)
    .calculate_friedman(df, lhs, rhs, pair.by, ...)
}

#' Keep only complete blocks
#'
#' Friedman test needs complete blocks, i.e., each pairing ID must be present
#' in all groups of the feature.
#'
#' @return Long-format data grouped by feature.
#'
#' @keywords internal
#' @noRd
#' @importFrom rlang .data
#' @importFrom dplyr group_by filter mutate n_distinct
.get_complete_blocks <- function(df, lhs, rhs, pair.by) {
    df |>
        filter(!is.na(.data[[lhs]])) |>
        # Number of groups of each feature
        group_by(.data[["rownames"]]) |>
        mutate(n_groups = n_distinct(.data[[rhs]])) |>
        # Pairing IDs found in all groups of the feature
        group_by(.data[["rownames"]], .data[[pair.by]]) |>
        filter(n_distinct(.data[[rhs]]) == .data[["n_groups"]]) |>
        group_by(.data[["rownames"]])
}

#' Run Friedman test for each feature
#'
#' @return A \code{data.frame} with test results.
#'
#' @keywords internal
#' @noRd
#' @importFrom rstatix friedman_test
.calculate_friedman <- function(df, lhs, rhs, pair.by, ...) {
    # Pairing variable is given after the bar in the formula
    friedman_formula <- paste(lhs, "~", rhs, "|", pair.by) |> as.formula()
    friedman_test(df, friedman_formula, ...)
}
