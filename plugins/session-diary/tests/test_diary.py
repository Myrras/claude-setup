#!/usr/bin/env python3
"""Run: python3 plugins/session-diary/tests/test_diary.py"""
import datetime, json, os, sys, tempfile
sys.dont_write_bytecode = True
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../scripts"))
import diary

D = datetime.date
TODAY = D(2026, 12, 30)

# Which days are due
assert diary.missing_days(TODAY, [D(2026, 12, 29)]) == []
assert diary.missing_days(TODAY, [D(2026, 12, 24)]) == [D(2026, 12, d) for d in (25, 26, 27, 28, 29)]
assert len(diary.missing_days(TODAY, [])) == 7 and len(diary.missing_days(TODAY, [D(2026, 1, 1)])) == 30

# Project names
for path in ("/x/Shop", "/x/shop/.claude/worktrees/a", "/x/shop/.worktrees/a"):
    assert diary.project(path) == "shop"

# What counts as conversation
DAY = D(2026, 12, 29)
NOON = datetime.datetime.combine(DAY, datetime.time(12)).astimezone()


def line(uuid, content="hi", when=NOON, **more):
    base = dict(type="user", uuid=uuid, timestamp=when.astimezone(datetime.timezone.utc).isoformat().replace("+00:00", "Z"),
                entrypoint="cli", cwd="/x/shop", message={"content": content})
    return json.dumps({**base, **more})


def queued(uuid, kind):
    return line(uuid, type="attachment", message=None,
                attachment={"type": "queued_command", "prompt": "typed " + kind, "origin": {"kind": kind}})


with tempfile.TemporaryDirectory() as root:
    def save(name, *lines):
        os.makedirs(root + "/p", exist_ok=True)
        with open("%s/p/%s.jsonl" % (root, name), "w") as f:
            f.write("\n".join(lines) + "\nbroken json\n")

    ask = [{"type": "text", "text": "which?"}, {"type": "tool_use", "id": "q1", "name": "AskUserQuestion"}]
    save("own",
         line("1", "question"), line("2", ask, type="assistant"),
         line("3", [{"type": "tool_result", "tool_use_id": "q1", "content": "option A"},
                    {"type": "tool_result", "tool_use_id": "other", "content": "file dump"}]),
         line("4", "skill text", isMeta=True), line("5", "summary", isCompactSummary=True),
         line("6", "<task-notification>x"), queued("7", "human"), queued("8", "peer"),
         # just before and after local midnight
         line("9", "late", NOON.replace(hour=23, minute=59)), line("10", "tomorrow", NOON + datetime.timedelta(hours=13)))
    save("fork", line("1", "question"), line("11", "new"))
    save("automated", line("12", "claude -p run", entrypoint="sdk-cli"))
    save("silent", line("13", "talking to itself", type="assistant"))
    got = diary.collect([DAY], root)

said = sorted(text for _, v in got[DAY].values() for _, text in v)
assert said == ["late", "new", "option A", "question", "typed human", "which?"], said
assert list(got) == [DAY]

assert "[...]" in diary.shorten("x" * 7000) and diary.shorten("a<system-reminder>b</system-reminder>") == "a"
assert diary.SECRET.sub("", "ghp_" + "a" * 36) == ""

with tempfile.TemporaryDirectory() as root:
    diary.DIARY = root + "/diary"
    today = datetime.date.today()
    yesterday = today - datetime.timedelta(days=1)
    asked = []
    diary.collect = lambda days: {yesterday: {"f": ("shop", [("User", "hi")])}}

    def broken(*_):
        raise RuntimeError("login ended")

    def works(model, *_):
        asked.append(model)
        return "## shop\n- **Done:** x" if model == "sonnet" else "## Suggestions\n- [ ] **y**"

    def next_hour():
        if os.path.exists(diary.DIARY + "/.checked"):
            os.remove(diary.DIARY + "/.checked")
        diary.main()

    # The first message says what will happen, once
    diary.prepare()
    assert "starting with the last 7 days" in diary.notice(today) and diary.notice(today) is None

    # A failing run keeps the day for the next hour, and warns from the third time in a row
    diary.ask = broken
    tomorrow = today + datetime.timedelta(days=1)
    next_hour(), next_hour()
    assert "failed" not in diary.notice(tomorrow)
    next_hour()
    assert diary.pages() == [] and "failed 3 times" in diary.notice(tomorrow + datetime.timedelta(days=1))

    # Within the hour, or while another session is writing, nothing runs
    diary.ask = works
    diary.main()
    open(diary.DIARY + "/.lock", "w").close()
    next_hour()
    assert asked == [] and diary.pages() == []

    # A lock of a killed run does not block for ever
    os.utime(diary.DIARY + "/.lock", (0, 0))
    next_hour()
    assert diary.pages() == [yesterday] and "## [[shop]]" in diary.read("%s/%s.md" % (diary.DIARY, yesterday))
    assert not os.path.exists(diary.DIARY + "/.failures") and not os.path.exists(diary.DIARY + "/.lock")

    # The review of last week is written once, and announced until its suggestions are marked
    monday = today - datetime.timedelta(days=today.weekday() + 7)
    diary.write("%s/%s.md" % (diary.DIARY, monday), "# x\n")
    next_hour(), next_hour()
    assert asked.count("opus") == 1
    review = diary.glob.glob(diary.DIARY + "/reviews/*.md")[0]
    later = [today + datetime.timedelta(days=n) for n in (5, 6)]
    assert "suggestions waiting" in diary.notice(later[0])
    diary.write(review, diary.read(review).replace("- [ ]", "- [x]"))
    assert diary.notice(later[1]) is None

    # Imported instruction files are part of the review
    diary.CONFIG = root
    diary.write(root + "/CLAUDE.md", "a\n@extra.md\nmail me@example.com\n")
    diary.write(root + "/extra.md", "b")
    assert [text for _, text in diary.instructions()] == ["a\n@extra.md\nmail me@example.com\n", "b"]
print("ok")
