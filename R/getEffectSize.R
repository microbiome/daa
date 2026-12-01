#' @title Calculate effect sizes between groups
#'
#' @description
#' Calculates effect sizes between each pair of groups: the difference, ratio
#' or log ratio of means, or standardized effect sizes (Cliff's delta or
#' Cohen's d).
#'
#' @details
#' The difference (\code{"difference"}), ratio (\code{"ratio"}) and log2 ratio
#' (\code{"log_ratio"}) are calculated from the means of the groups, i.e.,
#' \code{mean(group1) - mean(group2)}, \code{mean(group1) / mean(group2)} and
#' \code{log2(mean(group1) / mean(group2))}. The log ratio is the log2 fold
#' change. Values are used as they are, so the ratios are not defined if the mean
#' of \code{group2} is zero, and the log ratio requires positive means. These
#' effect sizes have no confidence intervals or magnitude.
#'
#' Cliff's delta is a non-parametric effect size based on how often values in
#' one group are larger than values in the other. Cohen's d is the difference
#' in means scaled by the pooled standard deviation. Both are calculated with
#' the \code{effsize} package. In paired data, Cohen's d is calculated from
#' the within-pair differences. Paired Cliff's delta is not supported. The
#' difference, ratio and log ratio of paired data are calculated from the means
#' of the matched values.
#'
#' Groups are compared pairwise in the same order as in
#' \code{\link{getWilcoxonTest}}. Positive values mean that values are higher
#' in \code{group1} than in \code{group2}.
#'
#' @param x A \code{SummarizedExperiment} object.
#' @param formula A formula where the LHS specifies the variable to test
#'   (assay name, colData, or rowData variable) and the RHS specifies the
#'   grouping variable, e.g., \code{counts ~ Group}.
#' @param method \code{Character scalar}. Effect size to calculate,
#'   \code{"cliff"}, \code{"cohen"}, \code{"difference"}, \code{"ratio"} or
#'   \code{"log_ratio"}. (Default: \code{"cliff"})
#' @param pair.by \code{Character scalar} or \code{NULL}. Column for pairing
#'   samples in paired effect sizes (not supported for \code{"cliff"}). Only
#'   pairs present in both groups are used. (Default: \code{NULL})
#' @param ... Additional arguments passed to \code{effsize::cliff.delta} or
#'   \code{effsize::cohen.d}. Not used by the other methods.
#'
#' @return A \code{data.frame} with one row per feature and pair of groups,
#'   and columns \code{rownames}, \code{group1}, \code{group2},
#'   \code{effsize}, \code{conf.low}, \code{conf.high} and \code{magnitude}.
#'
#' @examples
#' data(peerj13075, package = "mia")
#' tse <- peerj13075
#' tse <- mia::agglomerateByRank(tse, "phylum")
#' res <- getEffectSize(tse, counts ~ Geographical_location)
#'
#' # Log2 fold change
#' res <- getEffectSize(
#'     tse, counts ~ Geographical_location,
#'     method = "log_ratio"
#' )
#'
#' @seealso
#' \code{\link[effsize:cliff.delta]{effsize::cliff.delta}},
#' \code{\link[effsize:cohen.d]{effsize::cohen.d}}
#'
#' @name getEffectSize
#' @usage getEffectSize(x, formula, method = c("cliff", "cohen", "difference", "ratio", "log_ratio"), pair.by = NULL, ...)
S7::method(getEffectSize, methods::getClass("SummarizedExperiment")) <- function(x, formula,
                                                                                 method = c("cliff", "cohen", "difference", "ratio", "log_ratio"),
                                                                                 pair.by = NULL, ...) {
    if (length(all.vars(formula[[3]])) != 1L) {
        stop("Formula RHS must specify exactly one grouping variable.",
            call. = FALSE
        )
    }
    method <- match.arg(method)
    if (!is.null(pair.by) && method == "cliff") {
        warning("Paired Cliff's delta is not supported; no effect size ",
            "was calculated. Use method = 'cohen' for paired data.",
            call. = FALSE
        )
        return(NULL)
    }
    df <- .get_long_data(x, formula, pair.by)
    .calculate_effect_size(df, formula, method, pair.by, ...)
}

#' Calculate effect size for each feature and pair of groups
#'
#' @keywords internal
#' @noRd
.calculate_effect_size <- function(df, formula, method, pair.by = NULL, ...) {
    # Variable to test and the grouping variable from the formula
    response_name <- .get_lhs(formula)
    group_column <- .get_rhs(formula)
    group_pairs <- .get_group_pairs(df, group_column)
    # Calculate effect size separately for each feature and pair of groups
    results <- lapply(split(df, df[["rownames"]]), function(feature_data) {
        lapply(group_pairs, function(group_pair) {
            .calculate_pair_effect_size(
                feature_data, group_pair, response_name, group_column,
                method, pair.by, ...
            )
        })
    })
    # Flatten the nested lists (feature -> group pair) into one data.frame
    results <- do.call(rbind, unlist(results, recursive = FALSE))
    rownames(results) <- NULL
    return(results)
}

