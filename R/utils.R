################################################################################
# Formula helpers
################################################################################

#' @keywords internal
#' @noRd
.get_lhs <- function(formula) {
    all_vars <- all.vars(formula)
    lhs <- all_vars[[1L]]
    return(lhs)
}

#' @keywords internal
#' @noRd
.get_rhs <- function(formula) {
    all_vars <- all.vars(formula)
    rhs <- all_vars[-1L]
    return(rhs)
}

#' @keywords internal
#' @noRd
#' @importFrom stats as.formula delete.response terms
.get_rhs_formula <- function(formula) {
    rhs_formula <- terms(formula) |>
        delete.response() |>
        as.formula()
    return(rhs_formula)
}

################################################################################
# Long-format data helpers
################################################################################

#' Get long-format data from TSE based on formula
#'
#' Auto-detects whether the LHS of the formula is an assay, colData, or
#' rowData variable and returns a long-format data.frame.
#'
#' @keywords internal
#' @noRd
#' @importFrom SummarizedExperiment assayNames colData rowData assay
.get_long_data <- function(tse, formula, pair.by = NULL) {
    lhs <- .get_lhs(formula)

    is_assay <- lhs %in% assayNames(tse)
    is_coldata <- lhs %in% colnames(colData(tse))
    is_rowdata <- lhs %in% colnames(rowData(tse))

    if (is_assay) {
        df <- .merge_tse(tse, lhs)
    } else {
        FUN <- if (is_coldata) {
            colData
        } else if (is_rowdata) {
            rowData
        } else {
            stop(
                "'", lhs, "' not found in assayNames, colData, or rowData.",
                call. = FALSE
            )
        }
        df <- tse |> FUN()
        df <- as.data.frame(df)
        df[["colnames"]] <- rownames(df)
        df[["rownames"]] <- lhs
    }

    if (!is.numeric(df[[lhs]])) {
        stop("The dependent variable must be numeric.", call. = FALSE)
    }

    rhs <- .get_rhs(formula)
    all_vars <- c(lhs, rhs, pair.by)

    if (!all(all_vars %in% colnames(df))) {
        missing <- setdiff(all_vars, colnames(df))
        stop(
            "Variable(s) not found in the data: ",
            paste0("'", missing, "'", collapse = ", "),
            call. = FALSE
        )
    }

    df <- df[, c(all_vars, "colnames", "rownames"), drop = FALSE] |>
        as.data.frame()
    return(df)
}

#' Melt a TSE assay into long format and join with row/col metadata
#'
#' @keywords internal
#' @noRd
#' @importFrom SummarizedExperiment rowData colData assay
#' @importFrom tidyr pivot_longer
#' @importFrom dplyr left_join
.merge_tse <- function(tse, assay.type) {
    rd <- tse |> rowData()
    cd <- tse |> colData()
    mat <- tse |> assay(assay.type)

    mat <- mat |> as.data.frame()
    mat[["rownames"]] <- rownames(mat)

    mat <- pivot_longer(
        mat,
        cols = -"rownames",
        names_to = "colnames",
        values_to = assay.type
    )

    rd <- rd |> as.data.frame()
    rd[["rownames"]] <- rownames(rd)

    cd <- cd |> as.data.frame()
    cd[["colnames"]] <- rownames(cd)

    df <- mat |>
        left_join(rd, by = "rownames") |>
        left_join(cd, by = "colnames")

    return(df)
}

################################################################################
# Group helpers
################################################################################

#' Get group names
#'
#' The order of groups sets which group is group1 and group2, and matches the
#' order used by rstatix.
#'
#' @keywords internal
#' @noRd
.get_group_names <- function(df, group_column) {
    groups <- df[[group_column]]
    group_names <- if (is.factor(groups)) {
        groups |>
            droplevels() |>
            levels()
    } else {
        groups |>
            unique() |>
            sort()
    }
    if (length(group_names) < 2L) {
        stop("'", group_column, "' must have at least two groups.",
            call. = FALSE
        )
    }
    group_names |> as.character()
}

#' Get all pairwise combinations of groups, e.g., A-B, A-C, B-C
#'
#' @keywords internal
#' @noRd
#' @importFrom utils combn
.get_group_pairs <- function(df, group_column) {
    .get_group_names(df, group_column) |>
        combn(2L, simplify = FALSE)
}

################################################################################
# Contingency table tests
################################################################################

#' Test presence/absence between groups for each feature
#'
#' A feature is present in a sample if its value is higher than the detection
#' threshold. The test is run on the table of groups and presence.
#'
#' @keywords internal
#' @noRd
#' @importFrom dplyr bind_rows
#' @importFrom stats p.adjust
.calculate_contingency_test <- function(
        tse, formula, detection, p.adjust.method, FUN, ...) {
    if (length(all.vars(formula[[3]])) != 1L) {
        stop("Formula RHS must specify exactly one grouping variable.",
            call. = FALSE
        )
    }
    lhs <- .get_lhs(formula)
    rhs <- .get_rhs(formula)
    df <- .get_long_data(tse, formula)
    df <- df[!is.na(df[[lhs]]) & !is.na(df[[rhs]]), , drop = FALSE]
    results <- lapply(split(df, df[["rownames"]]), function(feature_data) {
        present <- feature_data[[lhs]] > detection
        # Test needs variation in both groups and presence
        if (length(unique(present)) < 2L ||
                length(unique(feature_data[[rhs]])) < 2L) {
            return(NULL)
        }
        FUN(table(feature_data[[rhs]], present), ...)
    })
    results <- bind_rows(results, .id = "rownames") |> as.data.frame()
    results[["p.adj"]] <- p.adjust(results[["p"]], method = p.adjust.method)
    return(results)
}

