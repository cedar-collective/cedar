# SS01: the two sections' figures

    Code
      list(under = as.character(bars$x$layout$xaxis$ticktext), parts = vapply(bars$x$
        data, function(d) as.character(d$text), character(1)))
    Output
      $under
      [1] "Spring 2022<br>3 of 5 (60.0%)"
      
      $parts
      [1] "1 · 33.3%" "1 · 33.3%" "1 · 33.3%"
      

