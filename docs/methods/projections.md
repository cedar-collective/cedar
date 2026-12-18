---
title: Projections
parent: Methods
nav_order: 22
---

# Projections: Methods

How the enrollment projections are made and how their accuracy is measured. The complete specification is
in the [developer documentation](../developers/enrollment-projections). What has been tried and dropped
is in [forecasting lessons](../developers/forecasting-lessons).

1. TOC
{:toc}

## The forecast {#the-forecast}

**What is forecast.** The number of different students who register for a course in Albuquerque or online
at any point, including those who later drop. Students who only waited are not in it. December
intersession is left out.

**Two forecasts are made for every course.**

```
F₁ = last year's registrations in the same season

F₂ = F₁
   + students still waiting                                if last year was near full on the first day
   + (change in the course itself)            · r_repeat
   + Σ (change in a course listed before it)  · r_listed
   + (change in its other feeder courses)     · r_feeder
```

*Change* is the term just finished compared with the same term a year earlier. A *feeder* is a course
whose students took this one next at 3 or more times the rate of other students, with at least 20 of them
over at least two years. At most four are used. Each rate `r` is the share of those students who took
this course next, pooled over the last four pairs of terms. It uses only terms before the one being
forecast. Students in two feeders count once.

For a forecast two terms ahead, the term before it has not happened, so `F₂` has only the waiting
students.

## Which one is published {#choosing}

`F₁` is published unless `F₂` has earned its place: over at least 3 earlier terms where both were made,
its error was lower by at least 2 percentage points.

The error is the weighted absolute percentage error:

```
WAPE = Σ |forecast − actual| ÷ Σ actual
```

## How accuracy is measured {#accuracy}

Every past term is forecast again using only records from before it. The choice between `F₁` and `F₂` is
also made again for each term, using only the terms before that one. The accuracy on the page is the
error of those choices. This matters: choosing the better forecast for each course and then reporting its
error on the same terms would look better than anything the rule could have delivered. When that was
tried, it reported 13.7%. The honest figure for the same rule was 16.5%, and simply using last year's
number gave 15.9%.

The range beside a forecast comes from the spread of these past errors. The page shows how often past
results fell inside it.

**Full courses.** When a course was full, its enrollment shows how many seats it had, not how many
students wanted one. A forecast above the seats cannot be shown to be wrong, so such terms are labeled
and not counted as exact. Most past error comes from courses that were near full and whose number of
seats changed. The page separates those from the rest.

## From the forecast to the plan {#the-plan}

The plan can be higher or lower than the forecast. It is a planning rule and is not scored.

- **Spring only:** when `F₁` is published, the change in courses listed before this one is added, and the
  change in other feeders when it is 5% or more. For Fall this was tested on past terms and did not help.
- **Always near full:** a course near full on the first day in each of its last three terms of the season
  (at least two) is planned for 5% more than last year, or for the students still waiting if that is more.
- **Sections:** planned registrations divided by the section size, rounded up.

The 5% is a judgment. It is near the middle course's share of waiting students in the one fall for which
waitlists were kept. It will be replaced with a measured number when there are enough years.

## Limits {#limits}

- The forecast does not use the draft schedule. If the seats of a full course change, so will its
  enrollment.
- New placement rules, requirements or programs are not known to it.
- A course with fewer than three past forecasts has little behind its accuracy. The page shows how many
  each course has.
