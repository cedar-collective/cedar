# the Hold Codes page's words

    Code
      cat(hold_codes_lead(page), "\n")
    Output
      2 of the 3 hold codes in the data are not yet decided, 1 of them not in the file at all: 42.9% of holds (3 of 7), on 2 students. Of the 1 decided code, 1 stops a student registering and 0 do not. 
    Code
      print(describe_holds_scope(page))
    Output
                        Terms pulled                      Pulled on 
       "2: Fall 2025 to Spring 2026" "Nov 20, 2026 to Nov 22, 2026" 
                               Holds                       Students 
                                 "7"                            "3" 
                               Codes 
      "3 in the data, 2 not decided" 

---

    Code
      cat(hold_codes_lead(build_hold_codes_page(cedar_holds_hc01, decided)), "\n")
    Output
      All 3 hold codes in the data are decided: 2 stop a student registering and 1 does not. 

---

    Code
      none <- build_hold_codes_page(NULL, codes)
      cat(hold_codes_lead(none), "\n")
    Output
      No Student Holds report has been loaded, so no hold can be counted. The hold-code file lists 4 codes, 3 of them decided. 
    Code
      print(describe_holds_scope(none))
    Output
      Student Holds report    Codes in the file 
              "not loaded"                  "4" 

