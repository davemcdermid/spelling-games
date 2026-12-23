# Compile the word,grade CSV into Swift literals.
function fail(reason) {
    print FILENAME ":" NR ": " reason > "/dev/stderr"
    failed = 1
    exit 1
}
BEGIN { FS=","; print "let builtInWords: [Spelling] = [" }
{
    sub(/\r$/, "")
    if (NR == 1) sub(/^\357\273\277/, "")
    if ($0 == "") next
    if (NF != 2) fail("Expected word,grade")
    for (i=1;i<=2;i++) {
        if ($i ~ /^"[^"]*"$/) $i=substr($i,2,length($i)-2)
        $i=tolower($i)
    }
    if (NR==1) {
        if ($1!="word" || $2!="grade") fail("Expected word,grade header")
        next
    }
    if ($1 !~ /^[a-z]+$/ || length($1)<2 || length($1)>14) fail("Expected 2-14 letters A-Z")
    if ($2 !~ /^(easy|medium|hard)$/) fail("Grade must be easy, medium or hard")
    if (seen[$1]++) fail("Duplicate spelling: " $1)
    count[$2]++
    printf "    Spelling(text: \"%s\", grade: .%s),\n", $1,$2
}
END {
    if (failed) exit 1
    if (count["easy"]<2 || count["medium"]<2 || count["hard"]<1) fail("Need 2 easy, 2 medium and 1 hard spelling")
    print "]"
}
