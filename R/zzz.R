# Register the S7 methods when the package is loaded
.onLoad <- function(libname, pkgname) {
    S7::methods_register()
}
