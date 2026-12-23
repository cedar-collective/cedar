# Bird's Eye > Graduation: this fall's students in one group (nested in modules/graduation.R, once a group)
#
# Each of the page's three groups (GRADUATION_GROUPS, lists/aid_progress.R)
# has a tab, and after the sections on the students who left in it
# (modules/graduation-group.R) every tab has the same three on the students
# enrolled in it now: where their credits came from, and whether they would be
# at the group's line on the credits from this university alone; what they
# took, set against their own degree plan where one is on file; and which
# programs they are in, each program's students in the group against its
# students in any of the three. What is particular to the middle group follows
# in its own tab (modules/graduation-past.R).
#
# The module holds no analysis: it reads the Graduation page's level, home
# campuses and colleges and lays out the scope's build_credits_past_degree()
# payload (graduation_past_job(), modules/graduation-past.R: built once for
# the scope, shared by the three tabs and by every session, and built ahead
# for the scope the page opens on).
#
# Exported functions:
#   graduationGroupNowUI(id, group)
#   graduationGroupNowServer(id, group, tables, shown, active, overlay, courses, course_codes)

# The students of a group, in a card's scope: "past 120".
.graduation_now_who <- function(group, meta) {
  switch(group,
         close = paste("with", meta$near, "to", meta$line - 1, "earned credits"),
         credits = paste("past", meta$line),
         limit = paste("past", meta$ceiling, "attempted"),
         stop("[graduation-group-now.R] not a Graduation group: ", group, call. = FALSE))
}

# Where one group's credits came from: the average brought from elsewhere,
# earned here, and attempted and not earned, over the students by how much
# they brought. `who` names the students ("past 120").
.graduation_sources_card <- function(p, group, who) {
  src <- past_degree_sources(p, group)
  whole <- function(x) if (is.na(x)) "—" else sprintf("%.0f", x)
  cedar_finding_card(
    "Credit brought from elsewhere", scope = paste("the", fmt_count(src$n), "students", who),
    headline = whole(src$mean_brought),
    caption = paste0("credits brought from elsewhere on average, ", whole(src$mean_here), " earned here and ",
                     whole(src$mean_not_earned), " attempted and not earned"),
    cedar_segment_figure(past_degree_brought_parts(p, group), shares = TRUE, description = paste(
      "The students", who, "by how many credits they brought from elsewhere.")))
}

# group   one of GRADUATION_GROUPS$group.
graduationGroupNowUI <- function(id, group) {
  ns <- NS(id)
  if (!group %in% GRADUATION_GROUPS$group) {
    stop("[graduation-group-now.R] not a Graduation group: ", group, call. = FALSE)
  }
  tagList(
    dashboard_section(
      "Where Their Credits Came From",
      "Of this fall's students in this group, how much of their credit was brought from elsewhere, and would they be here on the credits from this university alone?",
      method = uiOutput(ns("method_sources")), concept = "graduation.group-credit-sources",
      uiOutput(ns("sources"))
    ),
    dashboard_section(
      "What They Took",
      "Which courses did this group's students take most, and how many were toward their own major?",
      method = uiOutput(ns("method_courses")), concept = "graduation.group-courses",
      fluidRow(column(5, selectInput(ns("course_program"), "Program", choices = c("Every program" = "all"), selected = "all"))),
      uiOutput(ns("course_mix")),
      reactable::reactableOutput(ns("course_table"))
    ),
    dashboard_section(
      "Which Programs",
      "In which programs is the largest share of the far-along students in this group?",
      method = uiOutput(ns("method_programs")), concept = "graduation.group-programs",
      reactable::reactableOutput(ns("program_table"))
    )
  )
}

