# Code review — inconsistencies and open questions of ADR 0010

- **Scope:** two things.
  The record [ADR 0010](../adr/0010-rest-error-replies-jdssc-does-not-expect.md), status Proposed, read against itself.
  And its eight open questions, 12 to 19: can each be answered, and does it have a point.
- **Text reviewed:** the record at `3a02f84`, 3,137 lines, SHA-256 starting `d32e98a67db77095`.
  Below, "record :576" means line 576 of that text.
- **Review date:** 2026-12-23.
- **Method:** an independent reader went through the record, apart from the bodies of its diffs, and compared each statement with the others and with the code at `63176f2`.
  It applied the five item diffs of the record to a copy of that code, called "the prototype" below.
  What this review takes from the reader was read or run again first.
  A harness sent REST calls through the real proxy, on the current code and on the prototype, with a fake `requests` adapter in place of the appliance.
  The recordings of jdss-rest-api-spec at `d10f693` were searched for the replies that the open questions name.
  The user's words were read in the decisions of the record.
- **Not used:** a live appliance.
  A run shows what jdssc does with a reply, not that an appliance sends it.
- **Not reviewed:** the bodies of the eleven diffs, and the design itself.
  The mechanical form was checked by script before and after: anchors, anchor lines, the Table of Contents, the List of Tables, numbering, relative links and names.
