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
      div(class = "finding-card-row",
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
      tags$ul(
        tags$li(paste0("Students enrolled in ", fmt_term(m$latest_term), " with no degree, in this group by the ",
                       "credits they began the term with: ", graduation_group_words(group), ".")),
        tags$li(paste0("Brought from elsewhere is credit earned at other institutions (transfer, test and dual ",
                       "credit); earned here is every course passed here with a grade that earns credit; attempted ",
                       "and not earned is the rest of what they attempted: courses here that earned no credit, and ",
                       "credit attempted elsewhere that was not earned. A course dropped here, early or late, is not ",
                       "attempted credit. Each is the average of the students counted; attempted and not earned is ",
                       "averaged over the ", n(src$n_attempted), " with their attempted credit from elsewhere on record.")),
        tags$li(paste0("On the credits from here alone counts the students whose credits ", row$basis,
                       " at this university, before the term began, already reach ", row$line,
                       if (attempted) ": they would be past the aid limit had they brought nothing." else
                         ": they would be at the line had they brought nothing.",
                       " The others are in the group only because of credit they brought.")),
        tags$li(if (is.null(m$followed_term)) "No fall can be followed for a year yet." else paste0(
          "A year later reads the students who began ", fmt_term(m$followed_term), " in this group, the latest ",
          "fall whose next fall is settled with its degrees posted, by how much credit they had brought. The bar ",
          "is the share not enrolled a year later with no degree; a student who finished elsewhere is not known ",
          "to have and counts as not enrolled. A bar needs ", m$min_n, " students.")),
        tags$li(paste0("Not counted, because their credits cannot be read: ", n(m$n_not_readable), " students ",
                       "enrolled that fall whose record began before the class lists or whose credit from elsewhere ",
                       "is not on record yet. The students who have been here longest are among them, so each ",
                       "count is a floor, and the students who brought nothing are those who started here since ",
                       "the class lists began.")))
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
      tags$ul(
        tags$li(paste0("The ", n(past_degree_course_view(p, group = group)$n_students), " students who began ",
                       fmt_term(m$course_term), " in this group: the latest fall with posted grades. A course ",
                       "counts if they finished it or withdrew late; a course dropped early does not. The figures ",
                       "beside each bar are the page's other two groups that fall.")),
        tags$li(paste0("Courses are listed by the campus that taught them. A course's department is the one its ",
                       "subject belongs to; a student's is their primary major's.")),
        if (isTRUE(m$plans_read)) tags$li(paste0(
          "A degree plan is on file for some programs only (Degree Explorer's). For a student in one, a course ",
          "is named in their plan when the plan requires it or lists it as one option of a choice. General ",
          "education and free electives count toward a degree and no plan names their courses, so a course that ",
          "is neither named nor in the student's own department may still have been needed. A student with no ",
          "plan on file is in the first two bars and in neither of the last two.")),
        if (isTRUE(m$plans_read)) tags$li(paste0(
          "The table counts a course's students in parts that do not overlap: the majors in the course's own ",
          "department, then, of the other majors with a degree plan on file, those whose plan names the ",
          "course (a dash where no other major has a plan on file).")),
        if (isTRUE(m$plans_read)) tags$li(paste0(
          "A plan names a course by its present number. The plans on file name ", n(m$n_plan_codes),
          " courses, and ", n(m$n_plan_codes_new), " of them had not been taught under that number by ",
          fmt_term(m$course_term), ": a course renumbered since, where the renumbering is not yet on record, is ",
          "not counted as named under the number a student took it by. For a course in the student's own ",
          "department this changes no bar.")),
        tags$li(paste0("A course taken by fewer than ", m$min_n, " of these students is not listed. With a ",
                       "program chosen, the list and the bars are that program's students alone (its primary ",
                       "major that fall), and a course needs ", p$standing$meta$min_major_n, " of them. The ",
                       "programs offered have ", m$min_list, " students or more in this group that fall.")),
        tags$li("What a student took is not what they were required to take: the data holds registrations and degree plans, not degree audits."))
    })

    # ── Which programs ───────────────────────────────────────────────────────
    output$program_table <- reactable::renderReactable({
      p <- payload(); req(has_students(p))
      t <- past_degree_group_program_table(p, group)
      if (nrow(t) == 0L) return(nothing("No program has enough students in this group to list."))
      m <- p$meta
      shown <- as.data.frame(t)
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
          cell = function(value) if (is.na(value)) "—" else paste(sub("^-", "−", sprintf("%+.1f", value)), "points")),
        n_then = cedar_count_coldef("Students", minWidth = w),
        degree_share = cedar_percent_coldef("Awarded a degree", minWidth = w),
        enrolled_share = cedar_percent_coldef("Still enrolled", minWidth = w),
        gone_share = cedar_percent_coldef("Not enrolled", minWidth = w)),
        columnGroups = list(
          reactable::colGroup(name = paste("Enrolled in", fmt_term(m$latest_term)),
                              columns = c("n_group", "n_far", "share", "gap_pts")),
          reactable::colGroup(name = if (is.null(m$followed_term)) "A year later" else
                                paste0("A year later (in the group in ", fmt_term(m$followed_term), ")"),
                              columns = c("n_then", "degree_share", "enrolled_share", "gone_share"))))
    })
    output$method_programs <- renderUI({
      p <- payload(); req(has_students(p))
      m <- p$meta
      all <- p$group_programs$groups[p$group_programs$groups$group == group, ]
      tags$ul(
        tags$li(paste0("A program is a major code, so two codes that share a name are two rows (an online program, ",
                       "or a pre-major, beside the main one). A student is counted under the primary major on ",
                       "record that term.")),
        tags$li(paste0("Share in this group is the program's students in this group, of its students in any of ",
                       "the page's three groups in ", fmt_term(m$latest_term), ": of a program's students who are ",
                       "far along, how many are here. It needs ", m$min_n, " students in the three to show. ",
                       "Across every program the share is ", pct(all$share), "; against every program is the ",
                       "program's share less that, in points.")),
        tags$li("The table opens with the largest share first; any column sorts it. Ranked by students it would list the largest programs."),
        tags$li(if (is.null(m$followed_term)) "No fall can be followed for a year yet." else paste0(
          "A year later reads the program's students who began ", fmt_term(m$followed_term), " in this group",
          ": the latest fall whose next fall is settled with its degrees posted. It needs ", m$min_n,
          " students to show.")),
        tags$li(paste0("Listed: a program with ", m$min_list, " students in this group. ", n(all$n_majors_unlisted),
                       " more programs hold ", n(all$n_students_unlisted), " of the group's ", n(all$n_group),
                       " students. Students whose credits cannot be read are in no program's count.")))
    })
  })
}
