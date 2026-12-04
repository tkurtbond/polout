# a comment
proc fact {n} {
    if {$n <= 1} { return 1 }
    return [expr {$n * [fact [expr {$n - 1}]]}]
}
set s "string with \"quotes\" and $var and [cmd]"
puts stdout {braced $not substituted}
foreach {a b} $list { lappend r $a\ $b } ;# trailing comment
