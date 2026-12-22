# Code review — consistency of ADR 0010 and ADR.spec.md after their joint revision

- **Scope:** the changes that five commits made to two texts.
  The record [ADR 0010](../adr/0010-rest-error-replies-jdssc-does-not-expect.md), status Proposed, and the format specification [ADR.spec.md](../adr/ADR.spec.md).
  The commits are `33db7d9`, `d46e1c7`, `af30fa0`, `002a989` and `4777d88`.
  The review asks three things: does the record follow the spec, does the record agree with itself and with the code, and does the spec agree with itself.
- **Texts reviewed:** both at `4777d88`.
  The record has 2,855 lines, SHA-256 starting `a9380abadf38f067`.
  The spec has 2,596 lines, SHA-256 starting `fac2dcb2734db33d`.
  Below, "record :422" means line 422 of the record, and "spec :2080" line 2080 of the spec.
- **Review date:** 2026-12-22.
- **Method:** the eleven diffs of the record were taken out of its text and applied with `git apply` to copies of `63176f2`.
  The six option diffs were applied one at a time, and the five item diffs in order.
  The jdssc unit tests ran after each.
  The copy with all five item diffs is called "the prototype" below.
  A harness sent the REST calls of `rest.py` through the real proxy, on the current code and on the prototype, with a fake `requests` adapter in place of the appliance.
  A script checked the record against the checklist of the spec: anchors, anchor lines, the Table of Contents, the List of Tables, numbering, relative links and names.
  The counts of Table 2 were compared with the recordings of jdss-rest-api-spec at `d10f693`.
  A delegated check read every code reference and every count of the record against the code; what this review takes from it was run or read again first.
- **Not used:** a live appliance.
  A run shows what jdssc does with a reply, not that an appliance sends it.
- **Not reviewed again:** the design itself, and the handling of errors in the code.
  [The earlier review](code-review-jdssc-error-handling-and-adr-0010.md) covers both, for the text of 2026-12-18.
- **Fixes:** none were written with the review.
  A "Direction" line is a suggestion that was not tested.
