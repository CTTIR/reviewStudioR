# Original evidence-discovery motif: three source documents and a return path.
cttir_motif <- function(name, s, small = FALSE) {
  g <- cttir_primitives(s, small)
  for (xy in list(c(.22,.62), c(.72,.62), c(.48,.27))) {
    g$B(xy[1],xy[2],.24,.30,s$paper,r=.025,shadow=TRUE)
    for (dy in c(-.055,0,.055)) g$L(xy[1]+c(-.065,.065),rep(xy[2]+dy,2),s$deep,if(small)4 else 3)
  }
  g$L(c(.35,.59),c(.62,.62),s$deep,if(small)7 else 5)
  g$P(c(.59,.53,.53),c(.62,.66,.58),s$deep)
  g$L(c(.66,.54),c(.43,.34),s$deep,if(small)7 else 5)
  g$P(c(.54,.62,.58),c(.34,.36,.41),s$deep)
  g$L(c(.35,.21,.21),c(.27,.33,.41),s$deep,if(small)7 else 5)
  g$P(c(.21,.17,.25),c(.46,.40,.40),s$deep)
}