# group     one of GRADUATION_GROUPS$group.
# tables    the Graduation page's tables (GRADUATION_TABLES).
# shown     reactive: the scope the page shows (cedar_shown_scope()).
# active    reactive: TRUE while this group's tab is open.
# overlay   the Graduation page's loading overlay, by its full id.
# courses, course_codes   the course dimension, for titles.
graduationGroupNowServer <- function(id, group, tables, shown, active, overlay, courses, course_codes) {
  moduleServer(id, function(input, output, session) {
    n <- fmt_count
    pct <- function(x) scales::percent(x, accuracy = 0.1)
    row <- GRADUATION_GROUPS[GRADUATION_GROUPS$group == group, ]
    level <- credits_past_degree_level()
    at_level <- reactive({ s <- shown(); req(s, s$level); identical(as.character(s$level), level) })
    payload <- .graduation_past_payload(session, tables, shown, active, overlay, at_level)
    has_students <- function(p) !is.null(p) && past_degree_sources(p, group)$n > 0L
    nothing <- function(msg) reactable::reactable(data.frame(Message = msg), theme = cedar_tbl_theme, compact = TRUE)
    table <- function(shown, columns, ...) {
      reactable::reactable(shown, theme = cedar_tbl_theme, compact = TRUE, striped = TRUE, columns = columns, ...)
    }

    # ── Where their credits came from ────────────────────────────────────────
    output$sources <- renderUI({
      s <- shown(); req(s, s$level)
      if (!isTRUE(at_level())) {
        return(empty_state(paste("Read for", tolower(CEDAR_STUDENT_LEVEL_LABELS[[level]]),
                                 "students only, the level a bachelor's degree is earned at.")))
      }
      p <- payload()
      if (is.null(p)) return(empty_state("The figures could not be built; the notification says why."))
      if (!has_students(p)) {
        return(empty_state("No student enrolled this fall in this scope is in this group with credits that can be read."))
      }
      m <- p$meta
      src <- past_degree_sources(p, group)
      line <- graduation_line_words(row$line, row$basis)
      alone <- tibble::tibble(
        n = c(src$n_here_alone, src$n - src$n_here_alone), tone = c("warning", "muted"),
        label = c(paste("at", line, "on credits from here alone"), "there only with credit brought from elsewhere"),
        detail = NA_character_)
      later <- past_degree_followed_rows(p, group)
      later <- later[!is.na(later$gone_share), , drop = FALSE]
      cedar_card_row(
          .graduation_sources_card(p, group, .graduation_now_who(group, m)),
          cedar_finding_card(
            "On the credits from here alone", scope = paste("the", n(src$n), "students in this group"),
            headline = n(src$n_here_alone),
            caption = paste0("would be at ", line, " counting only the credits ", row$basis, " at this university"),
            cedar_segment_figure(alone, shares = TRUE, description = paste(
              n(src$n_here_alone), "of the", n(src$n), "students in this group would be at", line,
              "on the credits", row$basis, "here alone."))),
          if (nrow(later) > 0L) cedar_finding_card(
            "Not enrolled a year later, by credit brought",
            scope = paste("the students in this group in", fmt_term(m$followed_term)),
            cedar_meter_list(tibble::tibble(
              label = ifelse(later$band == "None", "Brought none", paste("Brought", later$band)),
              share = later$gone_share,
              text = paste0(n(later$n_gone), " of ", n(later$n_followed), " were not enrolled a year later and had no degree · ",
                            pct(later$degree_share), " had a degree")))))
    })
    output$method_sources <- renderUI({
      p <- payload(); req(p)
      m <- p$meta
      src <- past_degree_sources(p, group)
      attempted <- identical(row$basis, "attempted")
      cedar_method_notes(
        start = paste0("We start with the students enrolled in ", fmt_term(m$latest_term), " who have no degree and began the term with ",
                       graduation_group_words(group), "."),
        count = c(
          "We divide each student's attempted credits into three parts, and show the average of each.",
          "Brought from elsewhere: credit earned at other institutions, by transfer, test or dual credit.",
          "Earned here: every course passed here for credit.",
          paste0("Attempted and not earned: the rest. These are courses here that earned no credit, and credit attempted ",
                 "elsewhere but not earned. A course the student withdrew from here late is one of them. This average is over the ",
                 n(src$n_attempted), " students whose attempted credit from elsewhere is on record."),
          paste0("\"On the credits from here alone\" counts the students whose credits ", row$basis, " at this university already ",
                 "come to ", row$line, ". They would be in this group even if they had brought nothing. The others are in it ",
                 "only because of credit they brought.")),
        compare = if (is.null(m$followed_term)) "We do not yet have a fall we can follow for a full year." else c(
          paste0("For \"a year later\" we take the students who began ", fmt_term(m$followed_term), " in this group. It is the ",
                 "latest fall for which we can also see the next fall and who had received a degree by then."),
          paste0("We group them by how much credit they had brought. Each bar is the share who, a year later, were not ",
                 "enrolled and had no degree. A bar needs at least ", m$min_n, " students.")),
        left_out = paste0(n(m$n_not_readable), " students enrolled that fall are not counted, because we cannot add up their ",
                          "credits. They started before our records begin, or their credit from elsewhere is not recorded yet."),
        caution = c(
          "The students who have been here longest are among those left out, so the true counts are higher.",
          "If a student finished at another institution, we have no record of it, and they count as not enrolled."),
        statistics = "graduation#credit-sources")
    })

    # ── What they took ───────────────────────────────────────────────────────
    # The section narrows to one program: the choices are the programs with
    # enough students in the group that fall, kept across a new scope when the
    # program is still offered.
    observeEvent(payload(), {
      p <- payload(); req(has_students(p))
      progs <- past_degree_course_programs(p, tables$dims, group)
      choices <- c("Every program" = "all", stats::setNames(
        progs$code, paste0(progs$label, " (", progs$code, "), ", n(progs$n_students), " students")))
      held <- isolate(input$course_program)
      updateSelectInput(session, "course_program", choices = choices,
                        selected = if (!is.null(held) && held %in% progs$code) held else "all")
    })
    course_view <- reactive({
      p <- payload(); req(has_students(p))
      chosen <- input$course_program
      offered <- past_degree_course_programs(p, tables$dims, group)$code
      past_degree_course_view(p, if (!is.null(chosen) && chosen %in% offered) chosen else NULL, group)
    })
    output$course_mix <- renderUI({
      p <- payload(); req(has_students(p))
      v <- course_view()
      mine <- v$mix
      if (nrow(mine) == 0L || mine$n_courses == 0L) {
        return(empty_state("No fall in this scope has posted grades and students in this group."))
      }
      m <- p$meta
      labels <- stats::setNames(GRADUATION_GROUPS$label, GRADUATION_GROUPS$group)
      # The other groups' share, set beside this group's.
      beside <- function(of, over) {
        o <- v$others[v$others[[over]] > 0L, , drop = FALSE]
        if (nrow(o) == 0L) return("")
        paste0(" · ", paste0(pct(o[[of]] / o[[over]]), " ", labels[o$group], collapse = ", "))
      }
      meters <- tibble::tibble(
        label = c("In their own major's department", "Numbered 300 or above"),
        share = c(mine$n_own_dept, mine$n_upper) / mine$n_courses,
        text = paste0("of the ", n(mine$n_courses), " courses they took in ", fmt_term(m$course_term),
                      c(beside("n_own_dept", "n_courses"), beside("n_upper", "n_courses"))))
      if (isTRUE(m$plans_read) && mine$n_plan_courses > 0L && mine$n_plan_took > 0L) {
        meters <- dplyr::bind_rows(meters, tibble::tibble(
          label = c("Named in their degree plan, or in their own major's department",
                    "Took no such course that fall"),
          share = c(mine$n_toward / mine$n_plan_courses, mine$n_none_toward / mine$n_plan_took),
          text = c(paste0("of the ", n(mine$n_plan_courses), " courses taken by the ", n(mine$n_plan_students),
                          " with a degree plan on file", beside("n_toward", "n_plan_courses")),
                   paste0(n(mine$n_none_toward), " of the ", n(mine$n_plan_took),
                          " with a degree plan on file who took a course", beside("n_none_toward", "n_plan_took")))))
      }
      cedar_meter_list(meters)
    })
    output$course_table <- reactable::renderReactable({
      p <- payload(); req(has_students(p))
      v <- course_view()
      listed <- v$courses
      if (nrow(listed) == 0L) return(nothing("No course was taken by enough of these students to list."))
      titles <- describe_courses(listed$subject_course, courses, course_codes)
      plans <- isTRUE(p$meta$plans_read)
      shown <- data.frame(course = listed$subject_course,
                          title = titles$title[match(listed$subject_course, titles$subject_course)],
                          campus = listed$campus, n = listed$n_students, share = listed$share_pct / 100,
                          own = listed$n_own_dept, named = listed$n_other_named, others = listed$n_other_with_plan,
                          stringsAsFactors = FALSE)
      table(shown, defaultPageSize = 15, searchable = TRUE, columns = list(
        course = reactable::colDef(name = "Course", minWidth = 110),
        title = reactable::colDef(name = "Title", minWidth = 220, na = "—"),
        campus = reactable::colDef(name = "Campus"),
        n = cedar_count_coldef("Students"),
        share = cedar_percent_coldef(if (is.null(v$major)) "Of this group's students" else "Of the program's students in this group"),
        own = cedar_count_coldef("Of them, majors in the course's department"),
        # The other majors with a plan on file, and those whose plan names the course.
        named = reactable::colDef(
          name = "Other majors whose degree plan names it", align = "right", minWidth = 160, show = plans,
          cell = function(value, index) {
            if (is.na(value) || shown$others[[index]] == 0L) return("—")
            paste(n(value), "of", n(shown$others[[index]]))
          }),
        others = reactable::colDef(show = FALSE)))
    })
    output$method_courses <- renderUI({
      p <- payload(); req(has_students(p), !is.null(p$meta$course_term))
      m <- p$meta
      v <- course_view()
      cedar_method_notes(
        start = paste0("We start with the ", n(past_degree_course_view(p, group = group)$n_students), " students who began ",
                       fmt_term(m$course_term), " in this group, and the courses they took that term. It is the latest fall with grades."),
        count = c(
          "A course counts if the student finished it or withdrew late. A course dropped early does not count.",
          "Courses are listed by the campus that taught them. A course belongs to the department that teaches its subject. A student belongs to the department of their main major.",
          if (isTRUE(m$plans_read)) c(
            paste0("For some programs we have a degree plan on file, the same one Degree Explorer shows. A course is \"named\" in ",
                   "a student's plan if the plan requires it or lists it as one of several choices."),
            paste0("The table divides each course's students into groups that do not overlap. First come the majors in the ",
                   "department that teaches it. Then, among the other majors with a plan on file, come those whose plan ",
                   "names the course. A dash means none of the other majors has a plan on file."))),
        compare = "The small figures beside each bar are the page's other two groups in the same fall.",
        left_out = c(
          paste0("A course taken by fewer than ", m$min_n, " of these students is not listed."),
          paste0("If you choose a program, the list and the bars show only its students, and a course needs ",
                 p$standing$meta$min_major_n, " of them. You can choose a program with at least ", m$min_list,
                 " students in this group that fall."),
          if (isTRUE(m$plans_read)) "Students with no plan on file are in the first two bars and not in the last two."),
        caution = c(
          "We can see what a student took, but not what they still needed. We have registrations and degree plans, and no degree audits.",
          if (isTRUE(m$plans_read)) c(
            paste0("General education and free electives count toward a degree, and no plan names the courses for them. A ",
                   "course that is neither named nor in the student's own department may still have been needed."),
            paste0("Plans use today's course numbers. They name ", n(m$n_plan_codes), " courses, and ", n(m$n_plan_codes_new),
                   " of those had not been taught under that number by ", fmt_term(m$course_term), ". If a course was ",
                   "renumbered and we do not know it yet, students who took it under the old number are not counted as ",
                   "taking a named course."))),
        statistics = "graduation#what-they-took")
    })

    # ── Which programs ───────────────────────────────────────────────────────
    output$program_table <- reactable::renderReactable({
      p <- payload(); req(has_students(p))
      t <- past_degree_group_program_table(p, group)
      if (nrow(t) == 0L) return(nothing("No program has enough students in this group to list."))
      m <- p$meta
      shown <- as.data.frame(t)
      notes <- cedar_chance_notes(shown$beyond)
      shown$beyond <- NULL
      w <- 96
      table(shown, defaultPageSize = 15, searchable = TRUE, defaultSorted = list(share = "desc"), columns = list(
        label = reactable::colDef(name = "Program", minWidth = 200),
        code = reactable::colDef(name = "Code", minWidth = 64),
        n_group = cedar_count_coldef("In this group", minWidth = w),
        n_far = cedar_count_coldef("In any of the three groups", minWidth = w),
        share = cedar_percent_coldef("Share in this group", minWidth = w, sortNALast = TRUE),
        all_share = reactable::colDef(show = FALSE),
        gap_pts = reactable::colDef(
          name = "Against every program", align = "right", minWidth = 120,
          cell = function(value, index) {
            if (is.na(value)) return("—")
            points <- paste(sub("^-", "−", sprintf("%+.1f", value)), "points")
            if (is.na(notes[[index]])) points else htmltools::tagList(points, cedar_card_note(notes[[index]]))
          }),
        chance_pts = cedar_chance_coldef(minWidth = 80),
        n_then = cedar_count_coldef("Students", minWidth = w),
        degree_share = cedar_percent_coldef("Awarded a degree", minWidth = w),
        enrolled_share = cedar_percent_coldef("Still enrolled", minWidth = w),
        gone_share = cedar_percent_coldef("Not enrolled", minWidth = w)),
        columnGroups = list(
          reactable::colGroup(name = paste("Enrolled in", fmt_term(m$latest_term)),
                              columns = c("n_group", "n_far", "share", "gap_pts", "chance_pts")),
          reactable::colGroup(name = if (is.null(m$followed_term)) "A year later" else
                                paste0("A year later (in the group in ", fmt_term(m$followed_term), ")"),
                              columns = c("n_then", "degree_share", "enrolled_share", "gone_share"))))
    })
    output$method_programs <- renderUI({
      p <- payload(); req(has_students(p))
      m <- p$meta
      all <- p$group_programs$groups[p$group_programs$groups$group == group, ]
      cedar_method_notes(
        start = paste0("We start with the students in any of the page's three groups in ", fmt_term(m$latest_term),
                       ", and group them by the main major on record that term."),
        count = c(
          paste0("Share in this group is the number of a program's students in this group, divided by its students in all ",
                 "three. It shows how many of the program's students who are far along are in this group."),
          "Each row is one program code. An online version of a program, or its pre-major, has its own code, so the same name can appear twice.",
          if (is.null(m$followed_term)) "We do not yet have a fall we can follow for a full year." else paste0(
            "\"A year later\" takes the program's students who began ", fmt_term(m$followed_term), " in this group and shows ",
            "where they were the next fall.")),
        compare = c(
          paste0("Across all programs, the share in this group is ", pct(all$share), ". The last column of that part is the ",
                 "program's share minus this one, in percentage points."),
          "The table starts with the largest share. Sorting by the number of students would put the largest programs first.",
          paste(cedar_gap_chance_note(), "A program is one of every program, so its range is a little wider than it needs to be.")),
        left_out = c(
          paste0("A program is listed if it has at least ", m$min_list, " students in this group. Another ",
                 n(all$n_majors_unlisted), " programs, with ", n(all$n_students_unlisted), " of the group's ", n(all$n_group),
                 " students, are not listed. A share needs at least ", m$min_n, " students."),
          "Students whose credits we cannot add up are not counted in any program."),
        statistics = "graduation#programs")
    })
  })
}
