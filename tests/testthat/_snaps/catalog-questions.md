# a map's unsettled issues are counted for Degree Explorer, and its line opens them

    Code
      cat(one$words, "\n")
    Output
      Its catalog page is unclear in 1 place CEDAR has not settled: 
    Code
      cat(two$words, "\n")
    Output
      Its catalog page is unclear in 2 places CEDAR has not settled: 

# the issues read as a document

    Code
      cat(format_catalog_issues(issues, catalog_issue_scope()))
    Output
      # Catalog issues
      
      Every issue: 3 issues in 2 programs, each with where it stands and the catalog's own words.
      
      ## Bachelor of Science in Biology
      
      Catalog page: https://catalog.example.invalid/#/programs/biology
      
      1. **Does Combined Biology replace both Biology I and its lab?** (Wording that reads two ways)
         For CEDAR: Open. CEDAR's map does not settle it yet.
         In the catalog: Unclear. The catalog still says it this way.
         > Program requirements: “Combined Biology (4)”
         > Cellular Biology · Concentration Requirements: “BIOL200 - Combined Biology (4)” (https://catalog.example.invalid/#/programs/biology/cellular)
      
      2. **Is department permission required for admission, or only advised?** (Not sorted yet)
         For CEDAR: Open. CEDAR's map does not settle it yet.
         In the catalog: Unclear. The catalog still says it this way.
         > Admission: “Admission to the major requires at least two upper-level courses and department permission. Students should meet with an advisor before applying, and the department reviews each application in the term after it is received. Students who are not admitted may apply again the following term after compl…”
      
      ## Bachelor of Arts in History
      
      Catalog page: https://catalog.example.invalid/#/programs/history
      
      1. **The credit line may restate the elective pool** (Wording that reads two ways)
         For CEDAR: CEDAR's guess: The map plans 12 elective credits.
         In the catalog: Clarified: The 2027-2028 catalog calls the credit line the elective pool.
         > Major requirements: “Earned at least 12 credits from HIST 300 - 499.”
         > The page has no “Minimum Major Hours” section

---

    Code
      cat(format_catalog_issues(issues[0, ], catalog_issue_scope(problem = "numbers")))
    Output
      # Catalog issues
      
      Kind of problem: Numbers that disagree.
      
      No issues.

