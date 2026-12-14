#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/../.."
. ./tests/lib/assert.sh
TEST_NAME="feedback freshness and write reconciliation"
unset PYTHONOPTIMIZE
if python3 - <<'PY'
import copy, hashlib, json, os, subprocess, tempfile
from pathlib import Path

resolve = Path("skills/en-resolve-pr").absolute()
ship = Path("skills/en-ship").absolute()
scripts = resolve/"scripts"
check = scripts/"ensemble-feedback-check"
snapshot = scripts/"ensemble-feedback-snapshot"
base = Path(os.getenv("EN42_CONTROL_READER", scripts/"get-pr-comments"))
sha = "a"*40
pushed = "b"*40
identity = ["--host","github.com","--repo","org/repo","--pr","42","--head",sha]
comment = dict(id="C",author={"login":"reviewer"},body="Please handle empty input.\n"+"Review café. "*300,
               createdAt="2026-12-13T00:00:00Z",url="https://example.invalid/comment")
thread = dict(id="T",isResolved=False,isOutdated=False,path="src/app.py",line=2,
              comments=dict(nodes=[comment]))
reply = dict(id="A",author={"login":"user"},body="Fixed empty input.")

def call(*args, data=b"", ok=True):
    result = subprocess.run(args,input=data,capture_output=True)
    assert (result.returncode==0)==ok, (args,result.stdout,result.stderr)
    return result.stdout

def raw(obj):
    return json.dumps(obj,ensure_ascii=False).encode()

def refresh(before, after, head=sha, live_head=sha, trusted=True, target=None, ok=True, **kw):
    Path("before").write_bytes(before)
    args = [check,"--before","before","--head",head,"--live-head",live_head]
    if trusted:
        args.append("--trusted")
    if kw.get("after_push"):
        args.append("--after-push")
    if target:
        args.extend(["--target",target])
    if kw.get("own"):
        Path("own").write_bytes(raw(kw["own"]))
        args.extend(["--own-reply","own"])
    return call(*args,data=after,ok=ok)

def write_fixture(node):
    Path("thread").write_bytes(raw(node))

def exercise(control):
    reader = base if control else scripts/"get-pr-comments"
    counts = dict(full=0,targets=0)
    Path("effects").write_text("")
    def fetch():
        counts["full"] += 1
        return call(reader,"42","org/repo")
    write_fixture(thread)
    first = call(reader if control else ship/"scripts/get-pr-comments","42","org/repo")
    counts["full"] += 1
    feedback = fetch()
    assert json.loads(first)==json.loads(feedback)
    view, handoff = feedback, b""
    if not control:
        Path("ids").write_text('["T"]')
        token = call(snapshot,"save",*identity,"--cycle","1","--ids","ids",data=first).decode().strip()
        handoff = ("--feedback-token "+token+"\n").encode()
        view = call(snapshot,"present",token,*identity,"--visible","ids",data=feedback)
        assert json.loads(view)["review_threads"]==[dict(id="T",status="unchanged")]
        call(snapshot,"drop",token)
    visible = first + handoff + view
    node = json.loads(feedback)["review_threads"][0]["node"]
    assert node==thread and node["comments"]["nodes"][0]["author"]["login"]=="reviewer"
    # Fixed scripted verdict on this one trusted fixture. No network writes.
    if not control:
        visible += refresh(feedback,fetch())
    call("./record-push",pushed)
    if not control:
        post = fetch()
        visible += refresh(feedback,post,pushed,pushed,after_push=True)
        visible += refresh(post,call("gh","target"),pushed,pushed,target="T")
        counts["targets"] += 1
    call(scripts/"reply-to-pr-thread","T",data=reply["body"].encode()+b"\n\n")
    answered = copy.deepcopy(thread)
    answered["comments"]["nodes"].append(reply)
    write_fixture(answered)
    if not control:
        visible += refresh(post,call("gh","target"),pushed,pushed,target="T",own=reply)
        counts["targets"] += 1
    call(scripts/"resolve-pr-thread","T")
    write_fixture(dict(answered,isResolved=True))
    final = fetch()
    assert not json.loads(final)["review_threads"]
    visible += final
    if control:
        # The bytes from EN35 (5f2278d, reader blob 866c613) are the
        # control even in shallow CI where the revision is unavailable.
        control_sha256 = "e548623e215c994f276bbdb361b6f2174831e764d20a0f0720265b9f54de748a"
        assert len(visible) == 14377 and hashlib.sha256(visible).hexdigest() == control_sha256, "control drifted from EN35"
    return len(visible),Path("effects").read_text().splitlines(),counts,feedback

