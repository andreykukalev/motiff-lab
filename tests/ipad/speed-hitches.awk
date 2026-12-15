# The speed tests' log (tests/ipad/MotiffLabScreens/SpeedUITests.swift through xcodebuild) as SPEED lines: the harness's
# own lines (Speed.swift: SPEED, SPEED-FLOOR, SPEED-GAP, SPEED-MISS) pass through, and the hitch numbers that only
# XCTest prints, `measured [Hitch Time Ratio (Scroll_Dragging), ms per s] average: …, values: [...]`, become
# `SPEED <action>.<phase> <median> <p90> budget <ms per s> <ok|over> worst <…> n <count> by xctest`, named and budgeted by
# the `SPEED-HITCHES <action> budget <ms per s>` line the test printed before measuring. A measurement announced and
# never printed is `unmeasured`, unless XCTest printed only the scroll's `Duration`: the simulator counts no hitches (a
# device does), so that is a `SPEED-GAP` for the iPad, not a failure. With `-v enforce=1` the script exits 1 when a hitch ratio is over its budget or
# unmeasured (version 2.0); without it, never (the 1.19 baseline). docs/performance-baseline.md.
#
#   awk -v enforce="$SPEED_ENFORCE" -f tests/ipad/speed-hitches.awk speed.log

function sortValues(count,    i, j, held) {
    for (i = 2; i <= count; i++) {
        held = vals[i]
        for (j = i - 1; j >= 1 && vals[j] > held; j--) vals[j + 1] = vals[j]
        vals[j + 1] = held
    }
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

index($0, "measured [Duration (Scroll_") > 0 && action != "" {
    timedOnly[action] = 1
    next
}

index($0, "measured [Hitch Time Ratio") > 0 && action != "" {
    name = substr($0, index($0, "measured [") + 10)
    name = substr(name, 1, index(name, "]") - 1)
    phase = "all"
    if (match(name, /\([^)]*\)/)) phase = substr(name, RSTART + 1, RLENGTH - 2)
    phase = tolower(phase)
    sub(/^scroll_/, "", phase)
    if (index($0, "values: [") > 0) {
        list = substr($0, index($0, "values: [") + 9)
        list = substr(list, 1, index(list, "]") - 1)
    } else {
        list = substr($0, index($0, "average: ") + 9)
        list = substr(list, 1, index(list, ",") - 1)
    }
    count = split(list, raw, /, */)
    for (i = 1; i <= count; i++) vals[i] = raw[i] + 0
    sortValues(count)
    rank = int(count * 0.9)
    if (rank < count * 0.9) rank++
    if (rank < 1) rank = 1
    verdict = vals[rank] > budget ? "over" : "ok"
    if (verdict == "over") failed++
    printf "SPEED %s.%s %.1f %.1f budget %s %s worst %.1f n %d by xctest\n", action, phase, vals[int(count / 2) + 1], vals[rank], budget, verdict, vals[count], count
    measured[action] = 1
}

END {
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
