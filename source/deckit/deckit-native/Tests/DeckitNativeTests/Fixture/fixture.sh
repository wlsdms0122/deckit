# A principal's process for the tests, as its first argument says: each line on its channel back (echo), lines to
# stdout and stderr then an exit (exit), SIGTERM ignored (hang), a grandchild left running in its group (grandchild),
# or its channel's descriptor and every descriptor below 10 open (descriptors). Each tells on its channel once it is
# ready, and echo says on stdout when its stream ends.
ready() {
    printf '{"channel":"ready","body":%s}\n' "$1" >&"$DECKIT_CHANNEL"
}

case "$1" in
echo)
    ready null
    while IFS= read -r line <&"$DECKIT_CHANNEL"; do
        printf '%s\n' "$line" >&"$DECKIT_CHANNEL"
    done
    echo "stream ended"
    ;;
exit)
    echo "to stdout"
    echo "to stderr" >&2
    ready null
    exit 7
    ;;
hang)
    trap '' TERM
    ready null
    while :; do sleep 1; done
    ;;
grandchild)
    sleep 600 &
    ready "$!"
    wait
    ;;
descriptors)
    open="$DECKIT_CHANNEL"
    for descriptor in 0 1 2 3 4 5 6 7 8 9; do
        if { true >&"$descriptor"; } 2>/dev/null; then open="$open $descriptor"; fi
    done
    ready "\"$open\""
    ;;
esac