- **Outcome:** the findings were acted on the same day, at the user's request.
  The Outcome column of the tables and [section 4](#4-outcome) say how.
  Sections 1 and 2 describe the record as it was at `3a02f84`, and their line numbers are those of that commit.
- **IDs:** N-nn for an inconsistency, and Q-nn for an open question, with the number of the question.
- **Verdict legend:** CONFIRMED means a run or a script showed it.
  READ means the texts or the code show it, and no run was needed.

The record holds together.
Nothing in it contradicts the Decision, and the counts and the code references that were checked are right ([section 5](#5-checked-and-consistent)).
Fifteen places say two different things, and four of them matter.
Decision 2 and Consequences promise a jdssc error for any success code that the specification does not document, and the item gives it in eight calls only (N-01).
Consequences, risk 1 and the changelog item say that the error of stage 2 changes when a reply is met in every attempt, and one such reply is enough (N-02).
A 204 reply is "left as it is", and stage 1 changes the text of its error in two calls (N-03).
Table 3 says that the commands are not affected, and risk 1 changes the exit status of five handlers (N-04).

Of the eight open questions, four could be answered from what the record, the recordings and the user's earlier decisions already hold: 13, 15, 16 and 19.
Four need the user: 12, 14, 17 and 18.
Question 12 overstates what hangs on it, and question 14 follows from the user's own words in decision 9, but changes a diff.

**Inconsistencies**

| ID | Finding | Verdict | Outcome |
|---|---|---|---|
| [N-01](#n-01-any-success-code-ends-in-a-jdssc-error-and-the-item-covers-eight-calls) | "Any other success code ends in a jdssc error", and the item covers eight calls | CONFIRMED | fixed |
| [N-02](#n-02-every-attempt-where-one-reply-is-enough) | "Every attempt", where one reply is enough | CONFIRMED | fixed |
| [N-03](#n-03-a-204-reply-is-left-as-it-is-and-its-error-text-changes) | A 204 reply is "left as it is", and its error text changes | CONFIRMED | fixed |
| [N-04](#n-04-the-commands-are-not-affected-and-five-handlers-change-their-exit-status) | The commands are "not affected", and five handlers change their exit status | READ | fixed |
| [N-05](#n-05-question-13-describes-risk-2-as-it-was) | Question 13 describes risk 2 as it was | READ | fixed, with question 13 |
| [N-06](#n-06-the-decision-counts-three-points-without-a-guard-and-there-are-four) | The Decision counts three points without a guard, and there are four | READ | fixed |
| [N-07](#n-07-question-12-and-question-19-disagree-on-how-far-the-test-was-put) | Question 12 and question 19 disagree on how far the test was put | READ | fixed |
| [N-08](#n-08-the-error-of-an-os-error-names-neither-the-request-nor-the-code) | The error of an OS error names neither the request nor the code | CONFIRMED | stated in the item |
| [N-09](#n-09-220-python-errors-on-code-204-and-44-seven-lines-later) | 220 Python errors on code 204, and 44 seven lines later | READ | fixed |
| [N-10](#n-10-stage-2-changed-no-outcome-for-a-reply-with-a-json-body) | "Stage 2 changed no outcome for a reply with a JSON body" | READ | fixed |
| [N-11](#n-11-a-future-work-part-links-each-known-issue-and-one-has-none) | A Future work part "links" each known issue, and one has none | READ | fixed |
| [N-12](#n-12-code-reading-alone-and-a-run-as-well) | "Code reading alone", and a run as well | READ | fixed |
| [N-13](#n-13-testing-cites-evidence-gaps-for-a-gap-that-is-not-there) | Testing cites Evidence gaps for a gap that is not there | READ | fixed |
| [N-14](#n-14-the-guard-of-risk-3-is-a-test-that-no-item-builds) | The guard of risk 3 is a test that no item builds | READ | reworded; the test is the user's call |
| [N-15](#n-15-the-re-evaluation-trigger-is-met-by-lines-that-the-item-keeps) | The re-evaluation trigger is met by lines that the item keeps | READ | fixed |

**Open questions**

| ID | Question | Has a point | Can be answered | Outcome |
|---|---|---|---|---|
| [Q-12](#q-12-does-a-fault-need-a-documented-or-a-recorded-reply-to-be-a-bug) | Does a bug need a documented or a recorded reply? | yes, less than it says | by the user | open, text corrected |
| [Q-13](#q-13-which-driver-operations-should-stop) | Which driver operations should stop? | not as posed | yes | decided: known issue out of scope |
| [Q-14](#q-14-should-the-error-of-a-reply-that-is-not-json-outlast-a-later-failure) | Should a reply that is not JSON outlast a later failure? | yes, small | from decision 9, with the user's yes | open |
| [Q-15](#q-15-should-a-target-attach-accept-a-200-with-an-empty-body) | Should an attach accept a 200 with an empty body? | little | yes, from the recordings | decided: JSON only |
| [Q-16](#q-16-which-heading-keeps-the-anchor-evidence) | Which heading keeps `#evidence`? | for the spec only | yes | decided: link by number |
| [Q-17](#q-17-what-becomes-of-a-name-that-a-record-withdraws) | What becomes of a withdrawn name? | small | by the user | open |
| [Q-18](#q-18-what-does-the-code-segment-of-an-implementation-item-hold) | What does an item's code segment hold? | yes, for the spec | by the user | open, one fact added |
| [Q-19](#q-19-how-should-jdssc-report-a-message-of-the-wrong-type) | How to report a message of the wrong type? | no | yes | decided: leave it |

## 1. Inconsistencies

### N-01. "Any success code ends in a jdssc error", and the item covers eight calls
**record :576, :1124 against :1045, :193** — CONFIRMED

Decision 2 says: "Any other success code ends in a jdssc error once stage 1 is in, except 204" (:576).
Consequences says: "A success code that the specification does not document would end in a jdssc error, in place of a Python error, but for code 204" (:1124).
"What must hold" of the item says: "in the eight calls, an unexpected success code other than 204 raises a jdssc error" (:1045).

Outside the eight calls of Table 2, an undocumented success code is no error.
Seven calls take 200, 201 and 204 alike (:193), and an existence check returns `False`.

**Evidence:** the same result on the current code and on the prototype.

| Call and reply | Result |
|---|---|
| `create_snapshot` answered 200, where the specification documents 201 | returns `None` |
| `is_pool_exists` answered 201 | returns `False` |

**Outcome:** decision 2, Consequences, Testing step 8 and the changelog item now speak of the eight calls of Table 2.

### N-02. "Every attempt", where one reply is enough
**record :360, :1102, :1120, :1122, :1143, :1144, :1148 against :1072, :1082** — CONFIRMED

The item of stage 2 says: "When no attempt succeeds and an OS error reply came, the call raises `JDSSOSException`" (:1072).
Consequences, the compatibility list, risk 1, the Decision and the changelog item say "an OS error reply that every attempt meets" or "in every attempt".
The second wording is narrower than the first, so risk 1 understated which runs change their exit status.

**Evidence:** `get_lun` with one host and two rounds.

| Replies | Sends | Current code | Prototype |
|---|---|---|---|
| an OS error once, then refused connections | 2 | `JDSSCommunicationFailure` | `JDSSOSException` |
| an HTML page once, then refused connections | 3 | `JDSSCommunicationFailure` | `JDSSCommunicationFailure` |
| an HTML page on all five tries of one send, then refused connections | 6 | `JDSSCommunicationFailure` | `JDSSResponseDecodeException` |

For an OS error one reply is enough.
For a reply that is not JSON, one send that ends with it is enough, and the second row is the case of question 14.

**Outcome:** the seven places now say "a request for which no attempt succeeds", and risk 1 says what is enough for each of the two errors.

### N-03. A 204 reply is "left as it is", and its error text changes
**record :373, :1253 against :986, :1142, :3068** — CONFIRMED

The Decision says that decision 10 "leaves a 204 reply as it is" (:373), and Testing step 14 is "No longer a step: a 204 reply" for the same reason (:1253).
The item for the general error builds "the full message for every reply, also for a 204 reply" (:986), and the compatibility list names the change (:1142).

**Evidence:** `create_lun` answered 204.
The current code raises `JDSSException` with "Request /volumes failure".
The prototype raises it with "Request to /volumes failed with code: 204 of type: Unknown reason: Unknown".

**Outcome:** the Decision names the exception, and step 14 says that the text changes and why no step checks it: the recordings show code 204 for deletes only.

### N-04. The commands are "not affected", and five handlers change their exit status
**record :1137, :1188 against :1151–1152** — READ

The compatibility list says: "The commands and their options would stay the same" (:1137).
Table 3 lists "the jdssc commands and their options" as not affected (:1188).
Risk 1 says that five command handlers would exit with status 1 where they exit with status 4 today, and that the error would end in the traceback of `main` (:1151–1152).

**Outcome:** both places now say "the names and the options" of the commands.
The compatibility list and the row of Table 3 for the driver and the commands name the change of exit status.

### N-05. Question 13 describes risk 2 as it was
**record :404, :412, :422, :424 against :1160–1162** — READ

Question 13 says: "Risk 2 names one such handler, the disk delete" (:404).
Risk 2 names three more outcomes since the last revision (:1160–1161), so the second choice, "list it in risk 2", was already done.
The sentence on the earlier review counts the disk delete twice (:412).
The fourth choice repeats the third, and names no cost (:424).
The sentence at :404 was left by the author of this review, who widened risk 2 in the revision before.

**Outcome:** gone with question 13, which is decided ([Q-13](#q-13-which-driver-operations-should-stop)).

### N-06. The Decision counts three points without a guard, and there are four
**record :363–366 against :979, :1252** — READ

The Decision says: "Three points stay without a guard, each with an open question", and names questions 13, 14 and 15.
Question 19 left a fourth behaviour of stage 1 open.
The sentence is from the revision before, by the author of this review.

**Outcome:** with questions 13, 15 and 19 decided, the Decision names two points without a guard, the handlers of the driver and the case of question 14.

### N-07. Question 12 and question 19 disagree on how far the test was put
**record :393 against :517** — READ

Question 12 gives as a reason: "The test was put to success codes only".
Question 19 says that the record lists no finding for a failed reply with a message of the wrong type, "by the test that decision 10 put to a 204 reply".
That reply has code 500, so the test was already put to one failed reply.

**Outcome:** the reason of question 12 now names that one reply, and asks about a failed reply that a code reading shows.

### N-08. The error of an OS error names neither the request nor the code
**record :231 against :1072, :1084** — CONFIRMED

Priority 2 wants an error "that names the request, the code and what the appliance said", where a REST call reports the failure.
The second item of stage 2 says of its own error: "The message holds no HTTP code" (:1084).
The first item says nothing of the kind for `JDSSOSException`.

**Evidence:** `get_lun` answered with an OS error every time, on the prototype: `JDSSOSException: JDSS internal system error Input/output error.`

**Outcome:** the first item of stage 2 states it, with the lines of the class.
Whether the message should carry the request and the code is a matter of design, and was not changed.

### N-09. 220 Python errors on code 204, and 44 seven lines later
**record :3072 against :3079** — READ

Measurements gives "220 come from code 204" and then "The 44 Python errors on code 204".
The first counts cases, 44 calls with five kinds of data, and the second counts calls.
Neither sentence says which.

**Outcome:** both now say what they count.

### N-10. "Stage 2 changed no outcome for a reply with a JSON body"
**record :3076 against :3057** — READ

Table 7 has a row for an OS error reply, which has a JSON body and whose outcome stage 2 changes.
The sentence is true of the run with 3,759 replies only: its nine classes hold no OS error class, and none of its replies lacks JSON.

**Outcome:** the sentence now names that run and says why.

### N-11. A Future work part "links" each known issue, and one has none
**record :688 against :2916** — READ

Decision 5 says: "A known issue holds its fault, and a Future work subsection links it."
The known issue for `list_volumes` has no Future work part: "Nobody yet: no record takes it."
The spec allows "nobody" with the reason, so the entry is in form and the sentence of decision 5 was too wide.

**Outcome:** decision 5 now says "where a later record takes it".
The intro of Known issues, "a fault that this document found" (:2872), was left: two entries credit an earlier review, but the spec uses the same word for the kind.

### N-12. "Code reading alone", and a run as well
**record :2828 against :1366** — READ

The gap says that the first bug "rests on code reading alone".
The Evidence of that bug is "Code reading, and a run of every call through the proxy".

**Outcome:** the gap now says "code reading and a simulated reply".

### N-13. Testing cites Evidence gaps for a gap that is not there
**record :1255 against :2822–2847, :1597** — READ

The last sentence of Testing says that the cases do not show how often a release sends "a failed reply without an error object, an OS error reply or a reply that is not JSON", and cites Evidence gaps.
The three gaps are a failed reply without an error object, the OS error classes, and jdssc against JovianDSS 2.
The recordings do hold replies that are not JSON (:178, :183).

**Outcome:** the sentence keeps the two cases that are gaps, and a second sentence says where the recordings hold a reply that is not JSON.

### N-14. The guard of risk 3 is a test that no item builds
**record :1165 against :945–1106, :1192–1197** — READ

Risk 3 has the guard "the test built from Testing step 1".
No item of the three stages adds a test, and Table 4 lists no test file.

**Outcome:** the guard now names the rule, "which Testing step 1 checks when it is run".
Whether stage 1 should add a unit test from step 1 is the user's call: it would be a new part of an item, and a new row of Table 4.

### N-15. The re-evaluation trigger is met by lines that the item keeps
**record :1129 against :967, :974** — READ

Consequences says: "Re-evaluate when a REST call reads the error object other than through `_error_field`."
The item keeps a test of the error object itself, such as `if resp["error"]:` (:967), and asks only that no line reads a field directly (:974).

**Outcome:** the trigger now says "a field of the error object".

## 2. The open questions

### Q-12. Does a fault need a documented or a recorded reply to be a bug?
**Has a point, less than it says, and the user answers it.**

The question says that the bug for a reply without an error object "carries the Problem statement and stage 1" (:388), and that the test, held for every finding, "takes away the bug that the Problem statement opens with" (:395).
The Problem statement reads: "Some REST calls raise a Python error when the object or one of these fields is missing."
The bugs for a missing `errno` and for a missing `class` rest on recorded replies, and so does the bug of stage 2 for a reply that is not JSON.
So both stages stand either way.
The answer changes the kind of two entries, and their two rows in the list of bugs of pve-testing.

The user's words on the 204 reply, "if there are no recorded case do not add it as a bug to pve-testing", read as a general rule.
They were said about a success code, so this review did not apply them to a failed reply.

**Outcome:** the question stays open.
Its text now says what each stage keeps, and its third reason says what the answer changes.

### Q-13. Which driver operations should stop?
**No point as posed, and answered: known issue out of scope.**

The question asks about a failed reply without an error object.
Its own text says: "Each of the four does the same today for a failed reply that carries an error object" (:411).
So the fault lies in the handlers, and a handler that stopped on this reply alone would still go on after every failed reply that the recordings show.
Priority 5 keeps the change in the REST layer.
The recordings hold failed replies to the requests of three of the handlers:

| Request | Failure codes recorded on JovianDSS 1 |
|---|---|
| create of a CHAP user | 400 (245), 404 (17), 409 (15) |
| snapshot list of a volume | 404 (60), 500 (45) |
| delete of a NAS clone | 404 (223), 500 (75) |

No jdssc command reaches the fourth handler, the resize of `create_cloned_volume` (:410).

**Outcome:** decision 13, and the known issue `kisoofs_plugin_jdssc_driver_handlers_go_on_after_jdssc_error`.
Risk 2 keeps the outcomes and says plainly that they have no guard.
The price is that of risk 2: for a reply that stops jdssc today, a target could be deleted, or success reported after a failure.

### Q-14. Should the error of a reply that is not JSON outlast a later failure?
**Has a small point: decision 9 answers it, and the answer changes a diff.**

The user's words in decision 9 are: "also I think that same error recording should be done for Decode Error".
The table under [N-02](#n-02-every-attempt-where-one-reply-is-enough) shows that the prototype does not do the same: an OS error followed by refused connections is kept, and an HTML page followed by them within one send is lost.
Read by those words, the answer is the first choice, to keep the reply where it is first decoded.

**Outcome:** left open, since the first choice changes the diff of stage 2 by a few lines.
It needs the user's yes.

### Q-15. Should a target attach accept a 200 with an empty body?
**Little point, and answered from the recordings: a JSON reply only.**

The specification says that the request returns no data, and does not say that the body is empty.
The recordings show what the appliance sends in such a case:

| Request | Specification | Recorded |
|---|---|---|
| target update | code 200, "End-point doesn't return any data" | 200 with a JSON body that holds the target, 46 replies on JovianDSS 1 and 37 on JovianDSS 2 |
| rollback of a NAS snapshot | code 200 | 200 with `{"data": null, "error": null}`, 91 replies on JovianDSS 1 and 73 on JovianDSS 2 |

On each release, the recordings of the v4 API compare the replies of 40 requests answered 200 and of 9 answered 201, all with a JSON body.
Only the 10 requests answered 204 have none.
An empty body under code 200 is a reply that neither the specification nor the recordings show, which is the test of decision 10.

**Outcome:** decision 15.
Testing step 8 says what such an attach does: it is sent again, and ends in `JDSSResponseDecodeException`.

### Q-16. Which heading keeps the anchor `#evidence`?
**A point for the spec only, and answered: link the part by its number.**

The record already links `#evidence-6` in its Table of Contents and in the anchor line of the part.
Six Evidence aspects stand before the part, so the number is right.
ADR 0009 has no Evidence aspect, and is not affected.
What remained was the skeleton of the spec, which links `#evidence` for the part in every record.

**Outcome:** decision 16, and a note of four lines in the skeleton of the spec.
The cost stays: the number moves when a bug is added or removed, and a link that is out of date still resolves.

### Q-17. What becomes of a name that a record withdraws?
**A small point, and the user answers it.**

Three names went while the record was Proposed, on a branch that is not merged.
Decision 7 says that the registry of names "keeps what it holds, and takes no new names".
The user answered one case of the kind with "yes, mark it superseded in pve-testing".
One loose end is real: the list of design items in pve-testing still shows `impl_plugin_jdssc_rest_proxy_failed_reply_error_object_completed` as stage 1 of this record.

**Outcome:** left open.

### Q-18. What does the code segment of an implementation item hold?
**Has a point, for the spec, and the user answers it.**

The spec says three things, and the record follows the second: the diff of an item holds its whole change.
The user's only recorded words on size are in decision 11: "not big, covering core changes + 10 lines above and below".
They were said about the diffs of the options.
The item diffs do not follow them: one has 530 lines, and Code segments take 1,193 of the 3,137 lines.
The sentence of the spec that cannot be read is from its first version, of 2026-12-01.
It may read: "It should include code, a diff or an algorithm in Mermaid, or reference one in the Appendix under Code segments."
That reading says nothing of size.

**Outcome:** left open.
The question now names what decision 11 says.

### Q-19. How should jdssc report a message of the wrong type?
**No point while the test of decision 10 stands, and answered: leave it.**

The question says itself that the reply was made by hand.
The tracked files of the recordings and of the specification hold 8,372 values of `message` that are text and 4 that are null, and none of another type.
The four null values stand in the enclosure data of the specification.
The numbers of the question mislead: "`TypeError` in 20 of the 60 calls with the current code, and in 22 with the prototype" (:515).
With that reply the current code raises a Python error in 29 calls, 20 `TypeError` and 9 `KeyError`, and the prototype in 22.

**Outcome:** decision 19.
The decision gives the full counts, and points at question 12 for a failed reply that a code reading shows.

## 3. Apart from the record

- The handlers of [Q-13](#q-13-which-driver-operations-should-stop) go on after a jdssc error in the current code, for any failed reply.
  A failed create of a CHAP user deletes the target, also where the target existed before and holds another disk.
  The evidence is code reading and simulated replies, and no run on an appliance.
  Findings E-01 to E-07 of [the review of the error handling](code-review-jdssc-error-handling-and-adr-0010.md#1-handlers-that-take-a-jdssc-error-for-success) describe them, and no record takes them yet.
- In pve-testing, the commit of 2026-12-22 that marks the success-code bug superseded is not on the remote branch, as far as the checkout on the review machine shows.

## 4. Outcome

The user asked that the findings be stored here, and that the issues which need no decision be addressed.

**Changed in the record:**

- the fifteen inconsistencies, as the Outcome lines of section 1 say;
- questions 13, 15, 16 and 19 moved to Tactical decisions, with their numbers kept;
- a known issue for the handlers of the driver, left to nobody yet;
- the text of questions 12 and 18, which stay open;
- one line each in Related documents and in Advice.

**Changed in the spec:** a note under `### Evidence` in the skeleton, on the numbered anchor of the part.

**Decided by:** the four new decisions name the agent, at the user's request, and quote that request.
The user can reopen any of them, or take them over by a word.

**Waiting for the user:**

- question 12: does the test hold for every finding, or for success replies only;
- question 14: should the diff of stage 2 keep a reply that is not JSON where it is first decoded, as decision 9 reads;
- question 17: may a name that is dropped before its record is accepted simply go;
- question 18: does the diff of an item hold the whole change, or the core as for an option;
- N-14: should stage 1 add a unit test from Testing step 1.

**Checks after the changes:** the record has 177 headings, no broken anchor, no anchor line that differs from its heading, a Table of Contents that equals the headings, and 64 defined names without a duplicate.
The lines that hold more than one sentence are the four that it had before.
Code segments were not touched.

## 5. Checked and consistent

- **Counts against the current code, by run:** the 60 calls and `get_active_host`; the current-code column of Table 7; 44 calls with a Python error on code 204; the last column of Table 2.
- **Counts with the item diffs applied:** the prototype column of Table 7; Testing step 1, with 57 jdssc errors and 3 returns of `False`; Testing step 11; the sequence of question 14.
- **Counts in `rest.py`:** 108 lines in 33 calls, in the forms 40, 62 and 6; 18 edits in `delete_lun` and 7 in `modify_lun`; 20 regular expressions.
- **Arithmetic:** 51 seconds; 3,759 × 61 = 229,299; 2,226 − 1,983 = 243 = 220 + 23; the sums of Table 2.
- **Risk 1 against the command files:** nine handlers, five that exit with status 4, four with a handler after them and five without.
- **Cross-references:** the risks cited from the Decision; the Testing steps cited from risks, questions and gaps; "Checked against" of each rule; "Assigned to" of each bug against "Closes" of its item.
- **Code references:** every cited range of `rest_proxy.py`, and the cited ranges that were opened in `rest.py`, `driver.py`, `volume.py`, `volumes.py`, `pool.py`, `exception.py` and the plugin.
  None was misdescribed.

## 6. Not checked

- The bodies of the eleven diffs.
- A live appliance.
- The recordings linked on GitHub, which were read in the local checkout at the same commit.
- "48 of the reads above" in the first item of stage 1.
- How the 3,759 replies of the second run are made up from the counts that Measurements gives.