- **Outcome:** the findings were acted on after the review, on the same day.
  The Outcome column of the table and [section 8](#8-outcome) say how.
  The entries of sections 1 to 4 describe the two texts as they were at `4777d88`, and their line numbers are those of that commit.
- **IDs:** C-nn.
- **Verdict legend:** CONFIRMED means a run or a script showed it.
  READ means the texts or the code show it, and no run was needed.
- **Between:** says which two things disagree.
  *Record* is the record against itself.
  *Record and code* is a statement of the record that the code or a run contradicts.
  *Record and spec* is a place where the record does not follow the spec, or does something the spec has no rule for.
  *Spec* is the spec against itself.
  *Tree* is the state of the working tree.
- **Other review:** while this review ran, another session added a section "Consistency review of 2026-12-22" to [adr-0010-rest-exception-handling-review.md](adr-0010-rest-exception-handling-review.md).
  That section was not committed when this document was written.
  [Section 5](#5-the-other-review) compares the two.

In form, the record follows the changed spec, and every mechanical check passes.
In content, this review has 27 findings on the two texts, and one on the working tree.
Each is a place where the record and the spec disagree, or where one of them disagrees with itself or with the code.
Four of them matter most.
The record promises a jdssc error for any success code that a call does not take, and keeps a Python error for code 204 (C-01).
The new form of a finding breaks the link to the Evidence part, in every record that has a finding (C-11).
Names were retired in three ways that the spec does not describe, and two of them left no trace (C-12, C-13).
The test "no recorded case, no bug" decided two cases only, and the spec does not hold it (C-14).

| ID | Finding | Between | Verdict | Where | Outcome |
|---|---|---|---|---|---|
| C-01 | An unexpected success code "ends in a jdssc error", but code 204 keeps its Python error | record | CONFIRMED | record :422, :807, :898, :916, :1013 against :840 | fixed |
| C-02 | 60 calls with 3,759 replies each do not give 229,299 cases | record | CONFIRMED | record :919, :2785 | fixed |
| C-03 | Five counts are left over or too wide | record and code | CONFIRMED | record :252, :189, :190, :146, :135 | fixed |
| C-04 | "The success codes stay as they are" stands next to an item that changes one | record | READ | record :239, :816 against :792 | fixed |
| C-05 | "Every REST call raises" does not hold for three probe calls | record and code | CONFIRMED | record :771, :989, :2840 | fixed |
| C-06 | The guarantee of stage 2 for a reply that is not JSON is wider than its diff | record and code | CONFIRMED | record :884, :2854 | question 14 |
| C-07 | "200 without data" for a target attach covers two bodies with two outcomes | record and code | CONFIRMED | record :796, :1012 | question 15 |
| C-08 | Stage 1 still widens two destructive handlers, against priority 1 | record | CONFIRMED | record :225, :946 | question 13 |
| C-09 | Three statements about the current code do not hold | record and code | READ | record :940, :164, :84 | fixed |
| C-10 | A known issue says that no recording shows its reply, and one does | record and code | CONFIRMED | record :2743 | fixed |
| C-11 | The link `#evidence` opens the Evidence aspect of the first bug | record and spec | CONFIRMED | record :41, :2546; spec :2187, :2444, :2513 | link fixed, question 16 |
| C-12 | An implementation item carries a Supersedes aspect, which the spec gives to findings only | record and spec | READ | record :842; spec :860, :2091 | fixed in the spec |
| C-13 | Three names were dropped without a trace | record and spec | CONFIRMED | spec :674 | question 17 |
| C-14 | The test for a bug decided two cases, and four findings would not pass it | record and spec | READ | record :721, :845, :146, :1302 | question 12 |
| C-15 | One change of the spec has no decision, and three have one | record and spec | READ | record :518–631, :1085–1087 | decision 11 |
| C-16 | "The specification" is a source without a row, a rank or a definition | record and spec | READ | record :138, :2548, :2558 | fixed |
| C-17 | The ID sources map F-16, and leave out D1, D10, D11 and Issue 10 | record and spec | READ | record :2598; spec :698 | fixed |
| C-18 | Evidence and dates stand in What changes and in decisions | record and spec | READ | record :816–836, :648, :727, :820 | fixed in part |
| C-19 | The option adopted in Group 2 holds a part that the other two do not weigh | record and spec | READ | record :299, :238 | fixed |
| C-20 | Two entries lack the diagram that the spec asks for, and one says that nobody has the fault | record and spec | READ | record :1326, :2619, :2643 | fixed |
| C-21 | Smaller points of form | record and spec | READ | record :2670, :1045, :64, :240, :721 | fixed in part |
| C-22 | The table of aspects has no Supersedes | spec | READ | spec :2080 against :862, :988, :2457 | fixed |
| C-23 | "No dates in the body" stands against two aspects that need a date | spec | READ | spec :411 against :888, :895 | fixed |
| C-24 | Code segments are described in three ways | spec | READ | spec :1789, :1260, :2471 | question 18 |
| C-25 | The checklist fails a record for its own registered names | spec | READ | spec :1472 | fixed |
| C-26 | Two sentences on a name without a heading disagree | spec | READ | spec :819 against :656 | fixed |
| C-27 | The rule that lists what is named leaves out code segments | spec | READ | spec :507 | fixed |
| C-28 | The index holds a staged deletion of a file that the record links | tree | CONFIRMED | `docs/issues/jdssc-failed-reply-without-error-object.md` | left |

## 1. The record against itself and against the code

### C-01. An unexpected success code "ends in a jdssc error", but code 204 keeps its Python error
**record :422, :807, :898, :916, :1013 against :840** — CONFIRMED, record

Five places say that a success code which a call does not take ends in a jdssc error that names the code.
They are decision 2 (:422), the bold line of `impl_plugin_jdssc_rest_unexpected_success_code_reported_as_jdssc_error` (:807), the changelog item (:898), Consequences (:916) and Testing step 8 (:1013).
None of them names an exception.
The same item states one in its "What must hold" (:840): "four of the calls raise `KeyError`" on a 204 reply.
Decision 10 (:716–721) leaves that reply as it is, and Measurements counts 220 Python errors from it (:2793).

**Evidence:** each of the 59 calls that send a request themselves got a success code with `"error": null`, and code 204 without a body.
The table counts the calls that raised a Python error.

| Reply | Current code | Prototype |
|---|---|---|
| 200 | 8 Python errors | none; a jdssc error that names code 200 |
| 201 | 33 Python errors | 1 Python error, in `is_target`, which takes 201 and reads its data |
| 202, 203 | 56 Python errors | none; a jdssc error that names the code |
| 204 | 44 Python errors | 44 Python errors |

Of the eight calls of Table 2, four raise `KeyError: 'error'` on a 204 reply with the prototype: `extend_lun`, `create_target`, `attach_target_vol` and `extend_nas_volume`.
`create_share` raises a jdssc error that names code 204, and the three delete calls take the code.

**Failure:** a test built from step 8 with code 204 fails for four of the eight calls.
The changelog line would say something that the release does not do.

**Direction:** name the exception in the five places, or say "a success code other than 204".
Decision 10 can stay as it is.

### C-02. 60 calls with 3,759 replies each do not give 229,299 cases
**record :919, :2553, :2765, :2782–2785** — CONFIRMED, record

The record says that every one of the 60 calls got 3,759 replies, and that the run had 229,299 cases.
60 times 3,759 is 225,540.
229,299 is 61 times 3,759.

`rest.py` has 61 public methods.
The sixty-first is `get_active_host`, which sends no request (`rest.py:132-134`).
So the run most likely counted it.

The other totals of the run agree with each other: 2,226 less 1,983 is 243, and 220 and 23 make 243.
220 is 44 calls times five kinds of data.

**Direction:** say what the sixty-first case was, or correct the total.
Risk 6 (:957–960) uses this run as its guard.

### C-03. Five counts are left over or too wide
**record :252, :189, :190, :146, :135** — CONFIRMED, record and code

- **"The 59 calls keep their code"** (:252).
  Every other place says 60, and Measurements says that the earlier runs counted 59 (:2767).
  59 methods send a request themselves, and `make_readonly_lun` sends one through `modify_property_lun`.
- **"Eight calls take one success code"** (:189, :413, :808).
  39 calls take one code: 31 take 200 only, five take 201 only, and three take 204 only.
  The eight of Table 2 are those whose one code is 201 or 204.
  Each of the 31 also raises a Python error today for another success code, such as `get_lun` for 201.
- **"Seven calls, such as a snapshot create, take 200, 201 or 204"** (:190).
  16 calls test `in (200, 201, 204)`.
  Seven of them read the error object in the same test, as `rest.py:1061` does, and so raise `KeyError` on a 204 reply.
  The other nine test the code alone, as `rest.py:374` does, and three of those are not deletes: `modify_lun`, `modify_property_lun` and `snapshot_rollback`.
  Decision 10 uses "seven" correctly, since it speaks of the 44 calls that fail on a 204 reply (:719).
- **"57 of the 60 calls" for "a failure code without an error object"** (:146, :1131).
  The count holds for codes 400, 500 and 503.
  At 404 it is 43, since 14 calls answer a 404 before they read the error object.
  At 409 it is 56, since `create_target` does the same.
- **"Forty more lines test … and raise `TypeError` for the same reply"** (:135, :1110–1115).
  There are forty such lines, and 18 of them can raise for `"error": null`.
  The other 22 stand behind a test of the error object, as `rest.py:350-351` does.
  This count comes from the delegated check, and one guarded line was read again.

**Direction:** correct :252.
Name the eight and the seven by what sets them apart.
Give the code with "57 of the 60".

### C-04. "The success codes stay as they are" stands next to an item that changes one
**record :239, :816 against :344, :792** — READ, record

The opening of Options considered says: "The success codes stay as they are" (:239).
The last item of stage 1 says: "The codes of the calls stay as they are" (:816).
The Decision lets `attach_target_vol` take code 200 as well as 201 (:344), and the item before does it (:792).

**Direction:** add "but for a target attach" to both sentences.

### C-05. "Every REST call raises" does not hold for three probe calls
**record :771, :989, :2840** — CONFIRMED, record and code

Three places say that every REST call raises `JDSSException` for a failed reply.
They are "What must hold" of the first item (:771), Testing step 1 (:989) and the first rule (:2840).

**Evidence:** with code 500 and `"error": null`, the prototype gave 56 jdssc errors and three returns among the 59 calls that send a request.
`is_pool_exists`, `is_lun` and `is_target` returned `False` (`rest.py:150-153`, `:297-299`, `:528-529`).
The stage 1 diff does not touch them.
The record's own Table 1 has them as the three of 60 that raise no Python error today.

The earlier review has this as E-08 and R-04.
The text of stage 1 was written again since, and says the same.

**Direction:** say "raises, or answers `False` in the three probe calls", or decide what a probe call does with a failed reply.

### C-06. The guarantee of stage 2 for a reply that is not JSON is wider than its diff
**record :884, :2854** — CONFIRMED, record and code; found by the other review

"What must hold" of the second item of stage 2 says: "When no attempt succeeds and no OS error came, a reply that was not JSON makes the call raise `JDSSResponseDecodeException`" (:884).
The third rule says the same (:2854).

The loop keeps a decode error only when it leaves the inner retry of `_send_with_retry` (`rest_proxy.py:252-263`).
When a later try inside that retry ends in another error, the decode error is gone.

**Evidence:** `get_lun` on the prototype, with one host and two rounds.

| Replies | Sends | Result |
|---|---|---|
| an HTML page with code 502 every time | 10 | `JDSSResponseDecodeException` |
| the page four times, then a refused connection every time | 6 | `JDSSCommunicationFailure` |
| the page once, then a refused connection every time | 3 | `JDSSCommunicationFailure` |
| a refused connection once, then the page every time | 6 | `JDSSResponseDecodeException` |

The run of Measurements with a page from one host and a refused connection from the other (:2806) does not meet this case, since each host answers the same way every time.

**Direction:** keep the reply where it is first decoded, or narrow the sentence to "a reply that was not JSON on the last try of a send".

### C-07. "200 without data" for a target attach covers two bodies with two outcomes
**record :794–797, :1012** — CONFIRMED, record and code; found by the other review

The item says: "A reply of 200 without data returns `None`" (:796).
Testing step 8 says: "A target attach answered 200 without data … succeeds" (:1012).
The vendor's specification says "End-point doesn't return any data" and "HTTP code 200 is returned".
It does not say whether the body is empty, or JSON with `"data": null`.
`_send` decodes the body of every reply but a 204 (`rest_proxy.py:275-287`).

**Evidence:** `attach_target_vol` on the prototype, with one host and two rounds.

| Reply | Sends | Result |
|---|---|---|
| 200, body `{"data": null, "error": null}` | 1 | returns `None` |
| 200, body `{}` | 1 | returns `None` |
| 200, empty body | 10 | `JDSSResponseDecodeException` |
| 201 with the LUN | 1 | returns the LUN |

With an empty body the POST goes out five times in each round, and the attach fails.
The run of Measurements with "all five cases" (:2799) used JSON bodies.

**Direction:** say in the item and in step 8 which body is meant.
If the empty body is meant, the item needs one more line in `_send`.

### C-08. Stage 1 still widens two destructive handlers, against priority 1
**record :225, :936, :946–948** — CONFIRMED, record; carried over from the earlier review

Priority 1 is "No regression and no new bug" (:225).
The change from completing the error object in the proxy to reading each field with a default did not change what the handlers of the driver do.

**Evidence:** two scenarios of the earlier review, run again on the prototype with code 503 and `"error": null`.

| Scenario | Current code | Prototype |
|---|---|---|
| a CHAP user create fails while a disk is attached | `AttributeError`, one POST | jdssc error, one POST, then a DELETE of the target |
| the snapshot list fails during a snapshot delete | `AttributeError`, one GET | returns normally after one GET, and sends no DELETE |

These are E-03 and E-01 of the earlier review.
E-02 and E-04 to E-07 were not run again.

The record says in general that "a handler that goes on after a jdssc error would also go on after replies that stop jdssc today" (:936).
Risk 2 names the disk delete only, and its guard is the warning of `_delete_volume` (:946–948).
That warning does not reach the two handlers above.

**Direction:** list the handlers in risk 2, or record them as known issues out of scope, which the spec now has a form for.

### C-09. Three statements about the current code do not hold
**record :940–941, :164, :84** — READ, record and code; from the delegated check, read again

- **Risk 1** says of nine command handlers: "They would log the error's message instead" (:941).
  Four of the nine have a handler for a jdssc error after the one for a communication failure: `nas_snapshot.py:169`, `volume.py:252`, `share.py:118` and `snapshot.py:160`.
  Five have none: `shares.py:137`, `volumes.py:179`, `:220`, `:283` and `pool.py:101`.
  An OS error there leaves the command and ends in the traceback of `jdssc/bin/jdssc:443-447`.
  The record names this for `list_volumes`, and not for `pool.py:101`.
  "Those five would exit with status 1" holds, three by `exit(err.errcode)` and two by the traceback.
- **"The plugin cuts one jdssc call to 117 seconds, and most calls ask for 118"** (:164).
  The calls do ask for 118, and the plugin limits the timeout to 117 seconds (`Common.pm:1462-1463`).
  It then stops the process one second after that timeout (`Common.pm:1481`).
  So a call is cut at 118 seconds, not at 117.
- **A Python error "passes every handler"** (:84, :1116).
  Three handlers of the driver catch any exception around a REST call: `driver.py:1095-1096`, `:2280` and `:2365`.
  The first one is the target delete inside `_detach_volume`, the code that ADR 0011 replaces.
  The example of the record, the disk delete, is right.

### C-10. A known issue says that no recording shows its reply, and one does
**record :2743** — CONFIRMED, record and code; found by the other review, and R-07 of the earlier review

`kisoofs_plugin_jdssc_rest_success_reply_without_expected_data_key_raises_key_error` lists `get_targets_page` (:2730), and says: "No recording shows such a reply" (:2743).
The recordings hold the reply to the request of that call, a GET of the target list, with an array as `data`: 312 times on JovianDSS 1 and 173 on JovianDSS 2.
`get_targets_page` reads `resp['data']['entries']` (`rest.py:2138-2140`).

**Direction:** set the recorded array apart from the hand-made `"data": {}`.
By the test of C-14, the recorded one is the stronger case.

## 2. The record against the spec

### C-11. The link `#evidence` opens the Evidence aspect of the first bug
**record :41, :2546, :1134; spec :2187, :2444, :2513** — CONFIRMED, record and spec

Since `33db7d9`, a finding is described in subsections, and one of them has the heading `##### Evidence`.
The Appendix also has a part with the heading `### Evidence`.
The parts stand in alphabetical order, so Bugs comes before Evidence.
GitHub gives the anchor `#evidence` to the first heading with that text, and numbers the later ones.

In the record, six bugs come first, so the part Evidence gets `#evidence-6`.
The entry of the Table of Contents (:41) and the anchor line of the part (:2546) both link `#evidence`.
They open the Evidence aspect of the first bug (:1134).

The skeleton of the spec produces the same in every record that has a finding (spec :2187, :2444, :2513).
The spec knows that aspect anchors are numbered by position (spec :880–882), and did not see that one aspect shares its name with a part.
Its check "every `](#anchor)` resolves to a heading" (spec :1449) passes, since the link resolves, to the wrong heading.
No other aspect shares its name with a part.

**Direction:** rename the aspect or the part in the spec, for example the part to "Evidence sources".
The record then follows.

### C-12. An implementation item carries a Supersedes aspect, which the spec gives to findings only
**record :842–845; spec :860–862, :984–988, :640, :2091** — READ, record and spec

`impl_plugin_jdssc_rest_unexpected_success_code_reported_as_jdssc_error` ends with a heading `##### Supersedes` (:842).
It gives the name of the bug that the item replaced.
The user asked for this change of kind, and decision 2 quotes them (:448–449).

The spec gives the aspect Supersedes to a finding and to a known issue out of scope (spec :860–862, :984–988).
It describes an implementation item as prose (spec :640).
It rules out "a `#####` heading that is not an aspect" (spec :2091).
Its mapping of common changes has a finding that becomes a known issue (spec :1421–1424), and no finding that becomes an item.

**Direction:** add the case to the spec: a finding that later work covers becomes an item, and the item gives the old name.

### C-13. Three names were dropped without a trace
**spec :674–679, :705–709** — CONFIRMED, record and spec; the first two found by the other review as well

| Name | In the record | Now |
|---|---|---|
| `impl_plugin_jdssc_rest_proxy_failed_reply_error_object_completed` | `91d93cc` to `af30fa0` | no mention |
| `diff_plugin_jdssc_rest_proxy_failed_reply_error_object_completed` | `d46e1c7` to `af30fa0` | no mention |
| `bug_plugin_jdssc_rest_no_content_reply_without_error_field_raises_python_error` | `002a989` only | no mention |

All three commits are pushed.
The first two went when decision 8 chose the other option of Group 1.
The third went with decision 10, which speaks of it without its name (:727).

The spec says that a name "is unique across the records", and that a new name "is checked against the name headings and the Supersedes aspects of every record" (spec :674–679).
A name that is neither a heading nor in a Supersedes aspect cannot be found by that check.
The spec has a rule for a name that is replaced (spec :705–709), and none for a name that is withdrawn.

The registry of pve-testing still lists the `impl_` name as stage 1 of ADR 0010 (`issues/design-items.md:20`).
It also says "56 of the 59" for the first bug (`issues/bugs.md:18`), where the record now says 57 of 60.
The registry is closed, so both rows stay as they are.

**Direction:** say in the spec what becomes of a withdrawn name.
One way is a list of withdrawn names in ID sources, which the check then reads.

### C-14. The test for a bug decided two cases, and four findings would not pass it
**record :721, :845, :146, :1302, :1175, :1341; spec :865** — READ, record and spec

Decision 10 drops a finding for a 204 reply, "since no request of these calls is recorded with that code" (:721).
The Supersedes aspect of the item for a success code says: "No specification or recording gives such a code, so the case is work that stage 1 covers, not a fault met in use" (:845).

The same test, put to the six bugs of the record:

| Bug | A recorded or documented case |
|---|---|
| a failed reply without an error object | none: Table 1 says "Recorded: No" (:146), and the gap says so (:2571) |
| an error object without `errno` | recorded, for a path and for names that jdssc does not send (:1175–1176) |
| an error object without `class` | recorded on JovianDSS 2 |
| a general error that names no HTTP code | a live run (:1251) |
| an OS error reply that ends as a communication failure | none: "No recording shows either class" (:1302) |
| a reply that is not JSON | recorded, for names with an encoded slash (:1341) |

The first bug carries the Problem statement, and the fifth carries stage 2.
Neither has a recorded case.

The spec does not hold the test.
It takes "a recording, a live run, a code reading, or another document's finding" as evidence (spec :865).

**Direction:** decide how far the test reaches.
If it holds for every finding, write it into the spec, and say in the record why the first and the fifth bug stay.
If it holds for success codes only, say that in decisions 2 and 10.

### C-15. One change of the spec has no decision, and three have one
**record :518–631, :1085–1087** — READ, record and spec

Decisions 5, 6 and 7 record three changes of the spec: the kind `kisoofs_`, findings in subsections, and imported names.
Each has a line in Advice (:1085–1087).
The spec asks for this: a choice of form "is one entry in a record's Tactical decisions" (spec :263–273).

The fourth change, of `d46e1c7`, has neither a decision nor a line in Advice.
It added the kind `diff_` and the group headings of Options considered.

**Direction:** add the decision, or say in the spec which changes of form need one.

### C-16. "The specification" is a source without a row, a rank or a definition
**record :138, :2548–2559, :2816–2831** — READ, record and spec

Decision 2 rests on what "the specification" documents, and Table 2 has a column for it.
The record uses the word from :138 on, and does not say which specification it means.
Terms (:2816–2831) does not hold it.

Table 5, the evidence sources (:2548), has no row for it.
The sentence on which source wins says only: "The recordings win over the comments in the code" (:2558).
Decision 2 settles a case where the specification and the recordings differ, by taking both codes.
The spec asks for "one sentence on which source wins when two disagree" (spec :2020).

**Direction:** add the row, the term, and the rank of the specification against the recordings.

### C-17. The ID sources map F-16, and leave out D1, D10, D11 and Issue 10
**record :2598–2605; spec :698–700** — READ, record and spec

The spec says: "The older letter-and-number IDs that a record cites are mapped in its ID sources table" (spec :698–700).
Table 6 maps F-16 (:2603).
The Found by aspects cite D10 (:1142, :1221), D1 (:1306), D11 (:1346, :2667) and Issue 10 of `ISSUES.md` (:1251).
None of them has a row.

### C-18. Evidence and dates stand in What changes and in decisions
**record :816–836, :648, :727, :820, :2767, :2796; spec :411–417, :1779** — READ, record and spec

- Table 2 and the counts of the recordings stand under an implementation item (:816–836).
  Context states the same facts (:188–195).
  The spec says of What changes: "Not: the argument for the decision told again" (spec :1779), and puts counts under Measurements.
  The user asked for the table when the case was still a bug (:442–443), and it moved with the case.
- The spec says: "No history and no dates in the body" (spec :411–417).
  The record has a date or a piece of history at :648, :727, :820, :2767 and :2796.
  C-23 says where the spec itself stands against that rule.

### C-19. The option adopted in Group 2 holds a part that the other two do not weigh
**record :289–334, :238–240** — READ, record and spec

Group 2 is headed "the error of the OS error hook".
Its adopted option also keeps the error of a reply that is not JSON, and adds an exception class (:299–302).
The other two options say nothing about such a reply.
So the three cannot be compared on it.

The opening of Options considered names two parts and two things decided elsewhere (:238–240).
It does not name the reply that is not JSON, which the Problem statement has (:87), as decided by question 9.
The skeleton asks for it: "what was decided as questions instead" (spec :2245–2246).

### C-20. Two entries lack the diagram that the spec asks for, and one says that nobody has the fault
**record :1326–1331, :2619–2623, :2643** — READ, record and spec; found by the other review

The spec says that a fault which runs through several functions "gets a call graph", and one which runs between processes or hosts "gets a `sequenceDiagram`" (spec :871–874).
The bug on a reply that is not JSON runs through the appliance, the inner retry and the request loop, and is told in sentences (:1326–1331).
So is the known issue on `list_volumes`, which runs through the REST call, the driver, the command and the handler of `jdssc/bin/jdssc` (:2619–2623).

That known issue says under Left to: "Nobody yet: no record or issue takes it" (:2643).
E-19 of the earlier review records the fault.

### C-21. Smaller points of form
**record :2670, :1045, :64, :240, :721** — READ, record and spec

- The known issue on the plain-text 401 gives its reason under Why out of scope, and no link (:2670–2673).
  The spec asks for a link to "the decision, question or option that leaves the issue" (spec :989–990).
- The link to the registry is fixed at commit `f259362` of pve-testing (:1045).
  That commit holds none of the record's names.
  They came with `1ca90ba`.
- The `Date:` line reads "decision taken 2026-12-21; written down 2026-12-17" (:64).
  The skeleton has the date first, then the decision in brackets (spec :2205).
- "Later work" (:240, :345) is a term that the spec's own example rules out (spec :132).
- Decision 10 says "The record lists no finding" (:721).
  The spec asks for "this document" (spec :475–481).
- One relative link of the issue file points to ADR 0011, which is not on this branch (`jdssc-failed-reply-without-error-object.md:4`).

## 3. The spec against itself

### C-22. The table of aspects has no Supersedes
**spec :2080–2083 against :862, :988, :2457** — READ, spec

`af30fa0` added the aspect Supersedes to the section on findings (spec :862), to the section on `kisoofs_` (spec :988) and to the skeleton (spec :2457, :2566).
The section Appendix gives "the aspects in the order below" in a table (spec :2073–2083).
That table ends with Assigned to, and with Left to.
The same section rules out "a `#####` heading that is not an aspect" (spec :2091).
Read alone, it makes every Supersedes heading wrong.

### C-23. "No dates in the body" stands against two aspects that need a date
**spec :411–417 against :888, :895** — READ, spec

`rule_adr_text_no_history_no_dates_in_body` says that "dates belong to Metadata and Advice".
The aspect Found by "gives the date" (spec :888).
The aspect Supersedes gives the old name "with the date and why the understanding changed" (spec :895–896), which is history as well.
The rule names no exception.

**Direction:** say in the rule that the Appendix may date a finding and a retired name.

### C-24. Code segments are described in three ways
**spec :1789–1796, :2015, :1258–1261, :2471–2473** — READ, spec

- What changes keeps the mechanism in the item, "except the code of a critical algorithm", and adds: "Not: code written out where its shape is enough" (spec :1789–1796).
  The table of Appendix parts says the same of Code segments (spec :2015).
- The section on `diff_`, added in `d46e1c7`, says: "The diff of an implementation item holds the item's whole change" (spec :1260–1261).
- The skeleton shows, under a `diff_` heading and a line "Diff of", a block of `<language>` with "the code of the critical algorithm" (spec :2471–2473).

The record follows the second, and holds a diff of 530 lines for one item.
By the first, that diff does not belong in the record.

One sentence next to these is unreadable: "It isser should include code, diff, alorithm in mermaid format or reference one in Appendix under Code segments" (spec :1198).
It is older than the five commits, from `8df1db4`.

### C-25. The checklist fails a record for its own registered names
**spec :1472–1474** — READ, spec; found by the other review as well

The checklist says that no other record holds a name that the record defines, "and the registry of names, closed on 2026-12-21, does not hold it".
The registry holds every name of ADR 0009, and the names that ADR 0010 had on 2026-12-18.
So both records fail the check as it is written.
The rule itself puts the check to a new name (spec :678–679, :689–691).

**Direction:** "does not hold it for another record".

### C-26. Two sentences on a name without a heading disagree
**spec :819–820 against :656–658** — READ, spec; found by the other review as well

The rule says: "A name that has no heading in any record is written in code font without a link" (spec :656–658).
The summary under References says: "A name without a heading in the record is written in code font, without a link" (spec :819–820).
For a name of another record, the first asks for a link and the second for code font.
ADR 0010 imports no name, so it does not meet the case.

### C-27. The rule that lists what is named leaves out code segments
**spec :507–511** — READ, spec

`rule_adr_names_entries_named_not_numbered` lists findings, known issues, gaps, rules, options, items and decisions.
The two rules after it name the code segment as well (spec :528–530, :641).

## 4. The working tree

### C-28. The index holds a staged deletion of a file that the record links
**`docs/issues/jdssc-failed-reply-without-error-object.md`** — CONFIRMED, tree

`git status` shows the file as deleted in the index, and as untracked on disk.
The file is in `4777d88`, and the copy on disk is the same.
A plain `git commit` would delete it.
The record links it in five places (:1042, :1079, :1137, :1146, :1346).

When the review started, at 01:13, the index also held the spec as it was before `af30fa0`.
Another session set that entry right at 01:20.

**Direction:** `git restore --staged docs/issues/jdssc-failed-reply-without-error-object.md`.

## 5. The other review

The section "Consistency review of 2026-12-22" of [adr-0010-rest-exception-handling-review.md](adr-0010-rest-exception-handling-review.md) has eight points.
It was written apart from this review, at the same time.

| Its point | Here |
|---|---|
| 1. Stage 1 still widens destructive handlers | C-08: two of its four scenarios run again |
| 2. The 200 attach leaves the body open | C-07: run again, same result |
| 3. Decision 9 can lose the reply | C-06: run again, same result |
| 4. Two test criteria disagree with the code | C-01 and C-05 |
| 5. The total of the run, and the recorded target list | C-02 and C-10 |
| 6. The registry check, the registry link, and two dropped names | C-25, C-21 and C-13 |
| 7. Two instructions for an imported name | C-26 |
| 8. Two entries without a diagram, and "nobody" for a recorded fault | C-20: read, and agreed |

The two reviews agree on every point they share.
Its point 4 adds that a field of the wrong type, such as a number as `message`, still raises `TypeError` in `get_lun`; this review did not run that.
It did not run the unit tests, and this review did.
It reports the local links of the record as sound, which C-11 qualifies: the link resolves, to another heading.

This review adds C-03, C-04, C-09, C-11, C-12, C-14 to C-19, C-22 to C-24, C-27 and C-28.

## 6. What holds

- **The diffs.**
  Each of the six option diffs applies alone to `63176f2`, and the five item diffs apply in order.
  The 184 unit tests of jdssc pass after each.
  The option diffs have ten lines of context, and the diff for a target attach also applies alone.
- **The code references.**
  All 83 links to a line of code point at what the sentence says, from the delegated check.
  Table 2 was run as well: at code 200, each of the eight calls raises the error that its last column names.
- **Table 2 and the recordings.**
  Every code and count of the table equals the summary line of the recording that it links, and the sums 4,459 and 2,210 are right.
  Code 204 is recorded for deletes only.
  The database of raw replies on the review machine counts one run more for three of the requests, with the same codes.
- **The counts of stage 1.**
  108 lines in 33 calls, in 40 tests, 62 index reads and 6 `get` reads, with 18 in `delete_lun` and 7 in `modify_lun`.
  The stage 1 diff removes 108 lines.
- **The checklist of the spec.**
  Every internal link resolves, and every `##` and `###` heading has its anchor line.
  The Table of Contents and the List of Tables match the headings and the captions.
  Risks, steps, key observations, priorities, questions and tables are numbered without a gap.
  Every relative link points to a file and to a heading that exist.
- **The names.**
  Each name has one heading.
  The three superseded names stand in Supersedes aspects only.
  No name is shared with ADR 0009, and no name of another record is used.
- **The new forms.**
  The aspects of all ten findings and known issues stand in the order of the spec.
  The parts of the Appendix are in alphabetical order.
  The two groups, their diffs and the section Related documents follow the spec.
- **The examples of the spec.**
  The three entries that the spec quotes from the record are the same as in the record.

## 7. Not checked

- The run with 3,759 replies was not repeated.
  Its counts of 2,226, 1,983, 146 and 10 are taken as written, and only their sums were checked.
- The vendor's specification was read for the target attach only.
  For the other seven requests of Table 2, the review read the line of the recording that quotes it.
- No live appliance was used.
  What an appliance sends with code 200 for a target attach is not known.
- The documents that the Found by aspects cite were not read, apart from their headings.
- ADR 0011 is not on this branch, and was not read.

## 8. Outcome

The user asked for two things: to fix the findings that need no decision of theirs, and to record the others as open questions.
The fixes are in the working tree, in the record and in the spec, and are not committed.
The open questions are numbers 12 to 18 of the record, under Open questions.
Each names its finding.

A finding counts as needing no decision where the code, the recordings, a decision of the record or the user's own words already give the answer.

### Fixed in the record

- **C-01.** The five places now say "a success code other than 204", or name decision 10.
- **C-02.** Measurements now says that the run covered every public method of the REST client: the 60 calls and `get_active_host`.
  The script and the saved output of the run show it: 61 methods, 3,759 replies each, 229,299 cases, with 2,226 Python errors on the current code and 243 with the prototype.
  The total was right, and the sentence before it was short by one method.
- **C-03.** "59 calls" is 60.
  The eight calls are those that "take 201 or 204 as their one success code".
  The seven are those that "read the error object in the same test".
  "57 of the 60" names code 500, and the bug gives 43 for code 404.
  The forty lines raise `TypeError` only where "no test of the error object guards" them.
- **C-04.** Both sentences now say "but for a target attach".
- **C-05.** The item, Testing step 1 and the rule now name the calls that return `False`.
  They are four, not three: `is_target_lun` returns `False` for a 404 as well.
  No question was needed: the recordings show code 500 for the request of `is_lun` in every run, as the usual answer for a volume that does not exist, so `False` is what the call is for.
- **C-09.** Risk 1 says which four handlers log the message, and which five end in the traceback.
  Context says that the plugin stops the process one second after its timeout of 117 seconds.
  The Problem statement says "the handlers of the driver and the commands, which catch jdssc errors".
- **C-10.** The known issue now gives the recorded array, for both releases.
  It also says that nothing calls `get_targets_page`: its one caller, `_list_targets`, is not used (`driver.py:1674-1702`).
  So the issue stays out of scope, with the right evidence.
  For five of the other six calls, the recordings were read again: each shows `entries` in one shape.
- **C-11.** The Table of Contents and the anchor line of the part now link `#evidence-6`.
  That is right today, and moves when a finding is added, so question 16 asks for the lasting answer.
- **C-15.** Decision 11 records the kind `diff_`, with the user's words of 2026-12-19.
  The words come from the transcript of the session that made the change.
  The group headings of Options considered have no decision: no words of the user on them were found.
- **C-16.** Table 5 has a row for the specification, Terms has the term, and a sentence gives its rank against the recordings.
- **C-17.** Table 6 has rows for D1, D10, D11, Issue 10, E-19 and the findings of this review that the questions cite.
- **C-18, in part.** The dates are gone from the item, from Measurements and from the Decision of decision 8.
  The sentence of decision 8 on the first proposal moved to its Original decision.
  Table 2 stays under its item: the user asked for the table with the entry, and decision 2 quotes them.
  The sentence on commit `002a989` in decision 10 stays: it stands in Original decision, which tells how the decision came.
- **C-19.** The opening of Options considered now says that the reply that is not JSON was decided as question 9.
- **C-20.** The bug on a reply that is not JSON has a sequence diagram, and the known issue on `list_volumes` a call graph.
  Both parse with Mermaid.
  Left to now names finding E-19.
- **C-21, in part.** The known issue on the plain-text 401 links Options considered, whose opening now names it.
  The link to the registry is fixed at `1ca90ba`, the commit that added the names of the record.
  "Later work" is "a later record", and "The record" is "This document".
  The `Date:` line stays: ADR 0009 writes it the same way, so the skeleton and both records differ.
  The link of the issue file to ADR 0011 stays: its target is on another branch.

### Fixed in the spec

- **C-12.** The section on `impl_` says that a finding whose case the work of a stage covers becomes an item, which gives the old name under Supersedes.
  The list of common changes and the skeleton have the case as well.
  This follows the user's words in decision 2, "make it impl_", and decision 2 now links the spec.
- **C-22.** Both rows of the table of aspects end with Supersedes.
- **C-23.** The rule on dates has an exception for the aspects Found by and Supersedes.
- **C-25.** The check reads "does not hold it for another record".
- **C-26.** The summary reads "no heading in any record", as the rule does.
- **C-27.** The rule lists code segments.

### Open questions of the record

| Question | Finding | Asks |
|---|---|---|
| 12 | C-14 | whether a fault needs a documented or a recorded reply to be a bug |
| 13 | C-08 | which handlers may go on after a reply that stops jdssc today |
| 14 | C-06 | whether the error of a reply that is not JSON outlasts a later failure of the same send |
| 15 | C-07 | which body a target attach answered 200 carries |
| 16 | C-11 | which heading keeps the anchor `#evidence` |
| 17 | C-13 | what becomes of a name that a record withdraws |
| 18 | C-24 | what the code segment of an implementation item holds, and what one sentence of the spec means |

### Left as it is

- **C-28.** The staged deletion is still in the index.
  It was not made by this review, so the review did not undo it.
  `git restore --staged docs/issues/jdssc-failed-reply-without-error-object.md` clears it.

### Checked after the changes

- The checklist script passes on the record: every internal link resolves, every `##` and `###` heading has its anchor line, the Table of Contents and the List of Tables match, and the numbering has no gap.
- The 29 links from the record to a heading of another file resolve, and its 93 links to a line of code point inside their files.
- No change touches the Code segments part, so the eleven diffs are the same bytes, and the runs of section 6 stand.
- The five diagrams of the record parse.
- Questions 12 to 18 are bullets with the number in bold, and no number stands twice.
