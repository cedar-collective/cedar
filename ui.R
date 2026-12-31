# ============================================================================
# UI Definition for Cedar Analytics Application
# ============================================================================
#
# DEPENDENCIES (loaded via global.R):
#   - data_objects[["cedar_sections"]]  - Course sections (DESRs)
#   - data_objects[["cedar_registrations"]]  - Student enrollments (class lists)
#   - data_objects[["cedar_programs"]]  - Student programs (academic studies)
#   - data_objects[["cedar_degrees"]]   - Degree completions
#
# DATA MODEL: CEDAR (lowercase column names, no backticks)
#   - All data uses CEDAR naming conventions (e.g., campus, department, term)
#   - No legacy column names (e.g., CAMP, DEPT, TERM)
#
# ============================================================================

# Convenience variables for UI (all from data_objects loaded in global.R)
cedar_sections <- data_objects[["cedar_sections"]]
cedar_registrations <- data_objects[["cedar_registrations"]]
cedar_programs <- data_objects[["cedar_programs"]]
cedar_degrees <- data_objects[["cedar_degrees"]]

# Helper: named vector of dept choices (dept_name → dept_code) for selectizeInput dropdowns.
# Source: units.csv, read off data_objects[["cedar_dims"]] (unit_names()).
.dept_choices <- local({
  # Restrict to departments with sections at main academic campuses (ABQ + EA).
  # This excludes branch-campus-only vocational/continuing-ed units (e.g., ADOB/Adobe)
  # that clutter the list for main-campus users. Branch campus departments are still
  # accessible on the dashboard when a branch campus is explicitly selected.
  main_campus_codes <- c("ABQ", "EA")
  main_campus_depts <- unique(cedar_sections$department[
    !is.na(cedar_sections$department) &
    cedar_sections$department != "" &
    cedar_sections$campus %in% main_campus_codes
  ])
  # Named through units.csv: a department on a section is a unit the files
  # name, so every choice has a name (ADR-001 step 3).
  lkp <- unit_names(data_objects[["cedar_dims"]])
  lkp <- lkp[lkp$dept_code %in% main_campus_depts, ]
  lkp <- lkp[order(lkp$dept_name), ]
  setNames(lkp$dept_code, lkp$dept_name)
})

# A page's card on Home: a link card with its icon, a stripe and an arrow. Its
# title is a span, not a heading: the grid's own heading names the group.
cedar_home_card <- function(title, text, href, icon_name, meta = NULL) {
  cedar_link_card(
    cedar_link_card_title(title),
    cedar_link_card_text(text),
    if (!is.null(meta)) cedar_link_card_meta(meta),
    href = href, icon = icon_name, arrow = TRUE, stripe = TRUE
  )
}

# Evergreen "Feature Spotlight" bar. Unlike What's New, this is not release
# history; it rotates useful corners of the app that users may not notice.
cedar_home_feature_spotlight <- function(spotlights) {
  if (is.null(spotlights) || length(spotlights) == 0) return(NULL)
  spotlight_items <- if (!is.null(spotlights$title)) list(spotlights) else spotlights

  links <- lapply(seq_along(spotlight_items), function(i) {
    spotlight <- spotlight_items[[i]]
    href <- if (!is.null(spotlight$tab)) paste0("?tab=", spotlight$tab) else "?tab=changelog"
    cta <- spotlight$cta %||% "Open feature"
    # One shown at a time: cedar_home_rotation_script() turns them by the
    # cedar-spotlight-link hook.
    cedar_link_card(
      cedar_card_eyebrow("Feature Spotlight"),
      cedar_link_card_title(spotlight$title %||% "Try this feature"),
      cedar_link_card_text(spotlight$text %||% ""),
      href = href, icon = spotlight$icon %||% "star", arrow = cta, stripe = TRUE,
      hook = c("cedar-spotlight-link", if (i > 1) "is-hidden")
    )
  })

  tags$section(class = "cedar-home-spotlight", links)
}

# Home's featured questions (config/home_questions.yml, validated by
# load_home_questions()): each a link to the page that answers it, under the
# topic it is about. A list, because that is what it is to a screen
# reader; the questions are spans, since a heading for each would bury the
# page's own. Over the list, one question that has a description stands in a
# wide box: every such question is drawn there and in the list, and
# cedar_home_rotation_script() shows one of them in the box, a different one
# each visit, and hides that one in the list.
cedar_home_questions <- function(questions) {
  can_feature <- home_question_can_feature(questions)
  first <- which(can_feature)[[1]]

  features <- lapply(which(can_feature), function(i) {
    entry <- questions[[i]]
    cedar_link_card(
      cedar_card_eyebrow("Featured question", entry[["topic"]]),
      cedar_link_card_title(entry[["question"]]),
      cedar_link_card_text(entry[["description"]]),
      cedar_link_card_meta(paste("Opens", CEDAR_TAB_SLUGS[[entry[["tab"]]]]), icon("arrow-right")),
      href = home_question_href(entry), stripe = TRUE, feature = TRUE,
      hook = c("cedar-home-feature", if (i != first) "is-hidden"),
      attrs = list(`data-question` = i, `data-words` = entry[["question"]])
    )
  })

  items <- lapply(seq_along(questions), function(i) {
    entry <- questions[[i]]
    tags$li(
      class = if (i == first) "is-hidden",
      `data-question` = i,
      cedar_link_card(
        cedar_card_eyebrow(entry[["topic"]]),
        cedar_link_card_title(entry[["question"]]),
        href = home_question_href(entry)
      )
    )
  })

  tags$section(
    class = "cedar-home-section cedar-home-questions",
    tags$h2("Questions CEDAR Can Help Answer"),
    tags$p(class = "cedar-home-questions-lead", "Each one opens the page that answers it."),
    features,
    tags$ul(class = "cedar-home-questions-list", items)
  )
}

