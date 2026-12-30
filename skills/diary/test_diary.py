#!/usr/bin/python3
"""Run: python3 test_diary.py"""
import datetime, json, os, sys, tempfile
sys.dont_write_bytecode = True
import diary

D = datetime.date
TODAY = D(2026, 12, 30)

# Which days are due
assert diary.missing_days(TODAY, [D(2026, 12, 29)]) == []
assert diary.missing_days(TODAY, [D(2026, 12, 24)]) == [D(2026, 12, d) for d in (25, 26, 27, 28, 29)]
assert len(diary.missing_days(TODAY, [])) == 30 and len(diary.missing_days(TODAY, [D(2026, 1, 1)])) == 30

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

# A failing run keeps the day for the next hour, and warns at the third time in a row
with tempfile.TemporaryDirectory() as root:
    diary.DIARY, warned = root, []
    yesterday = datetime.date.today() - datetime.timedelta(days=1)
    diary.collect = lambda days: {yesterday: {"f": ("shop", [("User", "hi")])}}
    diary.notify = warned.append

    def broken(*_):
        raise RuntimeError("login ended")

    works, diary.ask, diary.log = (lambda *_: "## shop\n- **Done:** x"), broken, lambda _: None
    for n in range(4):
        try:
            diary.main()
            assert False, "should have stopped"
        except SystemExit:
            pass
    assert diary.pages() == [] and len(warned) == 1
    diary.ask = works
    diary.main()
    assert diary.pages() == [yesterday] and not os.path.exists(root + "/.failures")
    assert "## [[shop]]" in diary.read("%s/%s.md" % (root, yesterday))

# An old month becomes one page, and its days move to the archive
with tempfile.TemporaryDirectory() as root:
    diary.DIARY = root
    os.mkdir(root + "/archive")
    for day in ("2026-11-02", "2026-11-30", "2026-12-01"):
        diary.write("%s/%s.md" % (root, day), "page " + day)
    diary.ask = broken
    diary.write_months(D(2027, 1, 4))  # 30 November is still in reach of a review
    try:
        diary.write_months(D(2027, 1, 5))
        assert False, "should have failed"
    except RuntimeError:
        assert len(diary.pages()) == 3  # nothing is archived without a month page
    diary.ask = lambda model, prompt, text: "## shop\n" + text
    diary.write_months(D(2027, 1, 5))
    assert diary.pages() == [D(2026, 12, 1)] and sorted(os.listdir(root + "/archive")) == ["2026-11-02.md", "2026-11-30.md"]
    assert diary.read(root + "/2026-11.md") == "# November 2026\n\n## [[shop]]\npage 2026-11-02\n\npage 2026-11-30\n"

# Imported instruction files are part of the review
with tempfile.TemporaryDirectory() as root:
    diary.HOME = root
    os.mkdir(root + "/.claude")
    diary.write(root + "/.claude/CLAUDE.md", "a\n@extra.md\nmail me@example.com\n")
    diary.write(root + "/.claude/extra.md", "b")
    assert diary.instructions() == [("~/.claude/CLAUDE.md", "a\n@extra.md\nmail me@example.com\n"), ("~/.claude/extra.md", "b")]
print("ok")
