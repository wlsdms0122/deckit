# A native mod's process for the tests, as its first argument says: it asks load, says it started and answers its
# stop (runs); it starts, then exits (crash) or closes its channel and stays (closes); it starts, ignores SIGTERM and
# answers no stop (hang); or it asks nothing (silent).
send() {
    printf '%s\n' "$1" >&"$DECKIT_CHANNEL"
}

# The number after the last `"name":` in the line on stdin.
member() {
    sed -e 's/" *: */":/g' -n -e "s/.*\"$1\":\([0-9.]*\).*/\1/p"
}

start() {
    send '{"channel":"deckit-shell:mod-load","body":{},"id":1}'
    IFS= read -r line <&"$DECKIT_CHANNEL" || exit 0
    run=$(printf '%s' "$line" | member run)
    body="{\"run\":$run,\"contributions\":{\"exportedIn\":{},\"awaits\":{}},\"summary\":{}}"
    send "{\"channel\":\"deckit-shell:mod-started\",\"body\":$body}"
}

case "$1" in
runs)
    start
    while IFS= read -r line <&"$DECKIT_CHANNEL"; do
        case "$line" in
        *deckit-shell:mod-stop*) send "{\"id\":$(printf '%s' "$line" | member id),\"value\":null}" ;;
        esac
    done
    ;;
crash)
    start
    sleep 0.3
    exit 3
    ;;
closes)
    start
    sleep 0.3
    exec 3>&-
    while :; do sleep 1; done
    ;;
hang)
    trap '' TERM
    start
    while :; do sleep 1; done
    ;;
silent)
    while :; do sleep 1; done
    ;;
esac