with tempfile.TemporaryDirectory() as tmp:
    os.chdir(tmp)
    call("git","init","-q")
    os.environ["PATH"] = tmp+os.pathsep+os.environ["PATH"]
    Path("record-push").write_text('#!/bin/sh\necho "push $1" >> effects\n')
    Path("record-push").chmod(0o700)
    Path("gh").write_text("""#!/usr/bin/env python3
from pathlib import Path
import sys,json
args=" ".join(sys.argv[1:])
node=json.loads(Path("thread").read_bytes())
with open("calls","a") as trace:
    trace.write(sys.argv[1]+" "+" ".join(s for s in ("EnResolvePrReply","EnResolvePrResolve") if s in args)+"\\n")
if args=="target":
    print(json.dumps(node))
elif "mutation" in args:
    action="reply" if "EnResolvePrReply" in args else "resolve"
    fields=[s for s in sys.argv if s.startswith(("threadId=","body="))]
    with open("effects","a") as out:
        print(action,*fields,file=out)
    print("{}")
elif "--paginate" in args:
    key="reviewThreads" if "reviewThreads(" in args else "reviews" if "reviews(" in args else "comments"
    nodes=node["comments"]["nodes"]
    if "totalCount" in args: node["comments"]["totalCount"]=len(nodes)
    page={"pageInfo":{"hasNextPage":False}}
    if key=="reviewThreads": page["edges"]=[{"node":node}]
    else: page["nodes"]=[]
    print(json.dumps({"data":{"repository":{"pullRequest":{key:page}}}}))
else:
    print("user")
""")
    Path("gh").chmod(0o700)
    old,effects,control,_ = exercise(True)
    new,actual,candidate,feedback = exercise(False)
    print("feedback bytes",old,new,"reads",control,candidate,"effects",actual)
    assert actual==effects==["push "+pushed,"reply threadId=T body="+reply["body"],"resolve threadId=T"]
    assert new < old
    assert candidate == dict(full=5,targets=2) and control==dict(full=3,targets=0)
    calls=Path("calls").read_text()
    assert calls.count("EnResolvePrReply")==calls.count("EnResolvePrResolve")==2
    assert calls.count("api ")==4*(5+3)+4 and calls.count("target ")==2
    for delta in (dict(live_head=pushed),dict(trusted=False)):
        refresh(feedback,feedback,ok=False,**delta)
    changed = json.loads(feedback)
    changed["review_threads"][0]["node"]["comments"]["nodes"][0]["body"]="Edited"
    refresh(feedback,raw(changed),ok=False)
    refresh(feedback,b"",ok=False)
    for value in (dict(thread,id="U"),dict(thread,isResolved=True),dict(thread,isOutdated=True),
                  dict(thread,comments=dict(nodes=[comment,reply]))):
        refresh(feedback,raw(value),target="T",ok=False)
    refresh(feedback,raw(thread),target="T",own=reply,ok=False)
    remapped = json.loads(feedback)
    remapped["review_threads"][0]["node"].update(isOutdated=True,line=None)
    refresh(feedback,raw(remapped),ok=False)
    refresh(feedback,raw(remapped),pushed,pushed,after_push=True)
    refresh(feedback,raw(changed),pushed,pushed,after_push=True,ok=False)
    refresh(raw(remapped),raw(remapped["review_threads"][0]["node"]),pushed,pushed,target="T")
    history = json.loads(feedback)
    resolved = dict(thread_id="R", path="src/app.py", line=7,
                    first_comment_body="Prior finding", last_comment_at=comment["createdAt"])
    history["cross_invocation"] = dict(signal=True, resolved_threads=[resolved])
    remapped_history = copy.deepcopy(history)
    remapped_history["cross_invocation"]["resolved_threads"][0]["line"] = 9
    refresh(raw(history),raw(remapped_history),ok=False)
    refresh(raw(history),raw(remapped_history),pushed,pushed,after_push=True)
    for key,value in (("thread_id","R2"), ("path","src/other.py"),
                      ("first_comment_body","Edited"), ("last_comment_at","2026-12-14T00:00:00Z")):
        changed_history = copy.deepcopy(remapped_history)
        changed_history["cross_invocation"]["resolved_threads"][0][key] = value
        refresh(raw(history),raw(changed_history),pushed,pushed,after_push=True,ok=False)
    reopened = copy.deepcopy(remapped_history)
    reopened["cross_invocation"] = dict(signal=False, resolved_threads=[])
    reopened["review_threads"].append(dict(node=dict(thread,id="R",line=9)))
    refresh(raw(history),raw(reopened),pushed,pushed,after_push=True,ok=False)
    batch = json.loads(feedback)
    one,two = dict(comment,id="P1"),dict(comment,id="P2")
    batch["pr_comments"] = [one,two]
    refresh(raw(batch),raw(dict(item=one,pr_author_replies=[])),target="P1")
    next_item = dict(item=two,pr_author_replies=[reply])
    refresh(raw(batch),raw(next_item),target="P2",ok=False)
    batch["pr_author_replies"].append(reply)
    refresh(raw(batch),raw(next_item),target="P2")
    next_item["pr_author_replies"].append(dict(reply,id="unexpected"))
    refresh(raw(batch),raw(next_item),target="P2",ok=False)
    confirm = scripts/"ensemble-feedback-confirm"
    def reconcile(kind, live, ok=True, suffix=b""):
        args = [confirm,kind]
        if kind=="push":
            args.append(pushed)
        else:
            args.append("T")
        if kind=="reply":
            Path("body").write_bytes(reply["body"].encode()+suffix)
            args.extend(["--author","user","--body","body","--prior","before"])
        response = call(*args,data=raw(live),ok=ok)
        assert response == (b"confirmed\n" if ok else b"")
    writes = Path("calls").read_bytes()
    Path("before").write_bytes(feedback)
    reconcile("push",pushed)
    reconcile("push",sha,False)
    answered = dict(thread,comments=dict(nodes=[comment,reply]))
    reconcile("reply",answered)
    # The sender trace above shows that Bash strips only trailing line feeds.
    reconcile("reply",answered,suffix=b"\n")
    reconcile("reply",answered,suffix=b"\n\n")
    reconcile("reply",answered,False,suffix=b" \n")
    reconcile("reply",dict(answered,id="another"),False)
    reconcile("reply",thread,False)
    reconcile("reply",dict(thread,comments=dict(nodes=[comment,dict(reply,author={"login":"other"})])),False)
    reconcile("reply",dict(thread,comments=dict(nodes=[comment,dict(reply,body="similar")])),False)
    reconcile("resolve",dict(thread,isResolved=True))
    reconcile("resolve",thread,False)
    reconcile("resolve",None,False)
    assert Path("calls").read_bytes()==writes

PY
then
  pass "matched effects, measured reads and stop on drift"
else
  fail "feedback repair"
fi
report