cedar_home_rotation_script <- function() {
  tags$script(HTML("
    document.addEventListener('DOMContentLoaded', function() {
      function shuffleIndexes(count) {
        var indexes = Array.from({ length: count }, function(_, i) { return i; });
        for (var i = indexes.length - 1; i > 0; i--) {
          var j = Math.floor(Math.random() * (i + 1));
          var tmp = indexes[i];
          indexes[i] = indexes[j];
          indexes[j] = tmp;
        }
        return indexes;
      }

      function showRandomSubset(items, limit) {
        if (!items.length || items.length <= limit) return;
        var visible = shuffleIndexes(items.length).slice(0, limit);
        items.forEach(function(item, idx) {
          item.classList.toggle('is-hidden', visible.indexOf(idx) === -1);
        });
      }

      function rotateSpotlight(section) {
        var items = Array.prototype.slice.call(section.querySelectorAll('.cedar-spotlight-link'));
        if (items.length <= 1) return;
        var active = Math.floor(Math.random() * items.length);

        function show(index) {
          items.forEach(function(item, idx) {
            item.classList.toggle('is-hidden', idx !== index);
          });
        }

        show(active);
        window.setInterval(function() {
          active = (active + 1 + Math.floor(Math.random() * (items.length - 1))) % items.length;
          show(active);
        }, 16000);
      }

      // The wide question box: the question after the one this browser saw
      // last (kept by its words, so an edited list still finds its place), any
      // of them on a first visit. It stays put while the page is open.
      function featureQuestion(section) {
        var KEY = 'cedar-home-feature';
        var boxes = Array.prototype.slice.call(section.querySelectorAll('.cedar-home-feature'));
        if (!boxes.length) return;
        var words = boxes.map(function(box) { return box.getAttribute('data-words'); });
        var last = null;
        try { last = window.localStorage.getItem(KEY); } catch (e) { /* storage blocked: any of them */ }
        var seen = words.indexOf(last);
        var next = seen === -1 ? Math.floor(Math.random() * boxes.length) : (seen + 1) % boxes.length;
        var shown = boxes[next].getAttribute('data-question');
        boxes.forEach(function(box, i) { box.classList.toggle('is-hidden', i !== next); });
        section.querySelectorAll('.cedar-home-questions-list > li').forEach(function(item) {
          item.classList.toggle('is-hidden', item.getAttribute('data-question') === shown);
        });
        try { window.localStorage.setItem(KEY, words[next]); } catch (e) { /* this visit only */ }
      }

      document.querySelectorAll('.cedar-home-questions').forEach(featureQuestion);
      document.querySelectorAll('.cedar-home-spotlight').forEach(rotateSpotlight);
      document.querySelectorAll('.cedar-home-whatsnew').forEach(function(section) {
        var highlightLimit = parseInt(section.getAttribute('data-highlight-limit') || '4', 10);
        var chipLimit = parseInt(section.getAttribute('data-chip-limit') || '6', 10);
        var cards = Array.prototype.slice.call(section.querySelectorAll('.cedar-whatsnew-item'));
        var chips = Array.prototype.slice.call(section.querySelectorAll('.cedar-whatsnew-chip'));

        showRandomSubset(cards, highlightLimit);
        showRandomSubset(chips, chipLimit);
        window.setInterval(function() { showRandomSubset(cards, highlightLimit); }, 22000);
        window.setInterval(function() { showRandomSubset(chips, chipLimit); }, 18000);
      });
    });
  "))
}

# Bottom-of-home "What's New" strip. Two tiers, pulled from config/changelog.yml:
#   - `highlights` render as big feature cards (icon + date + title + blurb)
#   - `improvements` render as a skinny row of title-only chips below them
# The hierarchy keeps "new feature" visually distinct from "steady improvement"
# while keeping both separate from the detailed entries on the Changelog tab.
cedar_home_whatsnew <- function(highlights, improvements = list(),
                                highlight_limit = 4, improvement_limit = 6) {
  if (length(highlights) == 0) return(NULL)

  cards <- lapply(seq_along(highlights), function(i) {
    h <- highlights[[i]]
    href <- if (!is.null(h$tab)) paste0("?tab=", h$tab) else "?tab=changelog"
    # cedar_home_rotation_script() shows a few at a time by the
    # cedar-whatsnew-item hook.
    cedar_link_card(
      cedar_card_eyebrow(format(as.Date(h$date), "%b %Y")),
      cedar_link_card_title(h$title),
      cedar_link_card_text(h$text),
      href = href, icon = h$icon %||% "star",
      hook = c("cedar-whatsnew-item", if (i > highlight_limit) "is-hidden")
    )
  })

  # Skinny "Also improved" row — title-only chips, linked to their tab when one
  # is set, otherwise a static pill (e.g. infrastructure work with no landing tab).
  more <- if (length(improvements) > 0) {
    chips <- lapply(seq_along(improvements), function(i) {
      imp <- improvements[[i]]
      chip_class <- paste(c("cedar-whatsnew-chip", if (i > improvement_limit) "is-hidden"), collapse = " ")
      if (!is.null(imp$tab)) {
        tags$a(class = chip_class, href = paste0("?tab=", imp$tab), imp$title)
      } else {
        tags$span(class = paste(chip_class, "cedar-whatsnew-chip--static"), imp$title)
      }
    })
    div(
      class = "cedar-whatsnew-more",
      tags$span(class = "cedar-whatsnew-more-label", "Also improved"),
      div(class = "cedar-whatsnew-chips", chips)
    )
  }

  tags$section(
    class = "cedar-home-whatsnew",
    `data-highlight-limit` = highlight_limit,
    `data-chip-limit` = improvement_limit,
    div(
      class = "cedar-whatsnew-head",
      div(
        tags$span(class = "cedar-home-kicker", "What's New"),
        tags$h2("Recent features worth a look")
      ),
      tags$a(class = "cedar-whatsnew-all", href = "?tab=changelog",
             "View all updates ", icon("arrow-right"))
    ),
    div(class = "cedar-whatsnew-grid", cards),
    more
  )
}

cedar_home_ui <- function() {
  div(
    class = "cedar-home",
    div(
      class = "cedar-home-intro",
      div(
        class = "cedar-home-intro-copy",
        tags$span(class = "cedar-home-kicker", "CEDAR Analytics"),
        tags$h1("A clearer view of courses, programs, and student pathways"),
        tags$p(
          "CEDAR brings enrollment, program, course, and outcome data into one workspace ",
          "so departments can move from a question to a defensible next step."
        )
      ),
      div(
        class = "cedar-home-values",
        tags$span("Core values"),
        div(class = "cedar-home-value", icon("eye"), "Transparency"),
        div(class = "cedar-home-value", icon("universal-access"), "Accessibility"),
        div(class = "cedar-home-value", icon("clipboard-check"), "Practicality")
      )
    ),

    cedar_home_questions(load_home_questions()),

    # The start page (www/cedar-navigation.js fills the status line).
    div(
      class = "cedar-home-startpage",
      icon("house"),
      div(
        tags$strong("Start where you work. "),
        "Open the page you use most, such as your department's dashboard, choose the link button ",
        icon("link"), " beside its filters, then ", HTML("<em>Make this my start page</em>."),
        " CEDAR will open there in this browser, and the CEDAR name at the top always brings you back here. ",
        tags$span(id = "cedar_start_page_status", class = "text-note"),
        tags$button(id = "cedar_start_page_clear", type = "button", hidden = NA,
                    class = "btn btn-link btn-sm cedar-start-page-clear", "Clear start page")
      )
    ),

    tags$section(
      class = "cedar-home-section",
      tags$h2("Colleges and Departments"),
      div(
        class = "cedar-home-grid cedar-home-grid--top",
        cedar_home_card(
          "College",
          "The courses that look unusual in one term, for every college or for one, and one college's trends.",
          "?tab=college",
          "building-columns",
          "Useful during registration and schedule planning."
        ),
        cedar_home_card(
          "Dept Dashboard",
          "A department's enrollment, courses and students in one term.",
          "?tab=dept-dashboard",
          "compass",
          "Start here for a quick departmental read."
        ),
        cedar_home_card(
          "Dept Trends",
          "Longer-term patterns for department headcount, credit hours, degrees, and course demand.",
          "?tab=dept-trends",
          "chart-area",
          "Use when the question is changing over time."
        )
      )
    ),

    tags$section(
      class = "cedar-home-section",
      tags$h2("Courses"),
      div(
        class = "cedar-home-grid cedar-home-grid--top",
        cedar_home_card(
          "Course Dynamics",
          "Enrollment trends, student flows, grade distributions, and outcomes for a single course.",
          "?tab=course-dynamics",
          "chart-line",
          "Best for course-level questions."
        ),
        cedar_home_card(
          "Open Seats",
          "Find courses with available seats across selected terms and units.",
          "?tab=open-seats",
          "chair"
        ),
        cedar_home_card(
          "Waitlists",
          "Course waitlist demand by term, campus, level, department, and part of term.",
          "?tab=waitlists",
          "clipboard-list"
        ),
        cedar_home_card(
          "Projections",
          "Sections to plan for each course next term, the registrations they are sized for, and how close past forecasts came.",
          "?tab=projections",
          "bullseye"
        ),
        cedar_home_card(
          "Drops",
          "How many registrations end in an early drop or a late withdrawal each term, and in which colleges, course levels and section lengths.",
          "?tab=drops",
          "user-minus"
        ),
        cedar_home_card(
          "Low Enrollment",
          "Sections running under the enrollment expected for their level, and scheduled courses that have run small.",
          "?tab=low-enrollment",
          "exclamation-triangle"
        ),
        cedar_home_card(
          "Cancellations",
          "Review canceled courses by term, campus, department, and course level.",
          "?tab=cancellations",
          "ban"
        )
      )
    ),

    tags$section(
      class = "cedar-home-section",
      tags$h2("Pathways"),
      div(
        class = "cedar-home-grid cedar-home-grid--dept",
        cedar_home_card(
          "Student Pathways",
          "Build a student population and examine timing, sequences, roadblocks, major movement, and outcomes.",
          "?tab=pathways",
          "route",
          "Best for curriculum and student-progress questions."
        ),
        cedar_home_card(
          "Degree Explorer",
          "A degree's catalog plan, semester by semester, with each course's prerequisites and enrollment history.",
          "?tab=degree-explorer",
          "graduation-cap",
          "Best for seeing the route a degree lays out."
        )
      )
    ),

    tags$section(
      class = "cedar-home-section",
      tags$h2("Bird's Eye"),
      div(
        class = "cedar-home-grid cedar-home-grid--explore",
        cedar_home_card(
          "Enrollment",
          "Seats and enrollment for the sections you choose, and which courses are growing or shrinking.",
          "?tab=enrollment",
          "table",
          "Best for schedule review and section-level questions."
        ),
        cedar_home_card(
          "Headcount",
          "Program headcount views for majors, minors, certificates, and graduate programs.",
          "?tab=headcount",
          "users"
        ),
        cedar_home_card(
          "Gen Ed",
          "Inspect general-education offerings and fulfillment patterns.",
          "?tab=gen-ed",
          "graduation-cap"
        ),
        cedar_home_card(
          "DFW Rates",
          "How lower-division DFW rates are moving, which courses hold the DFW grades, and where sections disagree.",
          "?tab=dfw-rates",
          "percent"
        ),
        cedar_home_card(
          "Repeated Courses",
          "Which courses students take again after a D, F or W, and how often they pass, for every college or one department.",
          "?tab=repeated-courses",
          "rotate-right"
        ),
        cedar_home_card(
          "Course Formats",
          "How students do in full-term, half-term, online and in-person sections, who takes each and which colleges teach it.",
          "?tab=course-formats",
          "shapes"
        ),
        cedar_home_card(
          "Retention",
          "Whether students come back each semester and keep pace, each entering class from its first semesters on, which warning signs go with not returning, and where a DFW costs the most.",
          "?tab=retention",
          "user-check"
        ),
        cedar_home_card(
          "Graduation",
          "The end of the road: who leaves without a degree and how far along they were, the courses they never passed, and who finishes in the summer.",
          "?tab=graduation",
          "graduation-cap"
        ),
        cedar_home_card(
          "Holds",
          "What each hold code stops, what stood between students and registering when the next term opened, and whether students with a hold came back less often.",
          "?tab=holds",
          "hand"
        )
      )
    ),

    tags$section(
      class = "cedar-home-section",
      tags$h2("Admin Tools"),
      div(
        class = "cedar-home-grid cedar-home-grid--top",
        cedar_home_card(
          "Data & Usage",
          "Review data freshness, mappings, usage patterns, and cache tools.",
          "?tab=data-usage",
          "database",
          "Best for checking source transparency and app health."
        ),
        cedar_home_card(
          "Changelog",
          "See recent feature work, fixes, and release notes inside CEDAR.",
          "?tab=changelog",
          "history"
        )
      )
    ),

    cedar_home_feature_spotlight(load_feature_spotlights()),
    cedar_home_whatsnew(
      # The newest two releases, so a version opened this week still fills the strip.
      get_recent_highlights(max = 12, release_count = 2),
      get_recent_improvements(max = 18, release_count = 2),
      highlight_limit = 4,
      improvement_limit = 6
    ),
    cedar_home_rotation_script()
  )
}


# Define UI for application
ui <- page_navbar(
  id = "main_navbar",  # Add ID to enable tab switching

  tags$head(
    # First, so the page paints in the reader's mode (light or dark).
    cedar_script("cedar-theme.js"),
    cedar_script("cedar-method-dialog.js"),  # "How this is counted" opens as a dialog
    cedar_script("cedar-table-bands.js"),    # a table's column groups are tinted, on every page
    cedar_script("cedar-navigation.js"),
    cedar_script("cedar-session-scope.js"),  # the College chosen on one page, preselected on the next
    cedar_script("cedar-refill.js"),         # a picker keeps its choice when its list is rewritten
    # Switch to the URL-requested tab immediately at DOM-ready, before the Shiny
    # WebSocket connects. This prevents the homepage from showing for 5-7 seconds
    # while Shiny initializes. The server observer still runs later to set filter
    # inputs and trigger autorun.
    tags$script(HTML(sprintf("
      (function() {
        // Generated from CEDAR_TAB_SLUGS (R/trunk/url-state.R) — the single
        // source for the ?tab= vocabulary. Was a hand-maintained copy that
        // drifted from server.R's map.
        window.cedarTabBySlug = %s;
        window.cedarInitialSearch = window.location.search;
        var tabMap = window.cedarTabBySlug;
        var params = new URLSearchParams(window.cedarInitialSearch);
        var tabSlug = (params.get('tab') || '').toLowerCase();
        var tabName = tabMap[tabSlug] || tabSlug;
        if (!tabName) return;
        document.addEventListener('DOMContentLoaded', function() {
          // Top-level panels use .nav-link; panels inside nav_menu() use .dropdown-item.
          // Scope to .navbar so we never accidentally match tab-content panel wrappers.
          var link = document.querySelector('.navbar [data-value=\"' + tabName + '\"]');
          if (link) link.click();

          // Show loading overlay immediately for autorun URLs so users don't
          // watch a blank screen for 4+ seconds while Shiny initializes.
          if (params.get('autorun') === 'true') {
            var overlayMap = %s;
            var oid = overlayMap[tabSlug];
            if (oid) {
              var el = document.getElementById(oid);
              if (el) { el.style.opacity = '1'; el.style.display = 'flex'; }
            }
          }
        });
      })();
    ",
      jsonlite::toJSON(as.list(CEDAR_TAB_SLUGS), auto_unbox = TRUE),
      jsonlite::toJSON(as.list(CEDAR_AUTORUN_OVERLAYS), auto_unbox = TRUE)
    ))),

    # Scroll to top on load — prevents browser autofocus on first input from
    # jumping the page down past the navbar.
    tags$script("document.addEventListener('DOMContentLoaded', function() {
      window.scrollTo(0, 0);
      if (document.activeElement) document.activeElement.blur();
    });"),
    includeCSS("www/cedar-custom.css"),
    includeScript("www/cedar-disconnect.js"),
    
    # Initialize tooltips and localStorage for changelog
    tags$script(HTML("
      $(document).ready(function(){
        $('[data-toggle=\"tooltip\"]').tooltip();
        
        // Re-initialize tooltips when new content is added
        $(document).on('shiny:value', function(event) {
          setTimeout(function() {
            $('[data-toggle=\"tooltip\"]').tooltip();
          }, 100);
        });
        
        // Close any open dropdowns when page loads with URL parameters
        if (window.location.search) {
          setTimeout(function() {
            $('.navbar-nav .dropdown').removeClass('show');
            $('.navbar-nav .dropdown-toggle').removeClass('show').attr('aria-expanded', 'false');
            $('.navbar-nav .dropdown-menu').removeClass('show');
          }, 100);
        }
      });
      
      // Check localStorage for changelog version AFTER Shiny is connected
      $(document).on('shiny:connected', function(event) {
        console.log('[CEDAR] Shiny connected, checking localStorage for version');
        var seenVersion = localStorage.getItem('cedar_changelog_version');
        console.log('[CEDAR] localStorage cedar_changelog_version:', seenVersion);
        
        // Always send the seen version to server for comparison
        // Server will decide if modal should show based on current version
        Shiny.setInputValue('cedar_last_seen_version', seenVersion || 'none', {priority: 'event'});
        console.log('[CEDAR] Sent last seen version to server:', seenVersion || 'none');
      });
      
      // Register custom message handler to update version when user sees modal
      $(document).ready(function() {
        Shiny.addCustomMessageHandler('cedar_mark_changelog_version', function(message) {
          console.log('[CEDAR] Received message to mark changelog version:', message.version);
          localStorage.setItem('cedar_changelog_version', message.version);
          console.log('[CEDAR] localStorage version set to:', message.version);
        });

        // Force one or more values into a server-side selectize input (which won't
        // display selected values whose options it hasn't loaded yet). Adds each
        // option and selects it via the selectize API. msg.value may be a scalar
        // (single/cross-tab nav) or an array (multi-select URL restore).
        // Shiny configures selectize with labelField:'label', so the option MUST
        // carry a 'label' -- without it the item template renders escape(undefined),
        // i.e. the literal text undefined. 'text' is kept for plain selectize.
        Shiny.addCustomMessageHandler('selectize_set_value', function(msg) {
          if (!msg || msg.value == null || msg.value === '') return;
          var el = document.getElementById(msg.id);
          if (el && el.selectize) {
            var vals = Array.isArray(msg.value) ? msg.value : [msg.value];
            vals.forEach(function(v) {
              el.selectize.addOption({value: v, label: String(v), text: String(v)});
            });
            el.selectize.setValue(msg.value, false);
          }
        });

        // Generic copy-URL handler: msg = { queryStr, buttonId }
        // Used by enrollment, regstats, seatfinder, and any future tab.
        Shiny.addCustomMessageHandler('copy_cedar_url', function(msg) {
          var url = window.location.origin + window.location.pathname + '?' + msg.queryStr;
          var btn = msg.buttonId ? document.getElementById(msg.buttonId) : null;
          function flash() {
            if (!btn) return;
            var icon = btn.querySelector('i');
            var savedClass = icon ? icon.className : '';
            btn.classList.add('btn-success');
            btn.classList.remove('btn-outline-secondary');
            if (icon) icon.className = 'fa fa-check';
            setTimeout(function() {
              btn.classList.remove('btn-success');
              btn.classList.add('btn-outline-secondary');
              if (icon) icon.className = savedClass;
            }, 1500);
          }
          // 'Make this my start page': kept in this browser, read by
          // www/cedar-navigation.js when CEDAR opens with no page in its address.
          if (msg.action === 'home') {
            try {
              localStorage.setItem('cedar-start-page', JSON.stringify({ query: msg.queryStr, label: msg.label || '' }));
              flash();
              if (window.cedarShowStartPage) window.cedarShowStartPage();
            } catch (e) { /* storage blocked: nothing kept */ }
            return;
          }
          if (navigator.clipboard && window.isSecureContext) {
            navigator.clipboard.writeText(url).then(flash);
          } else {
            var el = document.createElement('textarea');
            el.value = url;
            el.style.cssText = 'position:fixed;opacity:0';
            document.body.appendChild(el);
            el.select();
            try { document.execCommand('copy'); flash(); } catch(e) {}
            document.body.removeChild(el);
          }
        });

        // Update the address bar without a page load: msg = { queryStr, push }.
        // push=true adds a history entry (Back returns to the prior view); otherwise
        // it annotates the current entry via replaceState. Mirrors copy_cedar_url's
        // URL shape so back-button state and copied links stay in sync.
        Shiny.addCustomMessageHandler('cedar_set_url', function(msg) {
          var url = window.location.pathname + '?' + msg.queryStr + window.location.hash;
          if (msg.push) history.pushState({}, '', url);
          else          history.replaceState({}, '', url);
          // Remember the waitlist course/term now on screen so popstate can skip a
          // redundant re-run when Back/Forward lands on an already-rendered view.
          var q = new URLSearchParams(msg.queryStr);
          if ((q.get('tab') || '') === 'waitlists') {
            window.cedarWlRendered = {course: q.get('course') || '', term: q.get('term') || ''};
          }
        });

        // Waitlist course drill-down (called from the table links in waitlist.R).
        // Filters the Waitlists table by a course AND records the step in history so
        // Back returns to the full list instead of leaving CEDAR. Only pushes an entry
        // when already ON the Waitlists tab — cross-tab jumps (e.g. from Regstats) let
        // the tab-switch handler's push stand so Back returns to the originating tab.
        // The popstate handler below re-syncs the table when Back/Forward is used.
        window.cedarWaitlistDrill = function(course, term) {
          try {
            var active = document.querySelector('.navbar [data-value].active, .navbar [data-value][aria-selected=true]');
            if (active && active.getAttribute('data-value') === 'Waitlists') {
              var cur = new URLSearchParams(window.location.search);
              if ((cur.get('course') || '') !== course) {      // skip re-drilling the same course
                var qs = 'tab=waitlists' + (term ? '&term=' + encodeURIComponent(term) : '')
                       + '&course=' + encodeURIComponent(course);
                history.pushState({tab: 'waitlists'}, '',
                  window.location.pathname + '?' + qs + window.location.hash);
              }
            }
          } catch (e) {}
          window.cedarWlRendered = {course: course || '', term: term || ''};
          Shiny.setInputValue('waitlist-wl_navigate',
            {course: course || '', term: term || ''}, {priority: 'event'});
        };

        // After any tab activation (manual or programmatic), close open navbar dropdowns.
        // Runs on shown.bs.tab so it fires after Bootstrap finishes its own activation sequence.
        document.addEventListener('shown.bs.tab', function() {
          $('.navbar-nav .dropdown').removeClass('show');
          $('.navbar-nav .dropdown-toggle').removeClass('show').attr('aria-expanded', 'false');
          $('.navbar-nav .dropdown-menu').removeClass('show');
        });

        // ── Sync ?tab= with the active top-level nav tab, with history ───────
        // The DOMContentLoaded tabMap script (top of <head>) restores a tab on
        // load; this drives the address bar afterwards. Each tab change pushes a
        // history entry so the browser Back/Forward buttons move between tabs —
        // e.g. the waitlist link in Regstats lands on Waitlists, and Back returns
        // to Regstats (its state is intact since it is all one Shiny session).
        (function() {
          var tabBySlug = window.cedarTabBySlug || {};
          var slugByTab = {};
          Object.keys(tabBySlug).forEach(function(slug) {
            var tab = tabBySlug[slug];
            if (!slugByTab[tab]) slugByTab[tab] = slug;
          });

          var ready = false;       // true after Shiny connects
          var suppress = false;    // true while activating a tab from Back/Forward (don't re-push)

          function urlTab() { return new URLSearchParams(window.location.search).get('tab'); }
          function activeSlug() {
            var el = document.querySelector('.navbar [data-value].active, .navbar [data-value][aria-selected=true]');
            return el ? slugByTab[el.getAttribute('data-value')] : null;
          }

          // Hold off until Shiny connects so the server reads any deep-link params
          // (filters, autorun) from the original URL first. Then ensure the first
          // history entry carries a tab so Back always has somewhere to land.
          $(document).on('shiny:connected', function() {
            ready = true;
            if (!urlTab()) {
              var slug = activeSlug();
              if (slug) history.replaceState({tab: slug}, '',
                window.location.pathname + '?tab=' + slug + window.location.hash);
            }
          });

          // A top-level tab became active (manual click or programmatic, e.g. the
          // Regstats waitlist link) → push it onto history, unless this activation
          // was itself driven by a Back/Forward navigation.
          document.addEventListener('shown.bs.tab', function(e) {
            var link = e.target;
            if (!link || !link.closest || !link.closest('.navbar')) return;  // top-level only
            if (suppress) { suppress = false; return; }                      // came from popstate
            if (!ready) return;                                              // load-time switch
            var slug = slugByTab[link.getAttribute('data-value')];
            if (!slug || urlTab() === slug) return;
            history.pushState({tab: slug}, '',
              window.location.pathname + '?tab=' + slug + window.location.hash);
          });

          // Back/Forward changed the URL → activate the matching tab without pushing,
          // then (Waitlists only) re-sync the table to the URL's course/term so moving
          // between the full list and a course filter also works via Back/Forward.
          window.addEventListener('popstate', function() {
            var slug = (urlTab() || '').toLowerCase();
            var tabName = tabBySlug[slug];
            if (!tabName) return;
            var link = document.querySelector('.navbar [data-value=\"' + tabName + '\"]');
            if (!link) return;
            suppress = true;
            link.click();
            setTimeout(function() { suppress = false; }, 500);  // backstop if shown.bs.tab never fires
            if (slug === 'waitlists') {
              var p = new URLSearchParams(window.location.search);
              var course = p.get('course') || '', term = p.get('term') || '';
              var r = window.cedarWlRendered;
              var already = r && r.course === course && r.term === term;
              if ((course || term) && !already) {   // annotated entry, not already shown — rebuild it
                window.cedarWlRendered = {course: course, term: term};
                Shiny.setInputValue('waitlist-wl_navigate',
                  {course: course, term: term}, {priority: 'event'});
              }
            }
          });
        })();

        // Start the one shared link controller only after every custom message
        // handler above exists. Capture the original search string before any
        // history synchronization can rewrite it.
        function bootstrapCedarLink() {
          if (window.cedarLinkBootstrapped) return;
          window.cedarLinkBootstrapped = true;
          Shiny.setInputValue('cedar_link_bootstrap', {
            search: window.cedarInitialSearch || '',
            nonce: Date.now()
          }, {priority: 'event'});
        }
        $(document).one('shiny:connected.cedar-links', bootstrapCedarLink);
        if (Shiny.shinyapp && typeof Shiny.shinyapp.isConnected === 'function' &&
            Shiny.shinyapp.isConnected()) {
          bootstrapCedarLink();
        }
      });
    "))
  ),
  
  # The title is the way home: it clicks the Home tab's link, which stays in
  # the page (hidden by CSS) so URL state, history and the tests still find
  # every tab by its data-value (www/cedar-navigation.js).
  title = tags$a(class = "cedar-brand-home", href = "?tab=home", title = "CEDAR home", "CEDAR"),
  window_title = "CEDAR",
  header = tagList(
    # One line for every reader, when there is one (config/announcement.yml).
    cedar_announcement_strip(load_announcement()),
    if (isTRUE(get0("cedar_demo", ifnotfound = FALSE))) {
      div(id = "cedar_demo_banner", class = "alert alert-warning", role = "note",
        strong("Synthetic data — development only. "),
        paste0("These invented records are not institutional results. Demo current term: ",
               term_code_to_str(cedar_current_term), "."))
    }
  ),
  #fixed = FALSE,

  footer = NULL,



############################
# EXPLORE YOUR UNIT PANEL
############################

nav_panel(
  title = "Home",
  value = "Home",
  icon = icon("home"),
  cedar_home_ui()
),

# One college beside the university: the students in its majors and the
# courses it teaches (R/modules/college.R).
nav_panel(
  title = "College",
  icon = icon("building-columns"),
  collegeUI("college", cedar_college_page_choices, cedar_this_term_settings)
),

# Departments menu: one department's current term (Dept Dashboard) and its
# longer record (Dept Trends). The tab values are unchanged, so every ?tab=
# link still opens its page.
nav_menu(
  title = "Departments",
  icon  = icon("sitemap"),

nav_panel(
  title = "Dept Dashboard",
  icon = icon("compass"),

  {
    # Use campus codes from cedar_sections — these match the campus column in
    # cedar_registrations and cedar_sections used by the dashboard filters.
    campus_vals <- sort(unique(cedar_sections$campus[
      !is.na(cedar_sections$campus) & cedar_sections$campus != ""]))
    # Default to ABQ (main campus) + EA (online).
    default_campus <- campus_vals[grepl("^ABQ$|^Main$|Albuquer|^EA$|^Online$", campus_vals,
                                        ignore.case = TRUE)]
    if (length(default_campus) == 0) default_campus <- ""

    # Term picker: concrete term codes only (no term_type aggregation — this is a
    # single-semester dashboard). Newest first; defaults to cedar_default_term.
    # Labels via term_code_to_str ("Fall 2025"); values are the integer term codes.
    dashboard_term_vals <- sort(unique(cedar_sections$term[
      !is.na(cedar_sections$term)]), decreasing = TRUE)
    dashboard_term_choices <- stats::setNames(
      dashboard_term_vals,
      vapply(dashboard_term_vals, term_code_to_str, character(1)))
    dashboard_default_term <- resolve_default_term_choice(
      dashboard_term_vals,
      default_term = if (exists("cedar_default_term")) cedar_default_term else NULL,
      fallback_term = if (exists("cedar_current_term")) cedar_current_term else NULL
    )

    dept_selector_bar(
      title = "Dept Dashboard",
      subtitle = "One term at a glance: a department's students, how its courses compare with recent terms, and what may need review.",
      campus_input = selectizeInput(
        inputId   = "dashboard_campus",
        label     = "Campus",
        multiple  = TRUE,
        choices   = campus_vals,
        selected  = default_campus
      ),
      dept_input = selectizeInput(
        inputId  = "dashboard_dept",
        label    = "Department",
        multiple = FALSE,
        choices  = c("Select a department..." = "", .dept_choices),
        selected = ""
      ),
      term_input = selectInput(
        inputId  = "dashboard_term",
        label    = "Term",
        multiple = FALSE,
        choices  = dashboard_term_choices,
        selected = dashboard_default_term
      ),
      actions = filter_actions(
        cedar_requires(actionButton("dashboard_button",
                     label = "Gather Data",
                     class = "btn-primary",
                     icon  = icon("sync-alt")),
          "dashboard_dept", "Choose a department first"),
        cedar_link_menu("dashboard_copy_url")
      ),
      scope_output = uiOutput("dashboard_program_info")
    )
  },

  cedar_loading_overlay("dashboard", run_button = NULL,
    trigger_input = "dashboard_button",
    emoji = "\U0001f332", report_type = "dept_dashboard", fresh_default = 20,
    cached_default = 2,

    # Placeholder shown before a department is selected. Uses the shared
    # empty_state() so the app's first screen reads like every other tab's
    # pre-run state instead of rendering an empty div.
    conditionalPanel(
      condition = "input.dashboard_dept == ''",
      empty_state("Select a department, then click Gather Data to load its dashboard.")
    ),

    # Dashboard content — shown only after Gather Data has loaded the current filters
    conditionalPanel(
      condition = "output.dashboard_has_loaded_data == 'true'",

    dashboard_section(
      "Students",
      "How many students hold the department's majors in the term chosen above, against the same term 1, 3 and 6 years earlier. Majors are counted on every campus; the Campus filter applies to the courses below.",
      method = tagList(
        cedar_method_notes(
          count = cedar_definition_plain("dashboard-headcount"),
          compare = "We compare the chosen term with the same term one, three and six years ago. Fall is compared with fall, and spring with spring.",
          statistics = "enrollment#majors", definition = "dashboard-headcount"),
        uiOutput("dashboard_headcount_scope")),
      uiOutput("dashboard_headcount_cards"),
      plotly::plotlyOutput("dashboard_headcount_sparkline", height = "220px")
    ),

    thisTermSignalsUI(
      "dashboard_this_term",
      "The department's courses that look unusual in the term chosen above, each course set against its own earlier terms of the same season.",
      concept = "dept-dashboard.this-term", title = "Enrollment Signals"),

    dashboard_section(
      "Credit Hour Shifts",
      "The term's credit hours by course level, against the recent norm for the season.",
      method = cedar_method_notes(
        count = "We add up the credit hours of every student in the department's courses, for each course level, at census (the 15th day of class).",
        compare = "We compare that with the average of the last three terms of the same season. A level is listed when it is at least 25 credit hours, and at least 10%, above or below that average.",
        caution = "The trend over more terms is in Dept Trends, under Course Demand.",
        statistics = "enrollment#credit-hours"),
      uiOutput("dashboard_credit_hour_shifts")
    ),

    dashboard_section(
      "Low Enrollment Review",
      "Every section the department teaches in the term, its students against the target for its course level: sections small enough for a chair or associate dean to review.",
      method = cedar_method_notes(
        start = "We take every section the department is teaching in the chosen term.",
        compare = c(
          "We compare the number of students with the target for that course level, shown in the Target column. Critical, Warning and Watch show how far below the target the section is. They mean the same on the Low Enrollment page.",
          "Rpt is Y when most of the course's earlier terms were also low. Recent History shows its last few terms. C means no section ran that term."),
        left_out = "Sections just above the target are not listed here. The Low Enrollment page has them.",
        statistics = "low-enrollment#sections"),
      uiOutput("dashboard_low_enrollment_review_summary"),
      reactable::reactableOutput("dashboard_low_enrollment_review_table")
    ),

    dashboard_section(
      "Course Activity",
      "The department's courses in the selected term, by course and title against earlier terms: quick flags for new, missing and recurring offerings.",
      fluidRow(
        column(6,
          dashboard_subsection(
            "New Courses",
            "Courses whose number and title have not run before.",
            method = cedar_method_notes(
              count = "A course is new when its number and title together have not run before. For a topics course, each title counts separately, so a new topic under an old number is new.",
              compare = "The slot average is how many students the earlier topics under that number had, on the same campus."),
            uiOutput("dashboard_new_courses"),
            tone = "text-success"
          )
        ),
        column(6,
          dashboard_subsection(
            "Missing vs. Two Years Ago",
            "Courses that ran in the same season two years ago but are not scheduled in the term.",
            uiOutput("dashboard_dormant_courses"),
            tone = "text-amber"
          )
        )
      ),
      dashboard_subsection(
        "Recurring Topics",
        "Topics courses running in the term that have been offered at least twice before under the same course number and title.",
        uiOutput("dashboard_repeated_topics")
      ),
      uiOutput("dashboard_repeats_link")
    ),

    dashboard_section(
      "Audience Shifts",
      "The department's students in the term, grouped by classification, major and second program, each share against the last three terms of the same season: what changed?",
      method = cedar_method_notes(
        count = "We work out what share of the department's students are in each group in the chosen term, such as a classification, a major or a second program.",
        compare = "We compare each share with its average over the last three terms of the same season. A share is listed when it is at least 10 percentage points away.",
        left_out = "Groups with too few students are not listed, because their shares move a lot by chance.",
        caution = "We do not test these changes. The full detail is in Dept Trends, under Course Demand."),
      uiOutput("dashboard_composition_shifts")
    )

    ) # end conditionalPanel (dept selected)
  ) # end position:relative wrapper
), # end Explore Your Unit nav_panel

############################
# DEPARTMENT TRENDS PANEL
############################

nav_panel(
  title = "Dept Trends",
  icon = icon("chart-line"),
  deptTrendsUI("dept_trends", cedar_sections, .dept_choices, cedar_current_term)
) # end department trends nav_panel
), # end Departments nav_menu


# Courses menu — everything looked up by course or section: one course's
# history (Course Dynamics), courses taken together (Course Pairs), the
# courses students drop (Drops), the term being registered for (Regstats, Open
# Seats, Waitlists, Projections) and the sections that were cancelled.
nav_menu(
  title = "Courses",
  icon  = icon("book-open"),

nav_panel(
  title = "Course Dynamics",
  icon = icon("file-lines"),

  filter_bar(
    "Course Dynamics",
    "Enrollment trends, student flows, grade distributions, and outcomes for a single course.",
    fluidRow(
      column(4,
        selectizeInput(
          inputId = "cr_campus",
          label = "Campus",
          multiple = TRUE,
          choices  = sort(unique(cedar_sections$campus)),
          selected = cedar_course_dynamics_campuses
        )
      ),
      column(4,
        course_picker_input("cr_course", "Course")
      ),
      column(4,
        filter_actions(
          cedar_requires(actionButton(
            "cr_generate_button",
            "Analyze Course",
            icon = icon("chart-line"),
            class = "btn-primary"
          ), "cr_course", "Choose a course first"),
          cedar_link_menu("cr_copy_url")
        )
      )
    ),
    filter_scope_stripe(uiOutput("cr_scope"))
  ),

  cedar_loading_overlay(
    "cr",
    run_button = NULL,
    trigger_input = "cr_generate_button",
    emoji = "\U0001f4da",
    report_type = "course_report",
    fresh_default = 15,

    # Report tabs appear only once Analyze Course has returned results for the
    # current course and campus; changing either hides them again.
    conditionalPanel(
      condition = "output.cr_has_loaded_data !== 'true' && output.cr_has_loaded_data !== 'none'",
      empty_state("Select a course, then click Analyze Course.")
    ),
    conditionalPanel(
      condition = "output.cr_has_loaded_data === 'none'",
      uiOutput("cr_nothing_here")
    ),

    conditionalPanel(
      condition = "output.cr_has_loaded_data === 'true'",
      navset_tab(
        id = "cr_tabs",

      nav_panel(
        "Overview",
        icon = icon("chart-line"),
        # The Enrollment subtab drew the same first-day, census and final
        # series as Overview (ISSUES M49); its drops chart and class-list
        # table now sit here, under the same Term type control.
        subtab_header(
          "Course Overview",
          "How many students this course draws each term, how many it loses to drops, how many sections it runs, and whether those sections grade alike.",
          method = cedar_method_notes(
            start = "We count the same students at three points in the term.",
            count = tags$ul(
              tags$li(tags$strong("First day: "), "the students in the course on its first day of class. We work this out from the date on each registration. Some terms were downloaded without dates and have no first-day number."),
              tags$li(tags$strong("Census: "), "the students still in the course on the 15th day of class. That is everyone still registered, plus everyone who withdrew after the drop deadline."),
              tags$li(tags$strong("Final: "), "the students still registered when the records were downloaded. For a term in progress, that is the number so far.")),
            left_out = "Students on the waitlist are never counted.",
            caution = c(
              "A class listed under two codes counts its students once, with the students from both codes together. The table also shows the count under each code.",
              "Each campus is counted on its own."),
            statistics = "enrollment#three-counts")
        ),
        div(
          class = "course-overview-controls",
          radioButtons(
            "cr_overview_term_type",
            "Term type",
            choices = c(
              "All" = "all", "Fall" = "fall", "Spring" = "spring",
              "Summer" = "summer"
            ),
            selected = if (exists("cedar_current_term")) {
              get_term_type(cedar_current_term)
            } else {
              "fall"
            },
            inline = TRUE
          ),
          uiOutput("cr_overview_scope_note")
        ),
        dashboard_subsection(
          "Latest-Term Snapshot",
          "The course's students at the first day, census and the end of the term, its drops and sections: the latest term beside the same term in the three years before it, one table per campus.",
          method = cedar_method_notes(
            count = "Each column counts the same things: the first day, census, the end of the term, drops and sections.",
            caution = "If the class is listed under more than one code, the table also shows the students under each. Point at an earlier year to see its split.",
            statistics = "enrollment#three-counts"),
          uiOutput("cr_overview_metrics")
        ),
        dashboard_subsection(
          "Enrollment History",
          "First class day (dotted), census (solid) and final enrollment (dashed) in each term.",
          method = cedar_method_notes(
            count = c(
              "The space between census and final is the students who withdrew late.",
              "The space between first day and census is mostly students who dropped early, less any who added the course after it began."),
            caution = c(
              "A shaded term is still in progress, so its last point will change.",
              "The university does not keep a list from census day. We work each number out from the final status of every registration."),
            statistics = "enrollment#three-counts"),
          plotlyOutput("cr_overview_enrollment_plot", height = "340px")
        ),
        dashboard_subsection(
          "Early and Late Drops",
          "Students who dropped before the grade deadline, and those who withdrew after it, each term.",
          method = cedar_method_notes(
            count = c(
              "An early drop leaves no grade, and is never counted as a DFW. A late drop is a withdrawal, and counts as a DFW.",
              "A student who dropped early but after the first day of class is in the first-day count and not in the census count. Late drops are the difference between census and final."),
            statistics = "enrollment#three-counts"),
          plotlyOutput("cr_enrollment_drop_plot", height = "300px")
        ),
        fluidRow(
          column(
            6,
            dashboard_subsection(
              "Active Sections",
              "Active home sections in each term.",
              method = cedar_method_notes(
                count = "We count the sections that ran. A class listed under two codes counts as one section."),
              plotlyOutput("cr_overview_sections_plot", height = "300px")
            )
          ),
          column(
            6,
            dashboard_subsection(
              "Average Section Size",
              "Students per active section in each term.",
              method = cedar_method_notes(
                count = "We divide the students by the sections that ran. For a class listed under two codes, we add the students from both and count one section."),
              plotlyOutput("cr_overview_avg_size_plot", height = "300px")
            )
          )
        ),
        cedar_data_panel(reactable::reactableOutput("cr_enrollment_table"), title = "Data behind the charts",
                         description = "Each term's counts, with each term type's average."),
        # Do the course's sections grade alike? Its own chart and table, under
        # the same Term type control (R/modules/course-section-spread.R).
        courseSectionSpreadUI("cr_sections")
      ),

      # Shown only for a course whose sections carry two or more topics in a
      # term (FYEX 1110's seminars); the server hides it for every other
      # course (R/modules/course-topics.R).
      nav_panel(
        "Topics",
        value = "Topics",
        icon = icon("layer-group"),
        courseTopicsUI("cr_topics")
      ),

      nav_panel(
        "Section Plan",
        icon = icon("calendar-check"),
        subtab_header(
          "Section Plan",
          "How many sections to schedule for this course in each projected term, and the registrations they are sized for. ",
          "It is the same forecast as on Courses > Projections.",
          method = cedar_method_notes(
            count = "Each plan opens to show the steps that led to the number, and how close past forecasts came.",
            left_out = "Only some courses are forecast. If this one is not, the page says why.",
            statistics = "projections#the-forecast")
        ),
        # The model pools ABQ and EA as one market (enrollment-projections.md,
        # Grain and Scope), so the page's campus filter cannot apply here.
        tags$p(class = "text-note",
               "Projections treat ABQ and EA as one market, so the campus filter does not apply here; branch campuses are never projected."),
        uiOutput("cr_projections_ui")
      ),

      nav_panel(
        "Other Courses",
        icon = icon("arrow-right-arrow-left"),
        subtab_header(
          "Other Courses",
          "What do students take alongside this course, and in the terms just before and after it? ",
          cedar_docs_link("users/course-reports#other-courses"),
          method = cedar_method_notes(
            start = "We take the students registered in this course each term, and look at what else they were registered in that term, the fall or spring before, and the fall or spring after.",
            count = c(
              "The first chart and the cards show what students took in the same term: everyone together, then one card for each of the largest majors.",
              "The flow diagrams show the term before on the left and the term after on the right. A thicker band means more students. Its width is the average number of students a term who took both courses. Fall and spring have their own diagrams."),
            left_out = "Pairs of courses with fewer students a term than your minimum are not drawn.",
            caution = c(
              "This shows what students did. A wide band may be a prerequisite, a convenient schedule or a coincidence.",
              "Each band is counted on its own. The diagram does not follow the same students from left to right.",
              "If many students go from this course to another each term, that other course will need seats for them."),
            statistics = "course-dynamics#before-and-after")
        ),
        uiOutput("cr_flow_scope_note"),
        fluidRow(
          column(4,
            numericInput(
              "cr_flow_min_contrib",
              "Minimum students per term:",
              value = 2,
              min = 1,
              max = 50
            )
          ),
          column(4,
            numericInput(
              "cr_flow_max_courses",
              "Maximum courses per flow diagram:",
              value = 6,
              min = 3,
              max = 12
            )
          ),
          column(4,
            filter_actions(
              actionButton(
                "cr_update_flows",
                "Update Flow Diagrams",
                icon = icon("refresh")
              )
            )
          )
        ),
        br(),
        concurrentByMajorUI("cr_concurrent"),
        dashboard_subsection(
          "Before and After",
          "The courses this course's students took the term before and the term after, each term type on its own."
        ),
        uiOutput("cr_flow_plots_ui")
      ),

      nav_panel(
        "Rollcall",
        icon = icon("user-check"),
        subtab_header(
          "Rollcall",
          "Who takes this course, by class standing and major, term by term?",
          method = tagList(
            cedar_method_notes(
              count = "We count the students registered in the course each term. Fall, spring and summer are kept apart.",
              statistics = "enrollment#three-counts"),
            uiOutput("cr_rollcall_scope_note"))
        ),

        # dashboard_subsection() rather than bare h5() so these headings match
        # the Enrollment panel above and the rest of the dashboard hierarchy.
        dashboard_subsection(
          "By Student Classification",
          "Which class standings make up this course, fall and spring?",
          method = cedar_method_notes(
            count = "Each share is out of the average number of students in the course in fall, or in spring. We show the five largest groups and put the rest in Other, so each ring adds to 100%."),
          fluidRow(
            column(6,
              section_heading("Fall terms", level = "h6"),
              plotlyOutput("cr_rollcall_by_class_fall_plot", height = "400px")),
            column(6,
              section_heading("Spring terms", level = "h6"),
              plotlyOutput("cr_rollcall_by_class_spring_plot", height = "400px"))
          )
        ),

        dashboard_subsection(
          "By Major",
          "Which majors take this course, fall and spring?",
          method = cedar_method_notes(
            count = "We show the five largest majors and put the rest in Other. Every major is in the table under Major Trends Over Time."),
          fluidRow(
            column(6,
              section_heading("Fall terms", level = "h6"),
              plotlyOutput("cr_rollcall_by_major_fall_plot", height = "400px")),
            column(6,
              section_heading("Spring terms", level = "h6"),
              plotlyOutput("cr_rollcall_by_major_spring_plot", height = "400px"))
          )
        ),

        dashboard_subsection(
          "Classification Trends Over Time",
          "How has the course's mix of class standings changed from one term to the next?",
          method = cedar_method_notes(
            count = "Each line is the share of the course's students in one classification, term by term. We draw the five largest.",
            caution = "Different students take the course in fall and in spring, so the chart shows one of them at a time. It opens on the one most of the course's students take it in. All terms puts every term on one line."),
          radioButtons("cr_rollcall_class_term_type", "Term type",
                       choices = c("Fall" = "fall", "Spring" = "spring", "Summer" = "summer", "All terms" = "all"),
                       selected = "fall", inline = TRUE),
          fluidRow(
            column(12, plotlyOutput("cr_rollcall_by_class_time_plot", height = "400px"))
          )
        ),

        dashboard_subsection(
          "Major Trends Over Time",
          "How has the course's mix of majors changed from one term to the next?",
          method = cedar_method_notes(
            count = "Each line is the share of the course's students in one major, term by term. We draw the five largest.",
            caution = "Different students take the course in fall and in spring, so the chart shows one of them at a time. It opens on the one most of the course's students take it in. All terms puts every term on one line."),
          radioButtons("cr_rollcall_major_term_type", "Term type",
                       choices = c("Fall" = "fall", "Spring" = "spring", "Summer" = "summer", "All terms" = "all"),
                       selected = "fall", inline = TRUE),
          fluidRow(
            column(12, plotlyOutput("cr_rollcall_by_major_time_plot", height = "400px"))
          ),
          # Majors only. The matching by-classification table was removed: it
          # pivots one column per term (very wide) to restate what the
          # classification donut and trend chart above already show for six
          # categories. The major table earns its width — it is the only place
          # the majors outside the donut's top 5 are visible.
          cedar_data_panel(reactable::reactableOutput("cr_rollcall_major_fall_table"), title = "Data behind the charts",
                           description = "Every major in this course, as a share of enrollment each term.")
        )
      ),

      nav_panel(
        "Passing",
        icon = icon("chart-bar"),
        uiOutput("cr_dfw_tab_content")
      ),

      # What happens to the course's students afterwards: At a Glance first,
      # one row a step, then one view a subtab, in story order: whether they come back (by their grade here, then
      # against students who did not take it), then a later course (where
      # they go next, then whether passing this course first prepared them).
      # Every view is laid out the same way (answer, Over Time, breakdowns,
      # Against Other Courses, How Far to Trust It) and runs when its subtab
      # opens. Built here rather than in a renderUI, so choosing another
      # course before Analyze Course redraws none of them.
      nav_panel(
        "Downstream",
        icon = icon("arrow-right-long"),
        navset_tab(
          id = "cr_downstream_view",
          nav_panel(
            "At a Glance", value = "glance",
            icon = icon("binoculars"),
            uiOutput("cr_downstream_glance_ui"),
            uiOutput("cr_downstream_glance_groups_ui")
          ),
          nav_panel(
            "Coming Back", value = "coming_back",
            icon = icon("person-walking-arrow-right"),
            uiOutput("cr_impact_retention_ui")
          ),
          nav_panel(
            "Against Non-Takers", value = "non_takers",
            icon = icon("people-arrows"),
            courseCohortUI("cr_cohort")
          ),
          nav_panel(
            "Next Courses", value = "next_courses",
            icon = icon("shuffle"),
            laterCourseUI("cr_later"),
            # The same later course from the other side: among its students,
            # those who passed this course first against those who had not.
            uiOutput("cr_impact_sequence_ui")
          )
        )
      )

      ) # end navset_tab
    ) # end conditionalPanel
  ) # end Course Dynamics loading overlay
), # end course dynamics nav_panel

  nav_panel(
    title = "Course Pairs",
    icon = icon("arrows-left-right"),
    coursePairsUI("course_pairs", campuses = cedar_dfw_rates_offers$campuses)
  ), # end course pairs nav_panel

  nav_panel(
    title = "Drops",
    icon = icon("user-minus"),
    dropsUI("drops", cedar_drops_offers$campuses, terms = cedar_drops_offers$terms)
  ), # end drops nav_panel

  nav_panel(
    title = "Open Seats",
    icon = icon("door-open"),
    seatfinderUI("seatfinder", cedar_sections, cedar_default_reg_term, .dept_choices)
  ), # end open seats nav_panel

  nav_panel(
    title = "Waitlists",
    icon = icon("list-ol"),
    waitlistUI("waitlist", cedar_sections, cedar_default_reg_term, .dept_choices)
  ), # end waitlists nav_panel

  nav_panel(
    title = "Projections",
    icon = icon("bullseye"),
    enrollmentProjectionsUI("enrollment_projections")
  ), # end projections nav_panel

  nav_panel(
    title = "Low Enrollment",
    icon = icon("exclamation-triangle"),
    lowEnrollmentUI("low_enrollment", cedar_sections, cedar_default_reg_term, .dept_choices)
  ), # end low enrollment nav_panel

  nav_panel(
    title = "Cancellations",
    icon = icon("ban"),
    cancellationsUI("cancellations", cedar_sections, cedar_default_reg_term, .dept_choices)
  ) # end cancellations nav_panel
), # end Courses nav_menu

# Pathways menu — how students move through courses and programs: the routes
# they took (Student Pathways, population-aware) and the routes a degree lays
# out (Degree Explorer, the catalog's semester plan).
nav_menu(
  title = "Pathways",
  icon  = icon("route"),

nav_panel(
  title = "Student Pathways",
  icon  = icon("users-line"),
  pathwaysUI(
    "pathways",
    campus_choices = cedar_campus_choices(cedar_programs, col = "student_campus"),
    program_choices = cedar_pathways_choices$program_choices,
    dept_choices = cedar_pathways_choices$dept_choices,
    course_campus_choices = cedar_campus_choices(cedar_registrations)
  )
), # end Student Pathways nav_panel

nav_panel(
  title = "Degree Explorer",
  icon = icon("graduation-cap"),
  degreeExplorerUI("degree_explorer", CEDAR_DEGREE_BOARDS$catalog, CEDAR_DEGREE_BOARDS$roadmaps, CEDAR_DEGREE_BOARDS$status,
    CEDAR_DEGREE_BOARDS$colleges)
)

), # end Pathways nav_menu

# Explore dropdown menu
nav_menu(
  title = "Bird's Eye",
  icon = icon("binoculars"),

######################
# ENROLLMENT NAV PANEL
########################

nav_panel(
  title = "Enrollment",
  icon = icon("chart-bar"),

  filter_bar(
      "Enrollment",
      "Seats and enrollment for the sections you choose, from the first day of classes to the end of the term.",
    fluidRow(
      cedar_section_scope_inputs(
        identity, "enrl", cedar_sections, .dept_choices, cedar_default_term,
        fields = c("campus", "college", "dept", "term", "pt"), widths = c(dept = 3)),
      # A subject or course picked here is the narrower scope: the session's
      # college is not put beside one (cedar_carried_input()), since a college
      # rewrites these pickers' choices.
      column(1,
             cedar_carried_input(
               cedar_refilled_input(selectizeInput(
                 inputId = "enrl_subj",
                 label = "Subject",
                 multiple = TRUE,
                 choices = sort(unique(cedar_sections$subject)))),
               "college", role = "narrower"),
      ),

      column(2,
             cedar_carried_input(
               course_picker_input("enrl_course", "Course", multiple = TRUE),
               "college", role = "narrower"),
      ),

    ), # end fluidRow
    fluidRow(
      column(3,
             selectizeInput(
               inputId = "enrl_inst",
               label = "Instructor",
               multiple = TRUE,
               choices = NULL,
               options = list(placeholder = "Type to search instructors...")),
      ),
      # column(1,  # Method filter — hidden to save space; re-enable if needed
      #        selectInput(
      #          inputId = "enrl_im",
      #          label = "Method",
      #          multiple = TRUE,
      #          choices = sort(unique(cedar_sections$delivery_method))),
      # ),
      column(2,
             selectInput(
               inputId = "enrl_level",
               label = "Level",
               multiple = TRUE,
               choices = c(
                 "Undergraduate" = "undergrad",
                 "Lower Division" = "lower",
                 "Upper Division" = "upper",
                 "Graduate" = "grad"
               ),
               selected = "undergrad"),
      ),
      column(2,
             selectizeInput(
               inputId = "enrl_agg_by",
               label = "Group by",
               multiple = TRUE,
               choices = c("Campus" = "campus", "College" = "college", "Course" = "subject_course",
                           "Course title" = "course_title", "Department" = "department", "Term" = "term",
                           "Term type" = "term_type", "Part of term" = "part_term",
                           "Delivery method" = "delivery_method", "Instructor" = "instructor_name",
                           "Gen Ed area" = "gen_ed_area"),
               # A course number can carry several titles in a term (topics
               # courses): the title is in the default grouping so each has
               # its own row.
               selected = c("term", "subject_course", "course_title")),
      ),
      # column(1,  # Gen Ed filter — hidden to save space; re-enable if needed
      #        selectInput(
      #          inputId = "enrl_gen_ed",
      #          label = "Gen Ed",
      #          multiple = TRUE,
      #          choices = sort(unique(cedar_sections$gen_ed_area))),
      # ),
      column(1,
        numericInput("enrl_min", "Census Min", value = 1, min = 0, step = 1)
      ),
      column(1,
        numericInput("enrl_max", "Census Max", value = NA, min = 0, step = 1)
      ),
      column(1,
        tags$div(
          tags$label("Exclude List", class = "control-label"),
          checkboxInput(inputId = "enrl_uel", label = "Use", value = TRUE)
        )
      ),
      column(2,
        filter_actions(
          # Level alone is not enough: Undergraduate is the broad default.
          cedar_requires(actionButton("enrl_button",
                       label = "Gather Enrollments",
                       class = "btn-primary",
                       icon = icon("sync-alt")),
            c("enrl_campus", "enrl_college", "enrl_dept", "enrl_term", "enrl_pt", "enrl_subj",
              "enrl_course", "enrl_inst"),
            "Choose a filter other than Level first", any = TRUE),
          cedar_link_menu("enrl_copy_url")
        )
      )
    ), # end fluidRow

    filter_scope_stripe(uiOutput("enrl_filter_summary"))

    ), # end filter bar

    cedar_loading_overlay("enrl", run_button = NULL,
      trigger_input = "enrl_button",
      emoji = "\U0001f393", report_type = "enrollment", fresh_default = 10,

    # Tabbed output area (shares the filter controls above)
    navset_tab(
      id = "enrl_output_tabs",

      # The schedule's sections with their class-list counts, one crosslist
      # view at a time (attach_enrollment_section_counts(),
      # summarize_enrollment_view()).
      nav_panel(
        title = "Courses",
        value = "courses",
        icon = icon("table"),
        subtab_header(
          "Courses",
          "Each course's seats and its students through the term: on the first day, at census, and at the end.",
          method = cedar_method_notes(
            start = "We take every section that matches your filters, and add them up by whatever you choose under Group by. With nothing chosen, each section has its own row.",
            count = tagList(
              tags$p("We count the students from the class list at three points in the term:"),
              tags$ul(
                tags$li(tags$strong("First Day: "), "the students in the section on its first day of class, from the date on each registration. If we do not have dates for every section in a row, it is blank."),
                tags$li(tags$strong("Census: "), "the students still in it on the 15th day of class, including those who withdrew later."),
                tags$li(tags$strong("Final: "), "the students still registered. In a term in progress, census and final are the number so far.")),
              tags$p(paste0("First-Day Fill is the first-day count divided by the seats. A course is near full at ", round(100 * CEDAR_NEAR_FULL_FILL), "% and full at ", round(100 * CEDAR_FULL_FILL), "%."))),
            left_out = c(
              "Sections with no seats and no students are left out.",
              "Fill is blank when the seats are not known, when it comes to more than 125%, or when the class is listed under more than one code."),
            caution = c(
              "A class listed under two departments' codes is one class. Home, Crosslisted and Split-level show it once, with the students from every code. Away and All show each code's own students.",
              "The table opens with titles in the grouping, so a topics course has a row for each title. Take Course title out of Group by to see the number as one row.",
              "Census Min/Max is applied after grouping. Rows with no registrations are kept, marked and counted above the table.",
              "The download adds the enrollment from the class schedule. For a past term it leaves out students who withdrew, so do not compare it with census."),
            statistics = "enrollment#three-counts", definition = c("first-day-enrollment", "census-enrollment", "registered", "seat-fill", "desr-enrollment"))
        ),
        # Crosslist view selector: each tab reads its own slice of the same
        # Gather result, with a one-line note on what it scopes to.
        navset_tab(
          id = "enrl_crosslist_tabs",
          selected = "home",
          nav_panel(
            title = "Home", value = "home",
            tags$p(class = "text-hint",
              "CEDAR-classified home rows for external crosslists, plus non-crosslisted ",
              "courses. Same-subject internal crosslists retain their separate course rows."),
            uiOutput("enrl_desr_download_home_ui")
          ),
          nav_panel(
            title = "Split-level", value = "split",
            tags$p(class = "text-hint",
              "Sections crosslisted across the undergraduate/graduate divide \u2014 at least one ",
              "section at or below 499 paired with one at 500 or above. Each group appears ",
              "once (home section shown)."),
            uiOutput("enrl_desr_download_split_ui")
          ),
          nav_panel(
            title = "Crosslisted", value = "xl-home",
            tags$p(class = "text-hint",
              "External crosslist groups shown on the row CEDAR classifies as home. ",
              "The partner course belongs to another department."),
            uiOutput("enrl_desr_download_crosslisted_ui")
          ),
          nav_panel(
            title = "Away", value = "away",
            tags$p(class = "text-hint",
              "External crosslist partner rows whose corresponding home row belongs to ",
              "another department."),
            uiOutput("enrl_desr_download_away_ui")
          ),
          nav_panel(
            title = "All", value = "all",
            tags$p(class = "text-hint",
              icon("triangle-exclamation"),
              " ",
              "Every section including all crosslist partner rows. Crosslisted courses appear ",
              "multiple times \u2014 once per subject code."),
            uiOutput("enrl_desr_download_all_ui")
          )
        ),
        reactable::reactableOutput("enrl_summary")
      ),

      # Filter-driven course trend explorer — single dept only
      # Level overview + top growing/declining course charts
      nav_panel(
        title = "Trend Explorer",
        value = "trends",
        icon = icon("chart-line"),

        subtab_header(
          "Trend Explorer",
          "Students in each course your filters pick, over its last six terms: which courses are growing or shrinking?",
          method = cedar_method_notes(
            count = "We draw a straight line through each course's last six terms. Its slope is how many students the course gains or loses each term. A course is listed when that is more than one student a term.",
            left_out = "A course needs at least two terms.",
            caution = c(
              "We do not test whether a change is larger than chance. One unusual term can tilt the line of a course with only a few.",
              "Use the lists to choose courses to look at more closely. Dept Trends, under Course Demand, has more detail."),
            statistics = "enrollment#growing-or-shrinking")
        ),

        section_heading("Enrollment by Campus and Level"),
        p("Total enrollment broken out by campus and course level across your selected filters and terms.",
          class = "cedar-body"),
        plotlyOutput("enrl_level_plot", height = "280px"),

        hr(class = "mt-4 mb-2"),
        uiOutput("enrl_trends_scope"),
        fluidRow(
          column(6,
            h5("↑ Top Growing Courses", class = "cedar-section-heading--sub text-success"),
            plotlyOutput("enrl_trends_growth_plot", height = "280px")
          ),
          column(6,
            h5("↓ Top Declining Courses", class = "cedar-section-heading--sub text-critical"),
            plotlyOutput("enrl_trends_decline_plot", height = "280px")
          )
        )
      ),


    ) # end navset_tab

    ) # end position:relative wrapper

), # end nav_panel for enrollment



    nav_panel(
      title = "Headcount",
      icon = icon("users"),
      headcountUI("headcount", college_names = college_code_names(cedar_dims))
    ), # end headcount nav_panel

    nav_panel(
      title = "Gen Ed",
      icon = icon("layer-group"),
      genEdExploreUI("gen_ed", cedar_sections, .dept_choices, cedar_current_term, cedar_default_term)
    ), # end gen ed nav_panel

    nav_panel(
      title = "DFW Rates",
      icon = icon("percent"),
      dfwRatesUI("dfw_rates", cedar_dfw_rates_offers$campuses, terms = cedar_dfw_rates_offers$terms,
                 colleges = dfw_rates_college_choices(data_objects[["cedar_attempts"]], cedar_dims))
    ), # end DFW Rates nav_panel

    nav_panel(
      title = "Repeated Courses",
      icon = icon("rotate-right"),
      repeatedCoursesUI("repeated_courses", cedar_dfw_rates_offers$campuses,
                        colleges = dfw_rates_college_choices(data_objects[["cedar_attempts"]], cedar_dims,
                                                             levels = REPEATED_COURSES_LEVELS),
                        departments = .dept_choices)
    ), # end Repeated Courses nav_panel

    nav_panel(
      title = "Course Formats",
      icon = icon("shapes"),
      courseFormatsUI("course_formats", cedar_dfw_rates_offers$campuses, terms = cedar_dfw_rates_offers$terms,
                      colleges = dfw_rates_college_choices(data_objects[["cedar_attempts"]], cedar_dims,
                                                           levels = COURSE_FORMAT_LEVELS))
    ), # end Course Formats nav_panel

    nav_panel(
      title = "Retention",
      icon = icon("user-check"),
      retentionDashboardUI("retention_dashboard", cedar_home_campuses,
                           graduation_college_choices(data_objects[["cedar_student_terms"]], cedar_dims))
    ), # end Retention nav_panel

    nav_panel(
      title = "Graduation",
      icon = icon("graduation-cap"),
      graduationUI("graduation", cedar_home_campuses,
                   graduation_college_choices(data_objects[["cedar_student_terms"]], cedar_dims))
    ), # end Graduation nav_panel

    nav_panel(
      title = "Holds",
      icon = icon("hand"),
      holdsUI("holds", graduation_college_choices(data_objects[["cedar_student_terms"]], cedar_dims))
    ) # end Holds nav_panel

  ), # end Bird's Eye nav_menu

  # Admin dropdown menu
  nav_menu(
    title = "Admin",
    icon = icon("cog"),

  nav_panel(
    title = "Data & Usage",
    icon  = icon("database"),

    div(class = "filters-compact",
      h1("Data Status & Usage Analytics")
    ),

    div(
      class = "text-hint",
      "Data presented here is MyReports data — not official institutional data — and should not be used for required reporting purposes. ",
      "CEDAR tables are updated nightly for the current semester and +/- 1-2 terms."
    ),

    br(),

    # Tabbed interface for different sections
    navset_tab(
      id = "data_usage_tabs",

      # ── Tab 1: Data Summary (loads immediately) ────────────────────────
      nav_panel(
        title = "Data Summary",
        br(),
        div(
          dataStatusUI(cedar_data_summary, cedar_current_term)
        )
      ),

      # ── Tab 2: Mapping Transparency ───────────────────────────────────
      nav_panel(
        title = "Mappings",
        br(),
        div(
          p("Department, subject, and program mappings used by Cedar at startup. Mapping issues are surfaced here so unusual Banner codes can be reviewed without blocking the app.",
            class = "cedar-body"),
          uiOutput("mapping_freshness"),
          card(
            card_header("Mapping decisions"),
            p(paste0("Everything settled by editing a mapping file in institution/", cedar_institution_id(), "/, largest first, in three tabs: Programs (including mapped colleges Banner's Translated College disagrees with, and codes the data uses that no file has), Course subjects, and College values no file names. Each row opens with what it is: Banner code, the code Banner uses; Name, the code's own name (a program's name in programs.csv; a course subject has none, so its tab shows the college that teaches it instead); Kind; Where, the file and line for a local checkout; and Needs, what to supply, which opens that line (or the file, for a new row). Reported today is what the app attached at startup from the files: an unconfirmed code has no department until its row is confirmed and the app restarts. Suggested department is the department (CEDAR unit) the mapping assistant thinks should own it, and Confidence says how far to trust that, with the evidence on hover."),
              class = "text-hint"),
            uiOutput("mapping_decisions_summary"),
            navset_tab(
              nav_panel(
                title = "Programs",
                br(),
                reactable::reactableOutput("mapping_decisions_programs_table")
              ),
              nav_panel(
                title = "Course subjects",
                br(),
                reactable::reactableOutput("mapping_decisions_subjects_table")
              ),
              nav_panel(
                title = "College values",
                br(),
                reactable::reactableOutput("mapping_decisions_colleges_table")
              )
            )
          ),
          card(
            card_header("Code history"),
            p(paste0("Which course, subject or program code replaced which, from course_code_history.csv and program_code_history.csv in institution/", cedar_institution_id(), ". A confirmed row makes both codes one course, or one program, in every report from the next restart; a proposed row changes nothing until someone confirms it. Rows still proposed come first. Where opens the row in the file. Old code offered and New code offered are the terms and sections the loaded schedule lists under each code; Check flags a schedule that disagrees with the row's term, a candidate for a look rather than an error. A held row's Notes say why it is held."),
              class = "text-hint"),
            uiOutput("code_history_summary"),
            reactable::reactableOutput("code_history_table")
          ),
          card(
            card_header("Other problems in the data"),
            p("Problems no mapping can fix, found by the same checks: values that are errors in the source data. They are listed so they can be reported to whoever owns the source.",
              class = "text-hint"),
            uiOutput("mapping_other_summary"),
            reactable::reactableOutput("mapping_other_table")
          ),
          card(
            card_header("Counting rules"),
            p("The rules that place or drop rows without a mapping-file row, with how many rows each touches in the loaded data and where it is coded. With the decisions above and the tables below, they account for every department, college and campus a count is assigned to.",
              class = "text-hint"),
            reactable::reactableOutput("counting_rules_table")
          ),
          navset_tab(
            nav_panel(
              title = "Program to Dept",
              br(),
              p("Every confirmed programs.csv row: program code and name to department (unit) code and name. A row that applies in only one college, such as branch-campus BADM and CRIM, says which; a program no department owns says so.",
                class = "text-hint"),
              reactable::reactableOutput("program_dept_mapping_table")
            ),
            nav_panel(
              title = "Subject to Dept",
              br(),
              p("Every confirmed subjects.csv row: course subject to department (unit) code and name. A row that applies only to one college's sections or one course level says which. Use this when interpreting course ownership.",
                class = "text-hint"),
              reactable::reactableOutput("subject_dept_mapping_table")
            ),
            nav_panel(
              title = "Dept Names",
              br(),
              p("Every department (unit) in units.csv: its code, name, home college, and kind -- a department, a program, or a college-wide unit for courses no department owns.",
                class = "text-hint"),
              reactable::reactableOutput("dept_name_mapping_table")
            ),
            nav_panel(
              title = "Colleges",
              br(),
              p("Every college in colleges.csv: its code and name, the other values sources use for it, which the transform translates to its code (ED is EH), and how many departments it is home to.",
                class = "text-hint"),
              reactable::reactableOutput("college_mapping_table")
            ),
            nav_panel(
              title = "Campuses",
              br(),
              p("Every campus code: the codes R/lists/campuses.R defines, and any the loaded data uses that it does not. Sections and enrollments count the campus that taught them; the last column counts students by their home campus, as class lists code it. Program records name the home campus instead (see Counting rules).",
                class = "text-hint"),
              reactable::reactableOutput("campus_mapping_table")
            )
          )
        )
      ),

      # ── Tab 3: Usage & Cache (lazy loaded) ────────────────────────────
      # Who used CEDAR, then what it keeps to be fast. One date range for the
      # dashboard, its tables and the event log: all three are counted from
      # one read of the log (server.R, usage_logs()). The cache's clear and
      # reset buttons are locked behind the admin password (cacheServer()).
      nav_panel(
        title = "Usage & Cache",
        br(),

        fluidRow(
          column(4,
            dateInput("usage_start_date", "Start Date:", value = Sys.Date())
          ),
          column(4,
            dateInput("usage_end_date", "End Date:", value = Sys.Date())
          ),
          column(4,
            br(),
            actionButton("refresh_usage_overview", "Refresh", class = "btn-primary", icon = icon("sync"))
          )
        ),

        br(),

        card(
          card_header("Usage Dashboard"),
          uiOutput("usage_overview_ui")
        ),

        fluidRow(
          column(6,
            card(
              card_header("Top Tabs"),
              reactable::reactableOutput("tab_usage_table")
            )
          ),
          column(6,
            card(
              card_header("Report Types"),
              reactable::reactableOutput("report_type_usage_table")
            )
          )
        ),

        fluidRow(
          column(6,
            card(
              card_header("Departments Viewed"),
              reactable::reactableOutput("dept_reports_table")
            )
          ),
          column(6,
            card(
              card_header("Courses Viewed"),
              reactable::reactableOutput("course_reports_table")
            )
          )
        ),

        fluidRow(
          column(6,
            card(
              card_header("Campus Scope"),
              reactable::reactableOutput("campus_usage_table")
            )
          ),
          column(6,
            card(
              card_header("Daily Activity"),
              reactable::reactableOutput("usage_daily_table")
            )
          )
        ),

        card(
          card_header("Usage Event Log"),
          p("The newest 500 events in the selected range. The counts above include every event in the range; archived history remains available by selecting older dates.",
            class = "text-hint"),
          reactable::reactableOutput("feature_usage_table")
        ),

        cacheUI("cache")
      )
    ) # end navset_tab
  ), # end data & usage nav_panel

  # Where the catalog is unclear or contradicts itself, as CEDAR's readings of
  # it found: the work list for whoever maintains Degree Explorer's maps, beside
  # Mappings. In Admin since 2026-12-21; Pathways > Catalog Issues before that
  # (Catalog Readings until 2026-12), and Admin > Data & Usage > Catalog Review
  # until 2026-11. A map with open issues links here (Degree Explorer).
  nav_panel(
    title = "Catalog Issues",
    icon = icon("book-open"),
    div(class = "filters-compact",
      h1("Catalog Issues")
    ),
    div(class = "text-hint",
      "Places where a program's page in the catalog is unclear or contradicts itself, each with the catalog's own words and where it stands."
    ),
    br(),
    catalogReviewUI("catalog_review", CEDAR_DEGREE_DRAFTS, CEDAR_DEGREE_BOARDS)
  ),

nav_panel(
    title = "Changelog",
    icon = icon("history"),
    div(class = "filters-compact",
      h1("CEDAR Changelog")
    ),
    changelogUI("changelog")
  ),

nav_panel(
    title = "Card Gallery",
    icon = icon("clone"),
    div(class = "filters-compact",
      h1("Card Gallery")
    ),
    cardGalleryUI("card_gallery")
  )
), # end Admin nav_menu

  nav_spacer(),
  # What's new: shown while this browser has not opened the Changelog since it
  # last changed (www/cedar-navigation.js keeps the stamp it saw).
  # In a span: the navbar pads a list item's direct link as a tab.
  nav_item(span(tags$a(id = "cedar_whats_new", class = "cedar-whats-new", href = "?tab=changelog", hidden = NA,
                       `data-stamp` = cedar_changelog_stamp(), "What's new"))),
  # Light and dark mode: www/cedar-theme.js remembers the choice per browser.
  nav_item(tags$button(
    type = "button", class = "cedar-theme-toggle", `aria-label` = "Switch to dark mode",
    title = "Switch to dark mode",
    tags$span(class = "cedar-theme-light", icon("moon")),
    tags$span(class = "cedar-theme-dark", icon("sun"))
  ))

) # end ui
