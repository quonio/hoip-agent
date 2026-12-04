#!/bin/bash
# Tests for bin/hoip-agent: conversations tell Hoip they are here, wait in
# the background, and take the requests left for them.
# Run: bash tests/hoip-agent-test.sh
set -u
cd "$(dirname "$0")/.."
CMD="$PWD/bin/hoip-agent"
export HOIP_AGENTS_DIR
unset HERDR_PANE_ID # this test may itself run inside herdr
HOIP_AGENTS_DIR="$(mktemp -d)/Agents"
failures=0
passes=0

check() { # check <name> <condition...>
  local name=$1
  shift
  if "$@"; then
    passes=$((passes + 1))
  else
    failures=$((failures + 1))
    echo "FAIL: $name"
  fi
}

gone() { ! kill -0 "$1" 2>/dev/null; }
lacks() { ! grep -q "$1" "$2"; }

# A process that stands for the agent (Claude Code), alive until killed
sleep 600 &
AGENT=$!
export HOIP_AGENT_PID=$AGENT

start_hook() { # start_hook <session> <cwd> [source]
  printf '{"session_id":"%s","cwd":"%s","source":"%s","hook_event_name":"SessionStart"}' \
    "$1" "$2" "${3:-startup}" | "$CMD" hook-start
}

# --- registering at the start of a conversation
out=$(start_hook s1 /Users/u/Develop/hoip)
check "the start hook succeeds" [ $? -eq 0 ]
check "the start hook tells the model to wait in the background" \
  grep -q 'run_in_background' <<<"$out"
check "the start hook names the wait command with the session" \
  grep -qF "$CMD\\\" wait s1 " <<<"$out"
check "the start hook answers as SessionStart context" \
  grep -q '"hookEventName":"SessionStart"' <<<"$out"
check "the start hook points at the panel for a file meant without a path" \
  grep -q 'hoip-shelf' <<<"$out"
check "the conversation is listed, busy until it waits, titled by its folder" \
  grep -q $'^s1\tbusy\thoip\t/Users/u/Develop/hoip$' <<<"$("$CMD" list)"
check "the folder is private" [ "$(stat -f %Lp "$HOIP_AGENTS_DIR")" = 700 ]

# --- waiting and taking a request
"$CMD" wait s1 "位置づけの確認" >"$HOIP_AGENTS_DIR/../wait1.out" 2>&1 &
WAIT=$!
for _ in $(seq 1 30); do
  grep -q $'\twaiting\t' <<<"$("$CMD" list)" && break
  sleep 0.1
done
check "a waiting conversation is listed as waiting, with the title it gave" \
  grep -q $'^s1\twaiting\t位置づけの確認\t/Users/u/Develop/hoip$' <<<"$("$CMD" list)"

"$CMD" prompt s1 $'幅を半分にして\n"引用" も' >/dev/null
check "a request is left" [ $? -eq 0 ]
for _ in $(seq 1 40); do
  kill -0 $WAIT 2>/dev/null || break
  sleep 0.1
done
check "the wait ends when a request comes" gone $WAIT
wait $WAIT
check "the wait ends well" [ $? -eq 0 ]
check "the wait prints the request whole" \
  grep -q '"引用" も' "$HOIP_AGENTS_DIR/../wait1.out"
check "the wait prints the request's first line" \
  grep -q '幅を半分にして' "$HOIP_AGENTS_DIR/../wait1.out"
check "a request taken is gone" [ -z "$(ls "$HOIP_AGENTS_DIR/inbox/s1")" ]
check "after the wait the conversation is busy again" \
  grep -q $'^s1\tbusy\t位置づけの確認\t' <<<"$("$CMD" list)"

# --- requests left while it is busy wait for it, oldest first
"$CMD" prompt s1 "一つ目" >/dev/null
sleep 0.01
"$CMD" prompt s1 "二つ目" >/dev/null
first=$("$CMD" wait s1)
second=$("$CMD" wait s1)
check "the oldest request comes first" grep -q '一つ目' <<<"$first"
check "then the next" grep -q '二つ目' <<<"$second"

# --- what is refused
"$CMD" prompt nobody "x" >/dev/null 2>&1
check "no request for a conversation that is not here" [ $? -ne 0 ]
"$CMD" prompt "../s1" "x" >/dev/null 2>&1
check "a name that is a path is refused" [ $? -ne 0 ]
"$CMD" prompt s1 "" >/dev/null 2>&1
check "an empty request is refused" [ $? -ne 0 ]

# --- inside herdr, the pane is written down (Hoip offers herdr's entry instead)
printf '{"session_id":"h1","cwd":"/u/x"}' | HERDR_PANE_ID=w1:p2 "$CMD" hook-start >/dev/null
check "the herdr pane is written down" \
  grep -q '"herdrPane":"w1:p2"' "$HOIP_AGENTS_DIR/sessions/h1.json"
"$CMD" prompt h1 "x" >/dev/null
"$CMD" wait h1 "t" >/dev/null
check "a wait keeps the pane" \
  grep -q '"herdrPane":"w1:p2"' "$HOIP_AGENTS_DIR/sessions/h1.json"
printf '{"session_id":"h1"}' | "$CMD" hook-end
check "outside herdr there is no pane" \
  lacks '"herdrPane":"w' "$HOIP_AGENTS_DIR/sessions/s1.json"

