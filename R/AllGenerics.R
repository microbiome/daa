#' @export
getAnova <- S7::new_generic(
    "getAnova", "x",
    function(x, formula, ...) S7::S7_dispatch()
)

#' @export
getChisqTest <- S7::new_generic(
    "getChisqTest", "x",
    function(x, formula, detection = 0, p.adjust.method = "BH", ...) S7::S7_dispatch()
)

#' @export
getCorrelationTest <- S7::new_generic(
    "getCorrelationTest", "x",
    function(x, formula, method = c("spearman", "pearson", "kendall"),
             adjust.by = NULL, p.adjust.method = "BH", ...) {
        S7::S7_dispatch()
    }
)

#' @export
getDunnTest <- S7::new_generic(
    "getDunnTest", "x",
    function(x, formula, ...) S7::S7_dispatch()
)

#' @export
getEffectSize <- S7::new_generic(
    "getEffectSize", "x",
    function(x, formula,
             method = c("cliff", "cohen", "difference", "ratio", "log_ratio"),
             pair.by = NULL, ...) {
        S7::S7_dispatch()
    }
)

#' @export
getFirth <- S7::new_generic(
    "getFirth", "x",
    function(x, formula, p_adjust_method = "BH", ...) S7::S7_dispatch()
)

#' @export
getFisherTest <- S7::new_generic(
    "getFisherTest", "x",
    function(x, formula, detection = 0, p.adjust.method = "BH", ...) S7::S7_dispatch()
)

#' @export
getFriedmanTest <- S7::new_generic(
    "getFriedmanTest", "x",
    function(x, formula, pair.by, ...) S7::S7_dispatch()
)

#' @export
getGlm <- S7::new_generic(
    "getGlm", "x",
    function(x, formula, family = poisson(), offset = NULL,
             p_adjust_method = "BH", ...) {
        S7::S7_dispatch()
    }
)

#' @export
getKruskal <- S7::new_generic(
    "getKruskal", "x",
    function(x, formula, ...) S7::S7_dispatch()
)

#' @export
getLeveneTest <- S7::new_generic(
    "getLeveneTest", "x",
    function(x, formula, ...) S7::S7_dispatch()
)

#' @export
getLimma <- S7::new_generic(
    "getLimma", "x",
    function(x, formula, ...) S7::S7_dispatch()
)

#' @export
getLm <- S7::new_generic(
    "getLm", "x",
    function(x, formula, p_adjust_method = "BH", ...) S7::S7_dispatch()
)

#' @export
getOrm <- S7::new_generic(
    "getOrm", "x",
    function(x, formula, p_adjust_method = "BH", ...) S7::S7_dispatch()
)

#' @export
getPermanova <- S7::new_generic(
    "getPermanova", "x",
    function(x, formula, pairwise = FALSE, method = "bray", permutations = 999L,
             p.adjust.method = "BH", pair.by = NULL, ...) {
        S7::S7_dispatch()
    }
)

#' @export
getPermdisp <- S7::new_generic(
    "getPermdisp", "x",
    function(x, formula, method = "bray", permutations = 999L, ...) S7::S7_dispatch()
)

#' @export
getShapiroTest <- S7::new_generic(
    "getShapiroTest", "x",
    function(x, formula, p.adjust.method = "BH") S7::S7_dispatch()
)

#' @export
getTTest <- S7::new_generic(
    "getTTest", "x",
    function(x, formula, pair.by = NULL, ...) S7::S7_dispatch()
)

#' @export
getTukeyTest <- S7::new_generic(
    "getTukeyTest", "x",
    function(x, formula, ...) S7::S7_dispatch()
)

#' @export
getWilcoxonTest <- S7::new_generic(
    "getWilcoxonTest", "x",
    function(x, formula, pair.by = NULL, ...) S7::S7_dispatch()
)
