#' @title Fit limma model
#'
#' @description
#' Fits a limma model using wide-format data and sample metadata.
#'
#' @param x A \code{SummarizedExperiment} object.
#' @param formula A formula where the LHS specifies the assay or colData
#'   variable and the RHS specifies variables from \code{colData(tse)},
#'   e.g., \code{counts ~ Group}.
#' @param ... Additional arguments (reserved for future use).
#'
#' @return A fitted limma model object (result of \code{limma::eBayes}).
#'
#' @examples
#' data(peerj13075, package = "mia")
#' tse <- peerj13075
#' tse <- mia::agglomerateByRank(tse, "phylum")
#' fit <- getLimma(tse, counts ~ Geographical_location)
#'
#' @name getLimma
#' @usage getLimma(x, formula, ...)
#' @importFrom limma eBayes lmFit
#' @importFrom stats model.matrix
S7::method(getLimma, methods::getClass("SummarizedExperiment")) <- function(x, formula, ...) {
    data_list <- .get_wide_data(x, formula)
    res <- .calculate_limma(
        formula = formula,
        mat = data_list[["matrix"]],
        metadata = data_list[["sample_metadata"]]
    )
    return(res)
}

#' @keywords internal
#' @noRd
.calculate_limma <- function(formula, mat, metadata) {
    rhs_formula <- .get_rhs_formula(formula)
    design_mat <- model.matrix(rhs_formula, data = metadata)

    fit <- lmFit(mat, design_mat)
    fit <- eBayes(fit)
    return(fit)
}