# --- a Codex conversation: named for `codex queue`, no wait asked for
STANDIN="$(dirname "$HOIP_AGENTS_DIR")/codex"
printf '#!/bin/bash\nprintf "%%s\\0" "$@" > "%s"\n' "$(dirname "$HOIP_AGENTS_DIR")/codex-args" >"$STANDIN"
chmod +x "$STANDIN"
out=$(printf '{"session_id":"01a2-c1","cwd":"/u/inbox","transcript_path":"/u/.codex/sessions/2026/11/30/rollout-x-01a2-c1.jsonl","hook_event_name":"SessionStart","source":"startup"}' \
  | HERDR_PANE_ID=w9:p9 "$CMD" hook-start)
check "for Codex the start hook asks for nothing" [ -z "$out" ]
check "a Codex conversation is named as codex" \
  grep -q '"kind":"codex"' "$HOIP_AGENTS_DIR/sessions/01a2-c1.json"
check "to be reached with codex queue" \
  grep -q '"deliver":"codex-queue"' "$HOIP_AGENTS_DIR/sessions/01a2-c1.json"
check "the pane the daemon happens to have is not written down" \
  lacks 'herdrPane' "$HOIP_AGENTS_DIR/sessions/01a2-c1.json"
check "a Codex conversation is listed as codex" \
  grep -q $'^01a2-c1\tcodex\tinbox\t/u/inbox$' <<<"$("$CMD" list)"
HOIP_CODEX_BIN="$STANDIN" "$CMD" prompt 01a2-c1 $'幅を半分に\n"引用"' >/dev/null
check "a request for it goes by codex queue" [ $? -eq 0 ]
check "with the thread and the message whole" \
  [ "$(tr '\0' '|' <"$(dirname "$HOIP_AGENTS_DIR")/codex-args")" = $'queue|--thread|01a2-c1|--message|幅を半分に\n"引用"|' ]
check "and nothing is left in an inbox for it" [ ! -e "$HOIP_AGENTS_DIR/inbox/01a2-c1" ]
printf '{"session_id":"01a2-c1"}' | "$CMD" hook-end

# --- turned off
out=$(printf '{"session_id":"off1","cwd":"/u/x"}' | HOIP_AGENT_INBOX=0 "$CMD" hook-start)
check "turned off, the start hook says nothing" [ -z "$out" ]
check "turned off, the conversation is not named" [ ! -e "$HOIP_AGENTS_DIR/sessions/off1.json" ]

# --- a conversation that ends
printf '{"session_id":"s1","hook_event_name":"SessionEnd"}' | "$CMD" hook-end
check "the end hook succeeds" [ $? -eq 0 ]
check "an ended conversation is not listed" [ -z "$("$CMD" list)" ]
check "its requests are gone" [ ! -e "$HOIP_AGENTS_DIR/inbox/s1" ]

# --- an agent that is gone without saying so
start_hook s2 /Users/u/Develop/naya >/dev/null
"$CMD" wait s2 >/dev/null 2>&1 &
WAIT=$!
# --- when the user last wrote in a conversation
start_hook p1 /u/x >/dev/null
out=$(printf '{"session_id":"p1","cwd":"/u/x","hook_event_name":"UserPromptSubmit","prompt":"a private thing"}' \
  | "$CMD" hook-prompt)
check "the prompt hook succeeds" [ $? -eq 0 ]
check "the prompt hook prints nothing" [ -z "$out" ]
check "the time is noted" grep -Eq '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$' "$HOIP_AGENTS_DIR/prompted/p1"
check "what was written is kept nowhere" bash -c '! grep -rq "a private thing" "$HOIP_AGENTS_DIR"'
printf '{"session_id":"nobody","prompt":"x"}' | "$CMD" hook-prompt
check "a conversation that did not name itself is not noted" [ ! -e "$HOIP_AGENTS_DIR/prompted/nobody" ]
printf '{"session_id":"../up","prompt":"x"}' | "$CMD" hook-prompt
check "an id that is not one is not noted" [ ! -e "$HOIP_AGENTS_DIR/up" ]
rm -f "$HOIP_AGENTS_DIR/prompted/p1"
printf '{"session_id":"p1","prompt":"About this image: trim it\\nhand it to Hoip with `open -g -b io.quon.hoip /a/b.png`"}' \
  | "$CMD" hook-prompt
check "a request Hoip typed in is not the user writing" [ ! -e "$HOIP_AGENTS_DIR/prompted/p1" ]
printf '{"session_id":"p1","prompt":"x"}' | HOIP_AGENT_INBOX=0 "$CMD" hook-prompt
check "turned off, nothing is noted" [ ! -e "$HOIP_AGENTS_DIR/prompted/p1" ]
printf '{"session_id":"p1","prompt":"x"}' | "$CMD" hook-prompt
printf '{"session_id":"p1"}' | "$CMD" hook-end
check "the note goes with the conversation" [ ! -e "$HOIP_AGENTS_DIR/prompted/p1" ]

kill $AGENT
wait $AGENT 2>/dev/null
for _ in $(seq 1 40); do
  kill -0 $WAIT 2>/dev/null || break
  sleep 0.1
done
check "the wait ends when its agent is gone" gone $WAIT
check "a conversation whose agent is gone is not listed" [ -z "$("$CMD" list)" ]

rm -rf "$(dirname "$HOIP_AGENTS_DIR")"
echo "$passes passed, $failures failed"
[ $failures -eq 0 ]
