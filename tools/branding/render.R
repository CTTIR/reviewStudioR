args <- commandArgs(trailingOnly = TRUE)
if (length(args) != 1L) stop("Supply an output directory.")
script <- sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE))
branding <- dirname(normalizePath(script, mustWork = TRUE))
Sys.setenv(CTTIR_FONTCONFIG = "off")
source(file.path(branding, "R", "cttir_hex.R"))
output <- args[1L]
dir.create(output, recursive = TRUE, showWarnings = FALSE)
for (mode in c("light", "dark", "mono")) {
  name <- if (mode == "light") "logo" else paste0("logo-", mode)
  d <- cttir_dimensions("lockup")
  draw <- function() cttir_draw("reviewStudioR", "evidence", mode, "lockup")
  cttir_device(function() grDevices::svg(file.path(output,paste0(name,".svg")), width=d$width,height=d$height,bg="transparent"),draw)
  cttir_device(function() grDevices::png(file.path(output,paste0(name,".png")),width=1200,height=1386,res=200,bg="transparent",type="cairo"),draw)
}
