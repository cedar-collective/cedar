# the issues read as a document to send

    Code
      cat(format_catalog_issues(issues, catalog_issue_scope()))
    Output
      # Questions about the catalog
      
      Every open issue: 3 issues in 2 programs, each with the question to answer and the catalog's own words.
      
      ## Bachelor of Science in Biology
      
      Catalog page: https://catalog.example.invalid/#/programs/biology
      
      1. **Does Combined Biology replace both Biology I and its lab?**
         The list offers BIOL 200 beside Biology I and its lab. Does Combined Biology replace both?
         > Program requirements: “Combined Biology (4)”
         > Cellular Biology · Concentration Requirements: “BIOL200 - Combined Biology (4)” (https://catalog.example.invalid/#/programs/biology/cellular)
      
      2. **Is department permission required for admission, or only advised?**
         > Admission: “Admission to the major requires at least two upper-level courses and department permission. Students should meet with an advisor before applying, and the department reviews each application in the term after it is received. Students who are not admitted may apply again the following term after compl…”
      
      ## Bachelor of Arts in History
      
      Catalog page: https://catalog.example.invalid/#/programs/history
      
      1. **CEDAR read the credit line as the elective pool**
         Is the credit line the elective requirement restated?
         > Major requirements: “Earned at least 12 credits from HIST 300 - 499.”
         > The page has no “Minimum Major Hours” section

---

    Code
      cat(format_catalog_issues(issues[0, ], catalog_issue_scope(problem = "numbers")))
    Output
      # Questions about the catalog
      
      Kind of problem: Numbers that disagree.
      
      No open issues.

