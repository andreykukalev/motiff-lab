# The speed tests' log (tests/ipad/MotiffLabScreens/SpeedUITests.swift through xcodebuild) as SPEED lines: the harness's
# own lines (Speed.swift: SPEED-GAP, SPEED-MISS) pass through, and the numbers that only XCTest prints become SPEED lines:
# - the app's own intervals (its signposts, PolkaSpeed), `measured [Duration (<signpost>), s] average: …, values: [...]`,
#   become `SPEED <action> <median ms> <p90 ms> budget <ms> <ok|over> worst <ms> n <count> by app`, named and budgeted by
#   the `SPEED-SIGNPOST <action> <signpost> budget <ms>` line the test printed before measuring (the latest such line
#   names a signpost measured again by another test);
# - the hitches, `measured [Hitch Time Ratio (Scroll_Dragging), ms per s] average: …, values: [...]`, become
#   `SPEED <action>.<phase> <median> <p90> budget <ms per s> <ok|over> worst <…> n <count> by xctest`, named and budgeted
#   by the `SPEED-HITCHES <action> budget <ms per s>` line.
# A measurement announced and never printed is `unmeasured`, unless XCTest printed only the scroll's `Duration`: the
# simulator counts no hitches (a device does), so that is a `SPEED-GAP` for the iPad, not a failure. With `-v enforce=1`
# the script exits 1 when a number is over its budget or unmeasured (version 2.0); without it, never (the 1.19
# baseline). docs/performance-baseline.md.
#
#   awk -v enforce="$SPEED_ENFORCE" -f tests/ipad/speed-hitches.awk speed.log

function sortValues(count,    i, j, held) {
    for (i = 2; i <= count; i++) {
        held = vals[i]
        for (j = i - 1; j >= 1 && vals[j] > held; j--) vals[j + 1] = vals[j]
        vals[j + 1] = held
    }
}

# The values of XCTest's `measured` line, times `scale`, sorted into vals[1..count]; the count.
function readValues(line, scale,    list, raw, count, i) {
    if (index(line, "values: [") > 0) {
        list = substr(line, index(line, "values: [") + 9)
        list = substr(list, 1, index(list, "]") - 1)
    } else {
        list = substr(line, index(line, "average: ") + 9)
        list = substr(list, 1, index(list, ",") - 1)
    }
    count = split(list, raw, /, */)
    for (i = 1; i <= count; i++) vals[i] = (raw[i] + 0) * scale
    sortValues(count)
    return count
}

# The 90th percentile's rank by nearest rank, as Speed.swift has always taken it.
function p90Rank(count,    rank) {
    rank = int(count * 0.9)
    if (rank < count * 0.9) rank++
    return rank < 1 ? 1 : rank
}

# The name XCTest gives a measurement, `Duration (open-piece)` in `measured [Duration (open-piece), s]`, and its unit.
function measuredName(line,    name) {
    name = substr(line, index(line, "measured [") + 10)
    return substr(name, 1, index(name, "]") - 1)
}

# The announced signpost a `Duration (…)` measurement is of (its parenthesised name ends with it); "" for none.
function signpostOf(name,    inner, mark) {
    if (!match(name, /\([^)]*\)/)) return ""
    inner = substr(name, RSTART + 1, RLENGTH - 2)
    for (mark in actionOf) {
        if (length(inner) >= length(mark) && substr(inner, length(inner) - length(mark) + 1) == mark) return mark
    }
    return ""
}

index($0, "SPEED-SIGNPOST ") > 0 {
    split(substr($0, index($0, "SPEED-SIGNPOST ")), words, " ")
    actionOf[words[3]] = words[2]
    markBudget[words[2]] = words[5] + 0
    marked[++markings] = words[2]
    next
}

index($0, "SPEED-HITCHES ") > 0 {
    split(substr($0, index($0, "SPEED-HITCHES ")), words, " ")
    action = words[2]
    budget = words[4] + 0
    announced[++announcements] = action
    budgets[action] = budget
    next
}

match($0, /SPEED(-[A-Z]+)? /) {
    print substr($0, RSTART)
    next
}

index($0, "measured [Duration (") > 0 && signpostOf(measuredName($0)) != "" {
    name = measuredName($0)
    mark = actionOf[signpostOf(name)]
    count = readValues($0, name ~ /, ms$/ ? 1 : 1000)
    limit = markBudget[mark]
    verdict = vals[p90Rank(count)] > limit ? "over" : "ok"
    if (verdict == "over") failed++
    printf "SPEED %s %d %d budget %s %s worst %d n %d by app\n", mark, vals[int(count / 2) + 1] + 0.5, vals[p90Rank(count)] + 0.5, limit, verdict, vals[count] + 0.5, count
    markMeasured[mark] = 1
    next
}

index($0, "measured [Duration (Scroll_") > 0 && action != "" {
    timedOnly[action] = 1
    next
}

index($0, "measured [Hitch Time Ratio") > 0 && action != "" {
    name = measuredName($0)
    phase = "all"
    if (match(name, /\([^)]*\)/)) phase = substr(name, RSTART + 1, RLENGTH - 2)
    phase = tolower(phase)
    sub(/^scroll_/, "", phase)
    count = readValues($0, 1)
    verdict = vals[p90Rank(count)] > budget ? "over" : "ok"
    if (verdict == "over") failed++
    printf "SPEED %s.%s %.1f %.1f budget %s %s worst %.1f n %d by xctest\n", action, phase, vals[int(count / 2) + 1], vals[p90Rank(count)], budget, verdict, vals[count], count
    measured[action] = 1
}

END {
    for (i = 1; i <= markings; i++) {
        if (marked[i] in markMeasured) continue
        printf "SPEED %s - - budget %s unmeasured worst - n 0 by app\n", marked[i], markBudget[marked[i]]
        failed++
    }
    for (i = 1; i <= announcements; i++) {
        if (announced[i] in measured) continue
        if (announced[i] in timedOnly) {
            printf "SPEED-GAP %s budget %s: the simulator times the scroll but counts no hitches: the iPad's own\n", announced[i], budgets[announced[i]]
        } else {
            printf "SPEED %s - - budget %s unmeasured worst - n 0 by xctest\n", announced[i], budgets[announced[i]]
            failed++
        }
    }
    if (enforce != "" && failed > 0) exit 1
}