#' Calculate effect size for one feature and one pair of groups
#'
#' @return A one-row \code{data.frame}.
#'
#' @keywords internal
#' @noRd
#' @importFrom effsize cliff.delta cohen.d
.calculate_pair_effect_size <- function(feature_data, group_pair, response_name, group_column,
                                        method, pair.by, ...) {
    # effsize function used for the comparison
    effect_size_function <- switch(method,
        cliff = cliff.delta,
        cohen = cohen.d,
        difference = .calculate_difference,
        ratio = .calculate_ratio,
        log_ratio = .calculate_log_ratio
    )
    values <- .get_pair_values(
        feature_data, group_pair, response_name, group_column, pair.by
    )
    # Default result is NA if either group has no values, because the effect
    # size cannot be calculated
    effect_size <- list(
        estimate = NA_real_, conf.int = c(NA_real_, NA_real_),
        magnitude = NA_character_
    )
    if (length(values[["first"]]) > 0L && length(values[["second"]]) > 0L) {
        # Positive effect size means group1 has higher values than group2.
        # Paired data uses paired = TRUE (Cohen's d only).
        effect_size <- if (is.null(pair.by)) {
            effect_size_function(values[["first"]], values[["second"]], ...)
        } else {
            effect_size_function(
                values[["first"]], values[["second"]],
                paired = TRUE, ...
            )
        }
    }
    # One row per feature and pair of groups
    data.frame(
        rownames = feature_data[["rownames"]][[1L]],
        group1 = group_pair[[1L]], group2 = group_pair[[2L]],
        effsize = effect_size[["estimate"]] |> unname(),
        conf.low = effect_size[["conf.int"]][[1L]],
        conf.high = effect_size[["conf.int"]][[2L]],
        magnitude = effect_size[["magnitude"]] |> as.character()
    )
}

#' Get values of the two groups of one feature
#'
#' Unpaired: all non-missing values of each group. Paired: values aligned by
#' the pairing variable so that the i-th values of the two groups are a pair,
#' keeping only complete pairs.
#'
#' @return A list with elements \code{first} and \code{second}.
#'
#' @keywords internal
#' @noRd
#' @importFrom stats na.omit
.get_pair_values <- function(feature_data, group_pair, response_name, group_column, pair.by) {
    # Rows of the feature that belong to each of the two groups
    first_group <- feature_data[
        feature_data[[group_column]] %in% group_pair[[1L]], ,
        drop = FALSE
    ]
    second_group <- feature_data[
        feature_data[[group_column]] %in% group_pair[[2L]], ,
        drop = FALSE
    ]
    first_values <- first_group[[response_name]]
    second_values <- second_group[[response_name]]
    if (!is.null(pair.by)) {
        # Only pairing IDs present in both groups can be compared
        shared_ids <- intersect(
            first_group[[pair.by]], second_group[[pair.by]]
        )
        # Order values by shared IDs so that the i-th values are a pair
        first_values <- first_values[match(shared_ids, first_group[[pair.by]])]
        second_values <- second_values[
            match(shared_ids, second_group[[pair.by]])
        ]
        # Drop pairs where either value is missing
        complete <- !is.na(first_values) & !is.na(second_values)
        first_values <- first_values[complete]
        second_values <- second_values[complete]
    }
    # Missing values cannot be used (no-op for paired data, where incomplete
    # pairs were already dropped)
    list(
        first = first_values |> na.omit(),
        second = second_values |> na.omit()
    )
}

#' Difference, ratio and log2 ratio of the means of two groups
#'
#' Return the same structure as the effsize functions: an estimate, a
#' confidence interval and a magnitude, which are not available here. For
#' paired data, the values are already matched, and the difference of the means
#' equals the mean of the differences.
#'
#' @param x,y \code{Numeric vector}. Values of the first and second group.
#' @param ... Not used. Allows the same call as for the effsize functions.
#'
#' @keywords internal
#' @noRd
.calculate_difference <- function(x, y, ...) {
    .create_effect_size(mean(x) - mean(y))
}

#' @keywords internal
#' @noRd
.calculate_ratio <- function(x, y, ...) {
    .create_effect_size(mean(x) / mean(y))
}

#' @keywords internal
#' @noRd
.calculate_log_ratio <- function(x, y, ...) {
    .create_effect_size(log2(mean(x) / mean(y)))
}

#' Effect size without confidence interval and magnitude
#'
#' @keywords internal
#' @noRd
.create_effect_size <- function(estimate) {
    list(
        estimate = estimate, conf.int = c(NA_real_, NA_real_),
        magnitude = NA_character_
    )
}