################################################################################
# Rstatix calculator
################################################################################

#' Run a rstatix test function on long-format data
#'
#' Groups by feature (rownames), filters low-variance features, then runs the
#' test per feature.
#'
#' @keywords internal
#' @noRd
#' @importFrom rlang sym !!
#' @importFrom rlang .data
#' @importFrom dplyr group_by filter ungroup n_distinct arrange mutate
#' @importFrom stats var
.calculate_rstatix <- function(df, formula, FUN, pair.by = NULL, ...) {
    lhs <- .get_lhs(formula) |> sym()
    rhs <- .get_rhs(formula) |> sym()

    # Feature filtering: there must be variance, otherwise test will fail
    df <- df |>
        group_by(.data[["rownames"]], !!rhs) |>
        filter(
            n_distinct(!!lhs) > 1,
            var(!!lhs, na.rm = TRUE) > 0
        ) |>
        ungroup()

    df <- df |>
        group_by(.data[["rownames"]]) |>
        filter(
            n_distinct(!!rhs) >= 2
        )

    if (!is.null(pair.by)) {
        # Paired tests need each pairing ID in all groups of the feature
        df <- df |>
            filter(!is.na(!!lhs)) |>
            group_by(.data[["rownames"]]) |>
            mutate(n_groups = n_distinct(!!rhs)) |>
            group_by(.data[["rownames"]], !!sym(pair.by)) |>
            filter(n_distinct(!!rhs) == .data[["n_groups"]]) |>
            group_by(.data[["rownames"]])
        # Paired samples are controlled in rstatix with sorting
        df <- df |> arrange(!!sym(pair.by))
    }

    # Create argument list
    # Data is passed by position because functions name it differently
    args <- list(
        df,
        formula = formula
    )
    if (!is.null(pair.by)) {
        args[["paired"]] <- TRUE
    }
    args <- c(args, list(...))

    # Call function
    res <- do.call(FUN, args)
    return(res)
}

################################################################################
# Wide-format data helper
################################################################################

#' Build wide-format data for model-based methods
#' @keywords internal
#' @noRd
#' @importFrom SummarizedExperiment assay colData assayNames
.get_wide_data <- function(tse, formula, pair.by = NULL) {
    lhs <- .get_lhs(formula)
    rhs <- .get_rhs(formula)

    if (!all(c(lhs, rhs) %in% c(
        assayNames(tse),
        colnames(colData(tse))
    ))) {
        stop(
            "All formula variables must be in assayNames(x) or colData(x).",
            call. = FALSE
        )
    }
    # Pairing variable is a sample variable
    if (!all(pair.by %in% colnames(colData(tse)))) {
        stop("'pair.by' must be a column in colData(x).", call. = FALSE)
    }

    is_assay <- lhs %in% assayNames(tse)
    if (is_assay) {
        lhs_df <- assay(tse, lhs)
    } else {
        lhs_df <- colData(tse)[, lhs, drop = FALSE] |>
            as.data.frame() |>
            t()
    }
    lhs_df <- lhs_df |> as.data.frame()

    rhs_df <- colData(tse)[, c(rhs, pair.by), drop = FALSE] |>
        as.data.frame()

    if (!all(vapply(lhs_df, is.numeric, logical(1L)))) {
        stop("The dependent variable must be numeric.", call. = FALSE)
    }

    data_list <- list(
        matrix = lhs_df,
        sample_metadata = rhs_df
    )
    return(data_list)
}

#' Create design matrix from formula (drop intercept)
#' @keywords internal
#' @noRd
#' @importFrom stats model.matrix
.create_design_matrix <- function(formula, metadata) {
    formula <- .get_rhs_formula(formula)
    dm <- model.matrix(formula, metadata) |>
        as.data.frame()
    dm[["(Intercept)"]] <- NULL
    return(dm)
}

#' Train a model per feature and bind results
#' @keywords internal
#' @noRd
#' @importFrom dplyr bind_rows mutate
#' @importFrom rlang .data
#' @importFrom stats p.adjust
.train_model_per_feature <- function(formula, mat, metadata, FUN,
                                     p_adjust_method = "BH", ...) {
    feature_df <- mat |>
        t() |>
        as.data.frame()

    results <- lapply(feature_df, function(x) {
        tryCatch(
            FUN(x, metadata = metadata, formula = formula, ...),
            error = function(e) e
        )
    })
    # Features where the model could not be fitted are skipped with a warning
    failed <- vapply(results, inherits, logical(1L), what = "error")
    if (any(failed)) {
        warning(
            "The model could not be fitted for ", sum(failed), " feature(s), ",
            "which were skipped: ",
            paste0("'", names(results)[failed], "'", collapse = ", "),
            ". First error: ", conditionMessage(results[failed][[1L]]),
            call. = FALSE
        )
        results <- results[!failed]
    }
    if (length(results) == 0L) {
        stop("The model could not be fitted for any feature.", call. = FALSE)
    }

    res <- bind_rows(results, .id = "rownames")
    if (!is.null(p_adjust_method)) {
        res <- res |>
            mutate(
                q_value = p.adjust(.data[["p_value"]], method = p_adjust_method)
            )
    }
    return(res)
}
