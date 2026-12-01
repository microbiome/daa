#' @title Calculate effect sizes between groups
#'
#' @description
#' Calculates effect sizes between each pair of groups with Cliff's delta or
#' Cohen's d.
#'
#' @details
#' Cliff's delta is a non-parametric effect size based on how often values in
#' one group are larger than values in the other. Cohen's d is the difference
#' in means scaled by the pooled standard deviation. Both are calculated with
#' the \code{effsize} package. In paired data, Cohen's d is calculated from
#' the within-pair differences. Paired Cliff's delta is not supported.
#'
#' Groups are compared pairwise in the same order as in
#' \code{\link{getWilcoxonTest}}. Positive values mean that values are higher
#' in \code{group1} than in \code{group2}.
#'
#' @param tse A \code{SummarizedExperiment} object.
#' @param formula A formula where the LHS specifies the variable to test
#'   (assay name, colData, or rowData variable) and the RHS specifies the
#'   grouping variable, e.g., \code{counts ~ Group}.
#' @param method \code{Character scalar}. Effect size to calculate,
#'   \code{"cliff"} or \code{"cohen"}. (Default: \code{"cliff"})
#' @param pair.by \code{Character scalar} or \code{NULL}. Column for pairing
#'   samples in paired effect sizes (\code{method = "cohen"} only). Only pairs
#'   present in both groups are used. (Default: \code{NULL})
#' @param ... Additional arguments passed to \code{effsize::cliff.delta} or
#'   \code{effsize::cohen.d}.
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
#' @seealso
#' \code{\link[effsize:cliff.delta]{effsize::cliff.delta}},
#' \code{\link[effsize:cohen.d]{effsize::cohen.d}}
#'
#' @export
getEffectSize <- function(tse, formula, method = c("cliff", "cohen"),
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
    df <- .get_long_data(tse, formula, pair.by)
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

#' Get all pairwise combinations of groups, e.g., A-B, A-C, B-C
#'
#' The order of groups sets which group is group1 and group2, and matches the
#' order used by rstatix.
#'
#' @keywords internal
#' @noRd
#' @importFrom utils combn
.get_group_pairs <- function(df, group_column) {
    group_names <- if (is.factor(df[[group_column]])) {
        levels(droplevels(df[[group_column]]))
    } else {
        sort(unique(df[[group_column]]))
    }
    if (length(group_names) < 2L) {
        stop("'", group_column, "' must have at least two groups.",
            call. = FALSE
        )
    }
    combn(as.character(group_names), 2L, simplify = FALSE)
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
        cohen = cohen.d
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
