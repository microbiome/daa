#' @title Fit generalized linear model per feature
#'
#' @description
#' Fits a generalized linear model (GLM) per feature. The distribution
#' (likelihood) of the abundances is chosen
#' with \code{family}, e.g., Poisson or negative binomial for counts, binomial
#' for presence, or Gamma for positive continuous values.
#'
#' @details
#' The model is fitted with \code{\link[stats]{glm}}. The \code{family}
#' argument is a family object, e.g., \code{poisson()}, \code{quasipoisson()},
#' \code{binomial()}, \code{Gamma(link = "log")} or \code{gaussian()}. Use
#' \code{family = "negbin"} for a negative binomial model fitted with
#' \code{\link[MASS]{glm.nb}}, which estimates the dispersion of each feature.
#'
#' An offset can be given with \code{offset}, e.g., the log of the library size
#' of each sample for a Poisson or negative binomial model, so that the model
#' is for the abundance relative to the library size. The offset is added to
#' the linear predictor as such, so it must be on the scale of the link
#' function.
#'
#' The estimates are on the scale of the link function, e.g., the log
#' scale for a Poisson or negative binomial model, and the log odds for a
#' binomial model. The \code{gaussian()} family gives the same result as
#' \code{\link{getLm}}.
#'
#' @param x A \code{SummarizedExperiment} object.
#' @param formula A formula where the LHS specifies the assay or colData
#'   variable and the RHS specifies variables from \code{colData(tse)},
#'   e.g., \code{counts ~ Group}.
#' @param family A family object or \code{"negbin"}. (Default:
#'   \code{poisson()})
#' @param offset \code{Character scalar}, \code{numeric vector} or \code{NULL}.
#'   Offset of the model. Either the name of a numeric column in
#'   \code{colData(tse)} or a vector with a value for each sample. If
#'   \code{NULL}, no offset is used. (Default: \code{NULL})
#' @param p_adjust_method \code{Character scalar} or \code{NULL}. Method passed
#'   to \code{p.adjust} for multiple testing correction. If \code{NULL}, no
#'   adjusted p-values are added. (Default: \code{"BH"})
#' @param ... Additional arguments passed to \code{glm} (or \code{glm.nb}).
#'
#' @return A \code{data.frame} with per-feature model coefficients, p-values,
#'   and optionally adjusted p-values in column \code{q_value}.
#'
#' @examples
#' data(peerj13075, package = "mia")
#' tse <- peerj13075
#' tse <- mia::agglomerateByRank(tse, "phylum")
#'
#' # Poisson model for counts
#' res <- getGlm(tse, counts ~ Geographical_location)
#'
#' # Negative binomial model for overdispersed counts
#' res <- getGlm(tse, counts ~ Geographical_location, family = "negbin")
#'
#' # Offset: the log of the library size of each sample
#' tse$log_total <- log(colSums(SummarizedExperiment::assay(tse, "counts")))
#' res <- getGlm(tse, counts ~ Geographical_location, offset = "log_total")
#'
#' # Binomial model (logistic regression) for presence
#' tse <- mia::transformAssay(tse, method = "pa")
#' res <- getGlm(tse, pa ~ Geographical_location, family = binomial())
#'
#' @seealso \code{\link{getLm}}, \code{\link{getFirth}}
#'
#' @name getGlm
#' @usage getGlm(x, formula, family = poisson(), offset = NULL, p_adjust_method = "BH", ...)
#' @importFrom stats poisson
S7::method(getGlm, methods::getClass("SummarizedExperiment")) <- function(x, formula, family = poisson(), offset = NULL,
                                                                          p_adjust_method = "BH", ...) {
    data_list <- .get_wide_data(x, formula)
    offset_values <- .get_offset(x, offset)
    res <- .train_model_per_feature(
        formula = formula,
        mat = data_list[["matrix"]],
        metadata = data_list[["sample_metadata"]],
        FUN = function(abundance, metadata, formula) {
            .run_glm(
                abundance, metadata, formula, family, offset_values, ...
            )
        },
        p_adjust_method = p_adjust_method
    )
    return(res)
}

#' Get offset values for each sample
#'
#' @return A numeric vector with a value for each sample, or \code{NULL}.
#'
#' @keywords internal
#' @noRd
#' @importFrom SummarizedExperiment colData
.get_offset <- function(x, offset) {
    if (is.null(offset)) {
        return(NULL)
    }
    # Name of a column in colData
    if (is.character(offset) && length(offset) == 1L) {
        if (!offset %in% colnames(colData(x))) {
            stop("'offset' must be a column in colData(x).", call. = FALSE)
        }
        offset <- colData(x)[[offset]]
    }
    if (!is.numeric(offset) || length(offset) != ncol(x) ||
        anyNA(offset)) {
        stop("'offset' must be a numeric vector without missing values and ",
            "with a value for each sample.",
            call. = FALSE
        )
    }
    return(offset)
}

#' @keywords internal
#' @noRd
#' @importFrom stats glm
#' @importFrom MASS glm.nb
#' @importFrom broom tidy
.run_glm <- function(abundance, metadata, formula, family, offset_values, ...) {
    mm <- .create_design_matrix(formula, metadata)
    mm <- cbind.data.frame(mm, abundance = abundance)

    # The offset is a term of the formula so that it works in glm and glm.nb
    model_formula <- if (is.null(offset_values)) {
        abundance ~ .
    } else {
        abundance ~ . + offset(offset_values)
    }
    # Negative binomial model has its own fitting function
    if (identical(family, "negbin")) {
        fit <- glm.nb(model_formula, data = mm, ...)
    } else {
        fit <- glm(model_formula, family = family, data = mm, ...)
    }
    res <- tidy(fit)
    # Names of the values are not needed
    res <- data.frame(
        variable = res[["term"]],
        estimate = unname(res[["estimate"]]),
        p_value = unname(res[["p.value"]])
    )
    res <- res[res$variable != "(Intercept)", , drop = FALSE]
    rownames(res) <- NULL
    return(res)
}
