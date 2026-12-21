# 0010 — REST error replies that jdssc does not expect

## Table of Contents
[Table_of_Contents](#table-of-contents)

- [List_of_Tables](#list-of-tables)
- [Metadata](#metadata)
- [Status](#status)
- [Problem_statement](#problem-statement)
- [Context](#context)
  - [How_jdssc_reads_a_reply](#how-jdssc-reads-a-reply)
  - [Replies_the_REST_calls_cannot_read](#replies-the-rest-calls-cannot-read)
  - [The_OS_error_hook](#the-os-error-hook)
  - [What_the_recordings_show](#what-the-recordings-show)
  - [Key_observations](#key-observations)
- [Priorities](#priorities)
- [Options_considered](#options-considered)
  - [Group_1_reading_an_incomplete_error_object](#group-1-reading-an-incomplete-error-object)
  - [Group_2_the_error_of_the_OS_error_hook](#group-2-the-error-of-the-os-error-hook)
- [Decision](#decision)
- [Tactical_concerns](#tactical-concerns)
  - [Open_questions](#open-questions)
  - [Tactical_decisions](#tactical-decisions)
- [What_changes](#what-changes)
  - [Stage_1_error_replies_read_as_jdssc_errors](#stage-1-error-replies-read-as-jdssc-errors)
  - [Stage_2_OS_error_raised_after_the_resends](#stage-2-os-error-raised-after-the-resends)
  - [Stage_3_changelog](#stage-3-changelog)
- [Consequences](#consequences)
- [Risks](#risks)
- [Affected_systems_and_files](#affected-systems-and-files)
- [Testing](#testing)
- [Related_documents](#related-documents)
  - [Imported_names](#imported-names)
  - [Future_work_success_replies_without_the_expected_data](#future-work-success-replies-without-the-expected-data)
  - [Future_work_401_replies_in_plain_text](#future-work-401-replies-in-plain-text)
  - [Future_work_resends_of_an_OS_error_reply](#future-work-resends-of-an-os-error-reply)
- [Advice](#advice)
- [Appendix](#appendix)
  - [Bugs](#bugs)
  - [Code_segments](#code-segments)
  - [Evidence](#evidence)
  - [Evidence_gaps](#evidence-gaps)
  - [ID_sources](#id-sources)
  - [Known_issues_out_of_scope](#known-issues-out-of-scope)
  - [Measurements](#measurements)
  - [Terms](#terms)
  - [What_compliant_means](#what-compliant-means)

## List of Tables
[List_of_Tables](#list-of-tables)

1. `tbl_reply_shapes` — **Reply shapes that the REST calls cannot read**
2. `tbl_systems_affected` — **Affected systems**
3. `tbl_files_affected` — **Affected files**
4. `tbl_evidence_sources` — **Evidence sources**
5. `tbl_id_sources` — **Names and IDs**
6. `tbl_python_errors_by_reply` — **Python errors among the REST calls, by reply**
7. `tbl_terms` — **Terms**

## Metadata
[Metadata](#metadata)

Date: decision pending; written down 2026-12-17

Driver: Andrei Perepiolkin

Approver: andrei.perepiolkin

Code: Commit `63176f2` is the current code for all source line references.

Implementation: [One commit per stage](#what-changes) on a branch from `main` after acceptance.

## Status
[Status](#status)

Proposed

## Problem statement
[Problem_statement](#problem-statement)

jdssc reads a failed REST reply as if its error object always held the fields `class`, `errno` and `message`.
A reply without the object, or without one of these fields, raises a Python error in place of a jdssc error.
That error passes every handler of the driver, the commands and the plugin, and jdssc ends with a traceback and status 1.
The proxy mishandles one more kind of error reply.
It recognises an OS error of the appliance, but sends the request again and in the end reports a communication failure.
jdssc has to turn every error reply into a jdssc error that carries what the appliance said, so that its handlers apply.

## Context
[Context](#context)

### How jdssc reads a reply
[How_jdssc_reads_a_reply](#how-jdssc-reads-a-reply)

**Each REST call of `rest.py` sends its request through the proxy and reads the reply that the proxy returns.**
The proxy returns the HTTP code, the `error` object of the body and its `data`. [rest_proxy.py:265–292](../../jdssc/jdssc/jovian_common/rest_proxy.py#L265-L292)
The error object is `None` when the body has none, and a reply with code 204 has no error field at all.
A body that is not JSON is sent again, and ends as a communication failure once every host and round is spent. [rest_proxy.py:192–195](../../jdssc/jdssc/jovian_common/rest_proxy.py#L192-L195), [rest_proxy.py:234](../../jdssc/jdssc/jovian_common/rest_proxy.py#L234)
A call compares the error object with the replies it recognises, such as a missing resource or a busy dataset.
Each recognised reply raises its own jdssc error, a subclass of `JDSSException`.
Any other reply goes to `_general_error`, which raises a plain `JDSSException` with the request and the appliance's message. [rest.py:115–130](../../jdssc/jdssc/jovian_common/rest.py#L115-L130)

**The driver, the commands and the plugin act on jdssc errors only.**
`_delete_volume` logs a failed detach as a warning and goes on to delete the zvol. [driver.py:427–432](../../jdssc/jdssc/jovian_common/driver.py#L427-L432)
`remove_export` logs a failed detach and returns. [driver.py:845–849](../../jdssc/jdssc/jovian_common/driver.py#L845-L849)
The commands log the error's message and exit with a failure status. [volume.py:244–254](../../jdssc/jdssc/volume.py#L244-L254), [targets.py:308–310](../../jdssc/jdssc/targets.py#L308-L310)
The plugin recognises some jdssc errors by their text, "does not exist" and "already exists". [OpenEJovianDSSPlugin.pm:503](../../OpenEJovianDSSPlugin.pm#L503), [OpenEJovianDSSPlugin.pm:965](../../OpenEJovianDSSPlugin.pm#L965), [Common.pm:1664](../../OpenEJovianDSS/Common.pm#L1664)
Any other exception reaches `main` of jdssc, which logs it with its traceback and exits with status 1. [jdssc:443–447](../../jdssc/bin/jdssc#L443-L447)
The plugin then fails the operation with that output. [Common.pm:1507–1520](../../OpenEJovianDSS/Common.pm#L1507-L1520)

```mermaid
flowchart TD
    C["REST call in rest.py"] --> L["Request loop of the proxy"]
    L --> S["Send: the response hook runs on a 500 reply"]
    S -->|"hook raises JDSSOSException"| X["Catch-all of the loop: next host, send again"]
    X --> L
    S --> R["_send returns code, error and data"]
    R --> F["The call reads fields of the error object"]
    F -->|"every field it reads is there"| J["jdssc error"]
    F -->|"a field is missing"| P["Python error: AttributeError, TypeError or KeyError"]
    J --> H["Handlers of the driver, the commands and the plugin"]
    P --> M["main of jdssc: traceback and status 1"]
```

### Replies the REST calls cannot read
[Replies_the_REST_calls_cannot_read](#replies-the-rest-calls-cannot-read)

**A call raises a Python error when the reply lacks a field that the call reads.**
`_general_error` reads the error object without checking that the reply has one. [rest.py:118–122](../../jdssc/jdssc/jovian_common/rest.py#L118-L122)
So every call that reaches it raises `AttributeError` for a failed reply without an error object.
About twenty more lines test `'message' in resp['error']` or a similar condition, and raise `TypeError` for the same reply.
Five calls read `errno` and three read `class` without checking that the field exists.
Eight calls send a success code that they do not expect down the error path, where it raises a Python error too.
Table 1 lists the shapes, and [Measurements](#measurements) counts the calls for each.
The findings are under [Bugs](#bugs).

**Table 1 — Reply shapes that the REST calls cannot read** · `tbl_reply_shapes`

| Reply | Calls that raise a Python error | Recorded |
|---|---|---|
| A failure code without an error object | 56 of the 59 calls, with `AttributeError` or `TypeError`. [bug_plugin_jdssc_rest_failed_reply_without_error_object_raises_python_error](#bug_plugin_jdssc_rest_failed_reply_without_error_object_raises_python_error) | No. [gap_jdss_rest_failed_reply_without_error_object](#gap_jdss_rest_failed_reply_without_error_object) |
| Code 500, an error object without `errno` | `modify_property_lun`, `create_snapshot`, `create_volume_from_snapshot`, `delete_snapshot` and `get_snapshot_rollback`, with `KeyError`. [bug_plugin_jdssc_rest_error_object_without_errno_raises_key_error](#bug_plugin_jdssc_rest_error_object_without_errno_raises_key_error) | Yes, on these requests only for input that jdssc does not send |
| A code other than 404, an error object without `class` | `delete_target`, `delete_nas_volume` and `get_share`, with `KeyError`. [bug_plugin_jdssc_rest_error_object_without_class_raises_key_error](#bug_plugin_jdssc_rest_error_object_without_class_raises_key_error) | Yes, on JovianDSS 2 |
| A success code other than the one the call expects | Eight calls, with `AttributeError` or `TypeError`. [bug_plugin_jdssc_rest_unexpected_success_code_raises_python_error](#bug_plugin_jdssc_rest_unexpected_success_code_raises_python_error) | No |

**A success reply without the data that a call expects raises a Python error as well.**
Seven calls read a key of `data` without checking it. [kisoofs_plugin_jdssc_rest_success_reply_without_expected_data_key_raises_key_error](#kisoofs_plugin_jdssc_rest_success_reply_without_expected_data_key_raises_key_error)
Such a reply is not an error reply, and no recording shows one.

### The OS error hook
[The_OS_error_hook](#the-os-error-hook)

**The proxy recognises two error classes of the appliance as an OS error, but that error never reaches a caller.**
A response hook raises `JDSSOSException` for a code-500 reply of class `opene.tools.scstadmin.ScstAdminError` or `exceptions.OSError`. [rest_proxy.py:126](../../jdssc/jdssc/jovian_common/rest_proxy.py#L126), [rest_proxy.py:294–322](../../jdssc/jdssc/jovian_common/rest_proxy.py#L294-L322)
The hook runs inside the send, within the request loop.
The loop takes any exception there as a failed send, moves to the next host and sends the request again. [rest_proxy.py:197–201](../../jdssc/jdssc/jovian_common/rest_proxy.py#L197-L201)
Once every host and round is spent, it raises `JDSSCommunicationFailure`. [rest_proxy.py:234](../../jdssc/jdssc/jovian_common/rest_proxy.py#L234)
By default that is 17 rounds over every host, with 3 seconds after each round. [rest_proxy.py:44–45](../../jdssc/jdssc/jovian_common/rest_proxy.py#L44-L45)
A create request reaches the appliance again in each of them.
The plugin cuts one jdssc call to 117 seconds, and most calls ask for 118. [Common.pm:1462–1463](../../OpenEJovianDSS/Common.pm#L1462-L1463)
So the resends normally run their course, and an OS error that passes on a later attempt does not reach the plugin.
The hook reads `errno` without checking it, so an OS error without `errno` raises `KeyError` there, and the loop treats it the same way.
Nothing in jdssc catches `JDSSOSException` by name.
No recording shows either class. [gap_jdss_rest_os_error_reply_classes](#gap_jdss_rest_os_error_reply_classes)

### What the recordings show
[What_the_recordings_show](#what-the-recordings-show)

**Every failed reply in the recordings that has a JSON body carries an error object, but many lack `errno` or `class`.**
The recordings cover JovianDSS 1, which takes Basic login, and JovianDSS 2, which takes a token. [Recordings README](https://github.com/open-e/jdss-rest-api-spec/blob/d10f693da89b3f0f25790bd275859ecdf69acf2a/empirical/README.md?plain=1#L8-L9)
The failed replies without an error object have a body that is not JSON, recorded for names with an encoded slash.
A snapshot delete under the path of a dataset answered code 500 with class `opene.storage.zfs.zfs.ZfsOeError` and no `errno`. [Snapshot delete recording](https://github.com/open-e/jdss-rest-api-spec/blob/d10f693da89b3f0f25790bd275859ecdf69acf2a/empirical/jdss1/v4/d/pools/+poolname+/volumes/+volumename+/snapshots/+snapshotname+/DELETE-doc#L163-L188)
Replies of class `builtins.UnicodeDecodeError` to the same request had no `errno` either. [Error fields of the snapshot delete](https://github.com/open-e/jdss-rest-api-spec/blob/d10f693da89b3f0f25790bd275859ecdf69acf2a/empirical/jdss1/v4/d/pools/+poolname+/volumes/+volumename+/snapshots/+snapshotname+/DELETE-doc#L48-L58)
On JovianDSS 2, every 401 reply is JSON with only `message` and `url`. [Differences between the releases](https://github.com/open-e/jdss-rest-api-spec/blob/d10f693da89b3f0f25790bd275859ecdf69acf2a/empirical/hurl/project-status.md?plain=1#L447)
JovianDSS 1 answers a 401 in plain text, and the proxy then calls `exit(1)` itself. [kisoofs_plugin_jdssc_rest_proxy_plain_text_401_exits_past_handlers](#kisoofs_plugin_jdssc_rest_proxy_plain_text_401_exits_past_handlers)

**On JovianDSS 2, one share comment with a newline breaks every later share request.**
After the appliance accepted such a comment, every share request tried answered 500, and so did every delete of a NAS volume, snapshot or clone. [Share comment fault report](https://github.com/open-e/jdss-rest-api-spec/blob/d10f693da89b3f0f25790bd275859ecdf69acf2a/bug-reports/report-share-comment-newline.md?plain=1#L18-L27)
A restart did not clear the fault.
The recordings hold 2487 such replies to a share read, none with `class` or `errno`. [Share read recording](https://github.com/open-e/jdss-rest-api-spec/blob/d10f693da89b3f0f25790bd275859ecdf69acf2a/empirical/jdss2/v4/d/shares/+sharename+/GET-doc#L39-L46)
JovianDSS 1 showed the same fault, but its replies carry the class `builtins.ValueError`, which jdssc reads as a general error. [JovianDSS 1 fault report](https://github.com/open-e/jdss-rest-api-spec/blob/d10f693da89b3f0f25790bd275859ecdf69acf2a/bug-reports/report-share-comment-newline-jdss1.md?plain=1#L18-L24)

**jdssc logs in with Basic only, and no one has run it against JovianDSS 2.** [gap_lab_jdssc_against_jovian_dss_2](#gap_lab_jdssc_against_jovian_dss_2)
The JWT authentication design keeps Basic login for JovianDSS 1 and brings token login for JovianDSS 2. [JWT authentication design](https://github.com/open-e/JovianDSS-Proxmox/blob/adefebdc941053df84ff0ce25347cb6adaca8b95/docs/design/0010-jwt-rest-authentication-design.md)

### Key observations
[Key_observations](#key-observations)

1. **Every Python error comes from a field that the reply lacks.**
   The calls read three fields of the error object: `class`, `errno` and `message`.
2. **Incomplete error objects are recorded, and the calls read complete ones correctly.**
   The incomplete ones come from inputs that jdssc does not send, or from JovianDSS 2.
3. **One place sees every reply before a call reads it.**
   The proxy's `_send` builds the reply that all 59 calls read.
4. **The OS error hook has never delivered its error.**
   The resend comes from the catch-all of the loop, not from a choice.
5. **A success code that a call does not expect is not an error reply.**
   What such a code means for the operation is a choice that [question 2](#open-questions) asks for.
6. **Resending an OS error reply is behaviour that works today.**
   An operation whose OS error passes on a later attempt succeeds, and its caller never sees the error.

## Priorities
[Priorities](#priorities)

The project values that weigh on this document, in the order they weigh here.
The user put priority 1 first in [decision 4](#4-td_plugin_jdssc_rest_error_handling_priorities_no_regression_first).

1. **No regression and no new bug.**
   What works today keeps working, and the change brings no failure of its own.
2. **Every error reply ends in a jdssc error that names the request, the code and what the appliance said.**
   Only then do the driver, the commands and the plugin act on it.
3. **A reply that jdssc recognises today keeps the error it raises today.**
   The handlers and the plugin's text matches depend on these errors.
4. **jdssc's own programming errors stay visible as such.**
   A fault in jdssc must not look like an error of the appliance.
5. **The change is small, stays in the REST layer, and can be checked against the recordings.**

## Options considered
[Options_considered](#options-considered)

The problem has two parts that are decided apart, and each has a group of options below.
A success code that a call does not expect is left to [question 2](#open-questions).
A success reply without its data is left to [later work](#future-work-success-replies-without-the-expected-data).

### Group 1: reading an incomplete error object
[Group_1_reading_an_incomplete_error_object](#group-1-reading-an-incomplete-error-object)

Each option of this group decides where an incomplete error object becomes readable.

#### aopt_plugin_jdssc_rest_error_object_completed_in_proxy

**Complete the error object in the proxy, before any call reads it.**
For a failed reply, `_send` gives the error object every field that the calls read, with an empty value where the reply has none.
`_general_error` accepts a reply without an error object.
The 59 calls keep their code.
The option changes `rest_proxy.py` and one function of `rest.py`.
Its diff, [diff_plugin_jdssc_rest_error_object_completed_in_proxy](#diff_plugin_jdssc_rest_error_object_completed_in_proxy), shows the core of the change.

Advantages: one place covers every call of today and every call added later (priorities 2, 5).
A complete error object passes unchanged, so every recognised reply keeps its error (priorities 1, 3).
Disadvantages: a completed empty error object passes the test `if resp["error"]:`, which `{}` fails.
So `extend_lun` and `extend_nas_volume` would raise `JDSSRESTException` for `{}`, in place of a general error (priority 1). [Risk 5](#risks)
The calls still read the fields without checking, and rely on the proxy for them.
A unit test that hands a call a reply directly does not get the completed object.
A call that reads a fourth field would raise a Python error again (priority 2).

#### aopt_plugin_jdssc_rest_error_fields_read_with_defaults_in_each_call

**Read each field with a default at every place where a call reads it.**
A helper of `rest.py` returns a field of the error object, or a default when the reply has no object or no such field.
Every place that reads a field uses it.
The option changes `rest.py` only.
Its diff, [diff_plugin_jdssc_rest_error_fields_read_with_defaults_in_each_call](#diff_plugin_jdssc_rest_error_fields_read_with_defaults_in_each_call), shows the core of the change.

Advantages: each call is safe on its own, also under a unit test that hands it a reply (priority 2).
Every test of the error object keeps its result, so no reply changes its path (priorities 1, 3).
Disadvantages: the change touches about thirty places in some twenty calls, and each edit can bring a new bug (priorities 1, 5).
A call added later can read a field directly again (priority 2).

#### aopt_plugin_jdssc_rest_python_errors_converted_at_call_boundary

**Convert any Python error that a REST call raises into a jdssc error.**
A wrapper around every public method of the REST client turns an exception that is not a jdssc error into `JDSSException`.
The option changes `rest.py` only, in one place.
Its diff, [diff_plugin_jdssc_rest_python_errors_converted_at_call_boundary](#diff_plugin_jdssc_rest_python_errors_converted_at_call_boundary), shows the core of the change.

Advantages: it is the smallest change, and it covers every shape, also those that no one has seen (priorities 2, 5).
Disadvantages: a fault of jdssc itself, such as a wrong argument, would look like an error of the appliance (priority 4).
A handler that goes on after a jdssc error would then go on after such a fault too (priority 1).
The jdssc error would name the Python error and not the appliance's message (priority 2).

### Group 2: the error of the OS error hook
[Group_2_the_error_of_the_OS_error_hook](#group-2-the-error-of-the-os-error-hook)

Each option of this group decides what the proxy does with an error that its hook raises.

#### aopt_plugin_jdssc_rest_proxy_os_error_raised_after_resends

**Keep the resends of an OS error reply, and raise the OS error once every round is spent.**
The request loop keeps the OS error that the hook raises, and moves to the next host as it does today.
When no attempt succeeds, the loop raises that error in place of `JDSSCommunicationFailure`.
The hook reads its error object through `_error_fields`, as `_send` does.
The option changes the request loop and the hook.
Its diff, [diff_plugin_jdssc_rest_proxy_os_error_raised_after_resends_loop](#diff_plugin_jdssc_rest_proxy_os_error_raised_after_resends_loop), shows the core of the change.

Advantages: the request reaches the appliance as often as today, so an OS error that passes on a later attempt still passes (priority 1).
The caller gets the appliance's message in place of a communication failure (priority 2).
Disadvantages: a create still reaches the appliance once per host in each round, and the caller waits at least 51 seconds for the error.
The loop gets a few more lines than with a plain pass-through (priority 5).

#### aopt_plugin_jdssc_rest_proxy_jdss_errors_passed_through_request_loop

**Let a jdssc error leave the request loop at once.**
The loop raises a `JDSSException` again before its catch-all, so the OS error of the hook reaches the call.
The hook reads the error object through the same completion as `_send`.
The option changes the request loop and the hook.
Its diff, [diff_plugin_jdssc_rest_proxy_jdss_errors_passed_through_request_loop](#diff_plugin_jdssc_rest_proxy_jdss_errors_passed_through_request_loop), shows the core of the change.

Advantages: the appliance's message reaches the caller at once, and the request is sent once (priority 2).
The change is a few lines in one file (priority 5).
Disadvantages: an OS error that a later attempt would have survived fails the operation at once (priority 1).
In a run with a fake connection, a create whose second attempt succeeded failed on the first. [Measurements](#measurements)

#### aopt_plugin_jdssc_rest_proxy_os_error_hook_removed

**Remove the hook, and let each call read an OS error like any other error.**
The reply then reaches the call that sent the request.
The option removes the hook from `rest_proxy.py`.
Its diff, [diff_plugin_jdssc_rest_proxy_os_error_hook_removed](#diff_plugin_jdssc_rest_proxy_os_error_hook_removed), shows the core of the change.

Advantages: an error reply takes one path less through the proxy (priority 5).
Disadvantages: the resends end, so an OS error that a later attempt would have survived fails the operation (priority 1).
A call reads such a reply by its `errno`, and may raise the wrong error (priority 3).
For example, `create_snapshot` raises `JDSSSnapshotExistsException` for `errno` 5, whatever the class. [rest.py:1064–1068](../../jdssc/jdssc/jovian_common/rest.py#L1064-L1068)
The jdssc error would not say that the appliance had an OS error (priority 2).

## Decision
[Decision](#decision)

**Complete the error object of every failed reply in the proxy, [aopt_plugin_jdssc_rest_error_object_completed_in_proxy](#aopt_plugin_jdssc_rest_error_object_completed_in_proxy).
Keep the resends of an OS error reply, and raise the OS error once every round is spent, [aopt_plugin_jdssc_rest_proxy_os_error_raised_after_resends](#aopt_plugin_jdssc_rest_proxy_os_error_raised_after_resends).
The change stays in `rest_proxy.py` and in `_general_error` of `rest.py`, and every REST call keeps its code.
A success code that a call does not expect is left to question 2, and a success reply without its data to later work.**

Rationale: a complete error object passes unchanged, so recognised replies keep their errors (priorities 1, 3).
Keeping the resends keeps every operation that passes today (priority 1).
Every error reply then ends in a jdssc error with the appliance's message, for the calls of today and for later ones (priority 2).
Unlike a conversion of every Python error, the completion leaves jdssc's own faults visible as Python errors (priority 4).
The change adds one helper and touches `_send`, `_general_error`, the hook and the request loop (priority 5).
The price: an empty error object changes the error of the two extend calls, a reply that no recording shows (priority 1). [Risk 5](#risks)
An OS error that every round meets ends in a different error, which a few handlers treat apart (priority 1). [Risk 1](#risks)
The calls keep reading fields directly and rely on the proxy for them.
A test that bypasses the proxy does not see the completion.
An OS error reply still costs at least 51 seconds and repeated creates before the caller sees it.
A reader who wants no reply to change its path would choose [aopt_plugin_jdssc_rest_error_fields_read_with_defaults_in_each_call](#aopt_plugin_jdssc_rest_error_fields_read_with_defaults_in_each_call), at the cost of thirty edits.
A reader who puts a fast, single attempt above priority 1 would choose [aopt_plugin_jdssc_rest_proxy_jdss_errors_passed_through_request_loop](#aopt_plugin_jdssc_rest_proxy_jdss_errors_passed_through_request_loop).

[Decision 1](#1-td_adr_record_number_0010_shared_with_jwt_design) gives this document the number 0010, which it shares with the JWT authentication design.
[Decision 3](#3-td_plugin_jdssc_rest_os_error_reply_resends_kept) keeps the resends, and [decision 4](#4-td_plugin_jdssc_rest_error_handling_priorities_no_regression_first) puts priority 1 first.

## Tactical concerns
[Tactical_concerns](#tactical-concerns)

### Open questions
[Open_questions](#open-questions)

- **2. Should a call that expects one success code accept another one?**
  Today eight calls send such a reply down the error path. [bug_plugin_jdssc_rest_unexpected_success_code_raises_python_error](#bug_plugin_jdssc_rest_unexpected_success_code_raises_python_error)
  After stage 1, five of them raise a jdssc error that reports the success as a failure.
  The other three still raise a Python error.

  The question is open for two reasons:
  - No recording shows such a code for these requests.
    Each request got the code its call expects.
  - The two answers differ in what a caller sees after an operation that may have succeeded.

  The choices:
  - accept any code from 200 to 299 in the eight calls: one more commit, and a reply whose meaning changed would pass unnoticed;
  - raise a jdssc error that names the code: an operation that succeeded is reported as failed, and a retried create meets "already exists".

### Tactical decisions
[Tactical_decisions](#tactical-decisions)

#### 1 `td_adr_record_number_0010_shared_with_jwt_design`

**Question**

Which number should this document use?

**Choices**

Use 0010 alongside the JWT authentication design, or take the next free number.

**Decision**

Use 0010.
This is an exception to the [numbering rule](./ADR.spec.md#file-name-and-status).
ADR 0011 holds the record on iSCSI targets left empty after a target prefix change.

**Original decision**

> rename adr 0010 to 0011, please create a separate branch for it
> and adr 0010 will focuse on fixing handling rest errors that you have discovered

**Decided by**

The user.

**References**

[Related documents](#related-documents)

#### 3 `td_plugin_jdssc_rest_os_error_reply_resends_kept`

**Question**

Should the proxy send a request again after an OS error reply?

**Choices**

- Raise the OS error at once, and end the resends.
- Keep the resends, and raise the OS error once every round is spent.
- Leave the handling of an OS error reply as it is today.

**Decision**

The second choice: the proxy keeps resending, and raises the OS error after the last round.
No operation that passes today fails, and the caller gets the appliance's message in place of a communication failure.

**Original decision**

The user chose this answer from the agent's list:

> Keep resend, better error (Recommended)
> Keep today's resends unchanged; once the rounds are spent, raise JDSSOSException with the appliance's message instead of a communication failure. No operation that succeeds today would fail. Adds a new option to the ADR and changes the decision; a few more lines in the request loop.

**Decided by**

The user.

**References**

[aopt_plugin_jdssc_rest_proxy_os_error_raised_after_resends](#aopt_plugin_jdssc_rest_proxy_os_error_raised_after_resends), [Stage 2](#stage-2-os-error-raised-after-the-resends), [Measurements](#measurements)

#### 4 `td_plugin_jdssc_rest_error_handling_priorities_no_regression_first`

**Question**

Which priority weighs first in this document?

**Choices**

Put the absence of regressions and new bugs first, or put a jdssc error for every error reply first.

**Decision**

Put the absence of regressions and new bugs first.
The other priorities keep their order below it.

**Original decision**

> for adr 0010 mark as top priority absence of regression or introduction of a new bugs

**Decided by**

The user.

**References**

[Priorities](#priorities)

#### 5 `td_adr_known_issues_out_of_scope_kind_kisoofs`

**Question**

How should a record keep the faults that it finds and decides not to address?

**Choices**

- Keep them as findings whose Assigned to row says "not assigned".
- Give them a kind of their own, in an Appendix part of their own.

**Decision**

Give them the kind `kisoofs_` and the Appendix part Known issues out of scope.
Bugs get the fixed part Bugs, crashes and security findings keep their parts, and data loss gets the part Data loss.
A known issue holds its fault, and a Future work subsection links it.
The change is made in [ADR.spec.md](./ADR.spec.md#kisoofs_), together with this document.

**Original decision**

> lets make separate tag kisoofs_ for known issues out of scope
> it will store record of things that was found and that is decided to not address within scope of given adr
>
> so kisoof and bug get separate sections in adr's appendix

The user then answered the agent's questions.
They chose the prefix `kisoofs_`, a fixed part Bugs for `bug_` only, and known issues that hold their fault, with Future work linking them.
They chose to change the spec on the branch of this document.

**Decided by**

The user.

**References**

[Bugs](#bugs), [Known issues out of scope](#known-issues-out-of-scope)

#### 6 `td_adr_findings_described_in_subsections_with_found_by`

**Question**

How should a record describe a finding, so that it can hold a complex fault, and say who found it?

**Choices**

- Keep the field table, and add a row Found by.
- Describe each finding in subsections, one per aspect, with room for lists, diagrams and nested headings, and add the aspect Found by.

**Decision**

Describe each finding and each known issue in subsections, one `#####` heading per aspect.
What happens may hold a call graph, a sequence diagram or `######` headings, where the fault needs them.
The aspect Found by names who found the fault first, an AI model by its name and model ID.
Gaps and rules keep their field tables.
The spec takes the same form: [ADR.spec.md](./ADR.spec.md#findings-bug_-crash_-dataloss_-and-security_).

**Original decision**

> also please describe bugs not as tables but as subsections with internal nesting and compelx structure
> that might be usable to be able to describe complex phenomena with help of diagrams, call graphs and etc
> also you can add 'found by' or 'identified by' as property or aspect of bug, describing who found it (ai model if it was ai model)

**Decided by**

The user.

**References**

[Bugs](#bugs), [Known issues out of scope](#known-issues-out-of-scope)

#### 7 `td_adr_names_imported_per_record_in_place_of_registry`

**Question**

Where should a record keep the names it uses from other records, and what keeps a name unique?

**Choices**

- Keep the registry of names in pve-testing, where each record adds its names in the same change.
- Let each record list the names it takes from other records, and check that no two records define the same name.

**Decision**

Each record lists the names it uses from other records under Imported names, below the number and the title of each record.
A name is unique across the records: a check reads the name headings and the Supersedes aspects of every record under `docs/adr/`.
An entry that replaces a name gives the old name in its aspect Supersedes.
The section Relationship to other designs becomes Related documents.
The registry of names keeps what it holds, and takes no new names.
ADR 0009 is complete, and stays as it is.
The spec changes with this document: [ADR.spec.md](./ADR.spec.md#related-documents).

**Original decision**

> what if every record in relation to other ard
> had section with list of names they import from other adr with adr name and number specified?
> in this case common register will not be needed
>
> by the way, relationship to other design
> is it a good choice of words? sounds like there are romantic relations among documents =)

The agent proposed the section name Related documents, a check of unique names across the records, and the aspect Supersedes.
The user answered:

> adr 0009 is complete
> we do not touch old one
> please update 0010 and @docs/adr/ADR.spec.md

**Decided by**

The user.

**References**

[Related documents](#related-documents), [Imported names](#imported-names), [ID sources](#id-sources)

## What changes
[What_changes](#what-changes)

Each stage is one commit.
Once question 2 is answered, its answer adds a stage for a success code that a call does not expect.

### Stage 1: error replies read as jdssc errors
[Stage_1_error_replies_read_as_jdssc_errors](#stage-1-error-replies-read-as-jdssc-errors)

#### impl_plugin_jdssc_rest_proxy_failed_reply_error_object_completed

**Give the error object of every failed reply the fields that the REST calls read.**
Add a function `_error_fields` to `rest_proxy.py`.
It returns a copy of the error object in which `class` and `message` are strings and `errno` exists.
A missing `class` or `message`, or one that is not a string, becomes an empty string.
A missing `errno` becomes `None`.
A reply without an error object gets one with these three fields.
In `_send`, pass the error object of every reply with a code from 300 up through `_error_fields`. [rest_proxy.py:289–292](../../jdssc/jdssc/jovian_common/rest_proxy.py#L289-L292)
Leave a reply with a code below 300 as it is, so that the resend of a GET without data still sees `None`. [rest_proxy.py:206–227](../../jdssc/jdssc/jovian_common/rest_proxy.py#L206-L227)
Give a reply with code 204 an `error` field of `None`, so that every reply has `code`, `error` and `data`. [rest_proxy.py:276–278](../../jdssc/jdssc/jovian_common/rest_proxy.py#L276-L278)
The empty values match none of the patterns that the calls compare with, so such a reply goes to `_general_error`.
Its diff is [diff_plugin_jdssc_rest_proxy_failed_reply_error_object_completed](#diff_plugin_jdssc_rest_proxy_failed_reply_error_object_completed).

Closes [bug_plugin_jdssc_rest_failed_reply_without_error_object_raises_python_error](#bug_plugin_jdssc_rest_failed_reply_without_error_object_raises_python_error), with the item below.
Closes [bug_plugin_jdssc_rest_error_object_without_errno_raises_key_error](#bug_plugin_jdssc_rest_error_object_without_errno_raises_key_error) and [bug_plugin_jdssc_rest_error_object_without_class_raises_key_error](#bug_plugin_jdssc_rest_error_object_without_class_raises_key_error).
Meets [rule_plugin_jdssc_rest_every_error_reply_raises_jdss_exception](#rule_plugin_jdssc_rest_every_error_reply_raises_jdss_exception) and [rule_plugin_jdssc_rest_recognised_error_reply_keeps_its_exception](#rule_plugin_jdssc_rest_recognised_error_reply_keeps_its_exception).
What must hold: for any reply with a code from 300 up, every REST call raises `JDSSException` or a subclass of it.
For a complete error object, each call raises the same error as in the current code.

#### impl_plugin_jdssc_rest_general_error_names_http_code

**Let `_general_error` accept a reply without an error object, and name the HTTP code in its message.**
Read the error object as empty when the reply has none. [rest.py:115–130](../../jdssc/jdssc/jovian_common/rest.py#L115-L130)
Put the HTTP code of the reply in the message.
It replaces the `code` field of the error object, which no recorded error object has.
Keep the rest of the message as it is, so that the appliance's message stays in it and the plugin's text matches still find it.
Its diff is [diff_plugin_jdssc_rest_general_error_names_http_code](#diff_plugin_jdssc_rest_general_error_names_http_code).

Closes [bug_plugin_jdssc_rest_general_error_message_names_no_http_code](#bug_plugin_jdssc_rest_general_error_message_names_no_http_code).
Meets [rule_plugin_jdssc_rest_every_error_reply_raises_jdss_exception](#rule_plugin_jdssc_rest_every_error_reply_raises_jdss_exception), together with the item above.
What must hold: the message of a general error holds the request, the HTTP code, the error class and the appliance's message.
A part that the reply lacks reads "Unknown".

### Stage 2: OS error raised after the resends
[Stage_2_OS_error_raised_after_the_resends](#stage-2-os-error-raised-after-the-resends)

#### impl_plugin_jdssc_rest_proxy_os_error_raised_after_resends

**Keep the hook's OS error through the resends, and raise it after the last round.**
Add `except jexc.JDSSOSException` before the catch-all of the request loop. [rest_proxy.py:197–201](../../jdssc/jdssc/jovian_common/rest_proxy.py#L197-L201)
It keeps the error, moves to the next host and goes on, as the catch-all does today.
After the last round, raise the kept OS error, if there is one, in place of `JDSSCommunicationFailure`. [rest_proxy.py:234](../../jdssc/jdssc/jovian_common/rest_proxy.py#L234)
In the hook, pass the error object through `_error_fields` before reading `class`, `errno` and `message`. [rest_proxy.py:294–322](../../jdssc/jdssc/jovian_common/rest_proxy.py#L294-L322)
Log `errno` with `%s`, since it can now be `None`.
Its diff is [diff_plugin_jdssc_rest_proxy_os_error_raised_after_resends_loop_and_hook](#diff_plugin_jdssc_rest_proxy_os_error_raised_after_resends_loop_and_hook).

Closes [bug_plugin_jdssc_rest_proxy_os_error_reply_ends_as_communication_failure](#bug_plugin_jdssc_rest_proxy_os_error_reply_ends_as_communication_failure).
The resends stay, by [decision 3](#3-td_plugin_jdssc_rest_os_error_reply_resends_kept). [kisoofs_plugin_jdssc_rest_proxy_os_error_reply_resent_every_round](#kisoofs_plugin_jdssc_rest_proxy_os_error_reply_resent_every_round)
Meets [rule_plugin_jdssc_rest_proxy_resends_as_today](#rule_plugin_jdssc_rest_proxy_resends_as_today).
What must hold: the proxy sends a request again in the same cases and as often as in the current code.
When no attempt succeeds and an OS error reply came, the call raises `JDSSOSException` with the appliance's message.
Otherwise it raises `JDSSCommunicationFailure`, as in the current code.

### Stage 3: changelog
[Stage_3_changelog](#stage-3-changelog)

#### impl_docs_changelog_jdssc_rest_error_replies

**Record stages 1 and 2 in `debian/changelog`.**
Say that jdssc reports every error reply of the appliance as a jdssc error, and names the HTTP code in a general error.
Say that an OS error reply that every attempt meets ends in the appliance's message, in place of a communication failure.
What must hold: the changelog entry of the release that carries stages 1 and 2 names both changes.

## Consequences
[Consequences](#consequences)

- An error reply of any shape would end in a jdssc error, which the handlers of jdssc and the plugin would act on.
- A disk delete whose detach gets a reply without an error object would log the warning of `_delete_volume` and delete the zvol.
  Today jdssc stops there with status 1.
- The commands would log the appliance's message, in place of a traceback.
- On JovianDSS 2, a share read during the share comment fault would end in a jdssc error that names code 500.
- A rejected login on JovianDSS 2 would end every call in a jdssc error, where three calls raise `KeyError` today.
- A general error would name the HTTP code, where it reads "Unknown" today.
- An OS error reply that every attempt meets would end in the appliance's message, in place of a communication failure.
  The request would reach the appliance as often as today, and an error that passes on a later attempt would still pass.
- An empty error object would make `extend_lun` and `extend_nas_volume` raise `JDSSRESTException`, where they raise a general error today.
- Three calls would still raise a Python error for a success code that they do not expect, until question 2 is answered.
- A unit test that hands a REST call a reply directly would have to give it a completed error object.

Confidence: high for the replies that the recordings show.
A prototype of stages 1 and 2 was run against all 59 calls through the real proxy. [Measurements](#measurements)
The 184 unit tests of jdssc passed with it.
Re-evaluate when a REST call reads a field of the error object other than `class`, `errno` and `message`.
Re-evaluate as well when the appliance answers a request of jdssc with an error under a success code.
Re-evaluate the resends once recordings show how often an OS error reply passes on a later attempt.

## Risks
[Risks](#risks)

**Backward compatibility, preserved.** Every reply that jdssc recognises would raise the same error as today.
The commands, their options and the requests that jdssc sends would stay the same.

**Backward compatibility, not preserved.** The text of a general error would change, since it would name the HTTP code.
A reply without an error object would no longer give the text "Request ... failure".
An OS error reply that every attempt meets would raise `JDSSOSException`, in place of `JDSSCommunicationFailure`.
An empty error object would change the error of the two extend calls.
A handler that goes on after a jdssc error would also go on after replies that stop jdssc today.

1. **A caller that treats a communication failure apart could act differently on an OS error.**
   After stage 2, an OS error reply that every attempt meets would raise `JDSSOSException` in place of `JDSSCommunicationFailure`.
   Nine command handlers log their own message for a communication failure, and would log the appliance's message instead. [volume.py:244–250](../../jdssc/jdssc/volume.py#L244-L250)
   `list_volumes` passes a communication failure on, but turns any other jdssc error into a plain `Exception`. [kisoofs_plugin_jdssc_list_volumes_turns_jdss_error_into_python_exception](#kisoofs_plugin_jdssc_list_volumes_turns_jdss_error_into_python_exception)
   An OS error there would end in a traceback that holds the appliance's message, where today it ends in the communication failure.
   Guard: the plugin fails the operation either way.
   The plugin checks only whether jdssc exited with status 0. [Common.pm:1507–1520](../../OpenEJovianDSS/Common.pm#L1507-L1520)
2. **A handler that goes on after a jdssc error could go on where jdssc stops today.**
   For example, `_delete_volume` would delete the zvol after a detach whose reply had no error object, and could leave an empty target.
   Guard: the warning that `_delete_volume` logs, which is how the handler is meant to work. [driver.py:427–432](../../jdssc/jdssc/jovian_common/driver.py#L427-L432)
3. **A REST call added later could read a field that the completion does not supply.**
   It would then raise a Python error for an incomplete error object.
   Guard: [rule_plugin_jdssc_rest_every_error_reply_raises_jdss_exception](#rule_plugin_jdssc_rest_every_error_reply_raises_jdss_exception) and the test built from [Testing step 1](#testing).
4. **A unit test that hands a REST call a reply directly would not see the completion.**
   Such a test could use a reply that the proxy never returns, and find or miss a Python error that cannot happen.
   Guard: none in the code.
   The tests built from Testing steps 1 to 3 send their replies through the proxy.
5. **An empty error object would change the error of the two extend calls.**
   `extend_lun` and `extend_nas_volume` test `if resp["error"]:`, which `{}` fails and a completed object passes. [rest.py:272–278](../../jdssc/jdssc/jovian_common/rest.py#L272-L278), [rest.py:2159–2167](../../jdssc/jdssc/jovian_common/rest.py#L2159-L2167)
   They would raise `JDSSRESTException`, where they raise a general error today.
   The message would change, and so could the exit status of the command.
   No recording shows an empty error object.
   Guard: both are jdssc errors, which every handler catches.
   The plugin checks only whether jdssc exited with status 0. [Common.pm:1507–1520](../../OpenEJovianDSS/Common.pm#L1507-L1520)

## Affected systems and files
[Affected_systems_and_files](#affected-systems-and-files)

**Table 2 — Affected systems** · `tbl_systems_affected`

| System | Effect of this document | Where |
|---|---|---|
| jdssc REST layer | Completes the error object of a failed reply, names the HTTP code in a general error, and raises an OS error once the resends are spent | Stages 1 and 2 |
| jdssc driver and commands | No code change. They receive jdssc errors where Python errors reached `main` before | — |
| Proxmox plugin | No code change. It receives the commands' messages in place of tracebacks | — |
| JovianDSS appliance | No change. It gets the same requests as today | — |
| Packaging | The changelog names the change | Stage 3 |
| Not affected | The REST requests that jdssc sends, the jdssc commands and their options, and the plugin's Perl code and configuration | |

**Table 3 — Affected files** · `tbl_files_affected`

| File | Change | Stage |
|---|---|---|
| `jdssc/jdssc/jovian_common/rest_proxy.py` | Add `_error_fields`, complete the error object in `_send`, and give a 204 reply an `error` field | 1 |
| `jdssc/jdssc/jovian_common/rest.py` | Accept a reply without an error object in `_general_error`, and name the HTTP code | 1 |
| `jdssc/jdssc/jovian_common/rest_proxy.py` | Keep an OS error in the request loop and raise it after the last round, and read the hook's error object through `_error_fields` | 2 |
| `debian/changelog` | Record stages 1 and 2 | 3 |

## Testing
[Testing](#testing)

1. **A failed reply without an error object** ([bug_plugin_jdssc_rest_failed_reply_without_error_object_raises_python_error](#bug_plugin_jdssc_rest_failed_reply_without_error_object_raises_python_error)).
   Sent through the proxy with code 500 and `"error": null`, every REST call raises `JDSSException` or a subclass, and none raises a Python error.
   The message of a general error names the request and code 500.
2. **An error object without `errno`** ([bug_plugin_jdssc_rest_error_object_without_errno_raises_key_error](#bug_plugin_jdssc_rest_error_object_without_errno_raises_key_error)).
   A snapshot delete answered with code 500, class `opene.storage.zfs.zfs.ZfsOeError` and no `errno` raises `JDSSException`.
   The recordings show this reply for a snapshot delete under the path of a dataset.
3. **An error object without `class`** ([bug_plugin_jdssc_rest_error_object_without_class_raises_key_error](#bug_plugin_jdssc_rest_error_object_without_class_raises_key_error)).
   A target delete answered 401 with only `message` and `url`, as JovianDSS 2 answers, raises `JDSSException` with the appliance's message.
   A share read answered 500 with only `message` and `url`, as during the share comment fault, does the same.
4. **Recognised error replies** ([rule_plugin_jdssc_rest_recognised_error_reply_keeps_its_exception](#rule_plugin_jdssc_rest_recognised_error_reply_keeps_its_exception)).
   For complete error objects of the kinds that the recordings show, each REST call raises the same error as in the current code.
   The cases are a missing resource with `errno` 1, a 404 `ItemNotFoundError` and a 409 conflict.
   They also include a busy dataset with `errno` 1000, an existing snapshot with `errno` 5 and a 400 validation error.
5. **A GET without data** ([impl_plugin_jdssc_rest_proxy_failed_reply_error_object_completed](#impl_plugin_jdssc_rest_proxy_failed_reply_error_object_completed)).
   A GET answered 200 with `"data": null` and `"error": null` is still sent again to the next host.
   It ends as a communication failure once every round is spent.
6. **An OS error reply** ([bug_plugin_jdssc_rest_proxy_os_error_reply_ends_as_communication_failure](#bug_plugin_jdssc_rest_proxy_os_error_reply_ends_as_communication_failure), [decision 3](#3-td_plugin_jdssc_rest_os_error_reply_resends_kept)).
   A create answered 500 with class `opene.tools.scstadmin.ScstAdminError` on every attempt reaches the appliance as often as in the current code.
   It then raises `JDSSOSException` with the appliance's message.
   An `exceptions.OSError` reply without `errno` does the same.
7. **A disk delete whose detach gets a reply without an error object** ([risk 2](#risks)).
   `_delete_volume` logs its warning and deletes the zvol, and jdssc exits with status 0.
8. **A success code that a call does not expect** ([question 2](#open-questions)).
   What has to hold follows from the answer to question 2.
   Until then, the result is the list of the eight calls that still raise a Python error for code 200.
9. **jdssc against JovianDSS 2** ([gap_lab_jdssc_against_jovian_dss_2](#gap_lab_jdssc_against_jovian_dss_2)).
   On the lab appliance of JovianDSS 2, send a target delete through jdssc with the storage's Basic login.
   Record the reply and the error that jdssc raises.
   A Python error, or a reply other than the recorded 401, leaves the gap open.
10. **An OS error that passes on a later attempt** ([rule_plugin_jdssc_rest_proxy_resends_as_today](#rule_plugin_jdssc_rest_proxy_resends_as_today)).
    A create answered with an OS error on its first attempt and with 201 on its second succeeds, as in the current code.
11. **An empty error object in the extend calls** ([risk 5](#risks)).
    `extend_lun` and `extend_nas_volume` answered 500 with `"error": {}` raise `JDSSRESTException`.
    The test records the change that risk 5 describes.

These cases do not show how often either release sends a failed reply without an error object, or an OS error reply. [Evidence gaps](#evidence-gaps)

## Related documents
[Related_documents](#related-documents)

- ADR 0011, on iSCSI targets left empty after a target prefix change, relies on this document.
  Its stage 1 sends the target delete of a disk delete through `_detach_target_volume`, which passes a Python error on.
  With this document, a reply without an error object there gives the warning of its risk 2, in place of stopping the delete.
  Implement this document first.
- The JWT authentication design shares this document's number by [decision 1](#1-td_adr_record_number_0010_shared_with_jwt_design). [JWT authentication design](https://github.com/open-e/JovianDSS-Proxmox/blob/adefebdc941053df84ff0ce25347cb6adaca8b95/docs/design/0010-jwt-rest-authentication-design.md)
  Its token login decides whether jdssc reaches the replies of JovianDSS 2. [gap_lab_jdssc_against_jovian_dss_2](#gap_lab_jdssc_against_jovian_dss_2)
- The issue on a failed reply without an error object describes the first finding and its effect on ADR 0011. [Issue](../issues/jdssc-failed-reply-without-error-object.md)
- Review finding F-16 brought the resend of a GET without data, which stage 1 keeps. [Review finding F-16](../issues/code-review-4e6281d.md#f-16-rest-failover-retry-window-cut-below-joviandss-vip-failover-time)
- The recordings of the appliance's REST API hold the reply shapes. [jdss-rest-api-spec](https://github.com/open-e/jdss-rest-api-spec/tree/d10f693da89b3f0f25790bd275859ecdf69acf2a/empirical)
- pve-testing runs this document's lab steps. Its registry of names holds this document's names as of 2026-12-18, and takes no more ([decision 7](#7-td_adr_names_imported_per_record_in_place_of_registry)). [pve-testing registry](https://github.com/open-e/pve-testing/blob/f259362/issues/README.md)

### Imported names
[Imported_names](#imported-names)

This document uses no name of another record.

### Future work: success replies without the expected data
[Future_work_success_replies_without_the_expected_data](#future-work-success-replies-without-the-expected-data)

The fault is [kisoofs_plugin_jdssc_rest_success_reply_without_expected_data_key_raises_key_error](#kisoofs_plugin_jdssc_rest_success_reply_without_expected_data_key_raises_key_error).
The resend of a GET without data already covers a reply whose `data` is null.
A later record decides whether jdssc checks the shape of a success reply.

### Future work: 401 replies in plain text
[Future_work_401_replies_in_plain_text](#future-work-401-replies-in-plain-text)

The fault is [kisoofs_plugin_jdssc_rest_proxy_plain_text_401_exits_past_handlers](#kisoofs_plugin_jdssc_rest_proxy_plain_text_401_exits_past_handlers).
JovianDSS 1 answers every rejected login this way.
A later record decides whether it becomes a jdssc error.

### Future work: resends of an OS error reply
[Future_work_resends_of_an_OS_error_reply](#future-work-resends-of-an-os-error-reply)

The fault is [kisoofs_plugin_jdssc_rest_proxy_os_error_reply_resent_every_round](#kisoofs_plugin_jdssc_rest_proxy_os_error_reply_resent_every_round), which [decision 3](#3-td_plugin_jdssc_rest_os_error_reply_resends_kept) keeps.
No recording shows how often such an error passes on a later attempt. [gap_jdss_rest_os_error_reply_classes](#gap_jdss_rest_os_error_reply_classes)
A later record, with that evidence, decides whether the resends end or get a count of their own.

## Advice
[Advice](#advice)

- 2026-07-06 — The review of commit 4e6281d brought the resend of a successful GET without data. [Review finding F-16](../issues/code-review-4e6281d.md#f-16-rest-failover-retry-window-cut-below-joviandss-vip-failover-time)
- 2026-11-05 to 2026-11-06 — The recordings found the share comment fault on JovianDSS 2. [Share comment fault report](https://github.com/open-e/jdss-rest-api-spec/blob/d10f693da89b3f0f25790bd275859ecdf69acf2a/bug-reports/report-share-comment-newline.md)
- 2026-11-30 — The recordings of the REST API reached the commit that this document cites. [jdss-rest-api-spec](https://github.com/open-e/jdss-rest-api-spec/tree/d10f693da89b3f0f25790bd275859ecdf69acf2a/empirical)
- 2026-12-17 — The review of ADR 0011 found that a target delete without an error object stops a disk delete. [Issue](../issues/jdssc-failed-reply-without-error-object.md)
- 2026-12-17 — Runs of every REST call through the proxy found the other shapes and tested a prototype of stages 1 and 2. [Measurements](#measurements)
- 2026-12-17 — The user asked for this document under number 0010, and to take JovianDSS 2 into account. [Decision 1](#1-td_adr_record_number_0010_shared_with_jwt_design)
- 2026-12-18 — The user put the absence of regressions and new bugs first among the priorities. [Decision 4](#4-td_plugin_jdssc_rest_error_handling_priorities_no_regression_first)
- 2026-12-18 — A run showed that raising an OS error at once fails a create whose second attempt succeeds. [Measurements](#measurements)
- 2026-12-18 — The user chose to keep the resends of an OS error reply. [Decision 3](#3-td_plugin_jdssc_rest_os_error_reply_resends_kept)
- 2026-12-18 — The user added the kind `kisoofs_` for known issues out of scope, and a fixed Appendix part for bugs. [Decision 5](#5-td_adr_known_issues_out_of_scope_kind_kisoofs)
- 2026-12-18 — The user asked for findings in subsections, with diagrams where they help, and for the aspect Found by. [Decision 6](#6-td_adr_findings_described_in_subsections_with_found_by)
- 2026-12-21 — The user replaced the registry of names with a list of imported names in each record, and renamed Relationship to other designs. [Decision 7](#7-td_adr_names_imported_per_record_in_place_of_registry)

## Appendix
[Appendix](#appendix)

### Bugs
[Bugs](#bugs)

Each bug is a reply of the appliance that a REST call or the proxy does not turn into the jdssc error it should.
The places are in `rest.py` and `rest_proxy.py` of the current code.

#### bug_plugin_jdssc_rest_failed_reply_without_error_object_raises_python_error

##### Where

- `_general_error`, [rest.py:115–130](../../jdssc/jdssc/jovian_common/rest.py#L115-L130), which builds the error of almost every failed request.
- About twenty more lines that test `'message' in resp['error']` or `'class' in resp.get('error', {})`, such as [rest.py:469](../../jdssc/jdssc/jovian_common/rest.py#L469), [rest.py:588](../../jdssc/jdssc/jovian_common/rest.py#L588) and [rest.py:1848](../../jdssc/jdssc/jovian_common/rest.py#L1848).

##### What happens

For a reply with a failure code and `"error": null`, `_general_error` calls `get` on `None` and raises `AttributeError`.
The other lines raise `TypeError`.
Neither is a `JDSSException`, so the error passes every handler that catches jdssc errors.
The graph shows a disk delete whose detach meets such a reply.

```mermaid
flowchart TD
    C["delete in volume.py: catches JDSSException"] --> V["delete_volume, then _delete_volume in driver.py: catches JDSSException around the detach"]
    V --> D["_detach_volume"]
    D --> R["get_targets, get_target_luns or detach_target_vol in rest.py"]
    R --> S["_send: a failure code, and error None"]
    S --> G["_general_error: calls get on None"]
    G -.->|"AttributeError passes both handlers"| M["main of jdssc: traceback and status 1"]
```

##### Effect

56 of the 59 calls raise a Python error.
The handlers of the driver, the commands and the plugin do not run, and jdssc exits with status 1 and a traceback.

##### Evidence

Code reading, and a run of every call through the proxy ([Measurements](#measurements)).
The [issue](../issues/jdssc-failed-reply-without-error-object.md) shows the effect on a disk delete.
No recording shows such a reply ([gap_jdss_rest_failed_reply_without_error_object](#gap_jdss_rest_failed_reply_without_error_object)).

##### Found by

The full code review of v1.0.0, dated 2026-07-28, found it first, in four calls that index `resp["error"]` without a check ([D10](../issues/code-review-v1.0.0-full.md#d10-medium--none-unsafe-rest-error-handling)).
The review does not name who ran it, or which model.
Claude Opus 5.5 (`claude-opus-5-5`), as a subagent checking ADR 0011 against the code, found it in `_general_error` on 2026-12-17.
ADR 0011 was then numbered 0010.
The [issue](../issues/jdssc-failed-reply-without-error-object.md) records that finding.

##### Assigned to

[impl_plugin_jdssc_rest_proxy_failed_reply_error_object_completed](#impl_plugin_jdssc_rest_proxy_failed_reply_error_object_completed) and [impl_plugin_jdssc_rest_general_error_names_http_code](#impl_plugin_jdssc_rest_general_error_names_http_code), stage 1.

#### bug_plugin_jdssc_rest_error_object_without_errno_raises_key_error

##### Where

- `modify_property_lun`, [rest.py:430](../../jdssc/jdssc/jovian_common/rest.py#L430)
- `create_snapshot`, [rest.py:1066](../../jdssc/jdssc/jovian_common/rest.py#L1066)
- `create_volume_from_snapshot`, [rest.py:1110](../../jdssc/jdssc/jovian_common/rest.py#L1110)
- `delete_snapshot`, [rest.py:1171](../../jdssc/jdssc/jovian_common/rest.py#L1171)
- `get_snapshot_rollback`, [rest.py:1643](../../jdssc/jdssc/jovian_common/rest.py#L1643)

##### What happens

On code 500 with an error object, each reads `resp["error"]["errno"]`.
It raises `KeyError` when the object has no `errno`.

##### Effect

The call raises a Python error where it would raise a general jdssc error.

##### Evidence

Code reading.
The recordings hold code-500 replies without `errno` to a snapshot delete ([recording](https://github.com/open-e/jdss-rest-api-spec/blob/d10f693da89b3f0f25790bd275859ecdf69acf2a/empirical/jdss1/v4/d/pools/+poolname+/volumes/+volumename+/snapshots/+snapshotname+/DELETE-doc#L48-L58)).
They answer a path that names a dataset, and names that are not valid UTF-8.
jdssc sends neither.

##### Found by

Claude Opus 5.5 (`claude-opus-5-5`), on 2026-12-17, in a scan that answered every REST call with a code-500 error object without `errno`.
The user asked for the scan.

##### Assigned to

[impl_plugin_jdssc_rest_proxy_failed_reply_error_object_completed](#impl_plugin_jdssc_rest_proxy_failed_reply_error_object_completed), stage 1, which completes `errno`.

#### bug_plugin_jdssc_rest_error_object_without_class_raises_key_error

##### Where

- `delete_target`, [rest.py:614–616](../../jdssc/jdssc/jovian_common/rest.py#L614-L616)
- `delete_nas_volume`, [rest.py:1766–1768](../../jdssc/jdssc/jovian_common/rest.py#L1766-L1768)
- `get_share`, [rest.py:1783–1785](../../jdssc/jdssc/jovian_common/rest.py#L1783-L1785)

##### What happens

For a code other than 404, each compares `resp["error"]["class"]` with the class of a missing item.
It raises `KeyError` when the object has no `class`.
JovianDSS 2 sends such an object in two cases.

###### A rejected login

Every 401 of JovianDSS 2 has only `message` and `url` ([recording](https://github.com/open-e/jdss-rest-api-spec/blob/d10f693da89b3f0f25790bd275859ecdf69acf2a/empirical/hurl/project-status.md?plain=1#L447)).
So with wrong credentials, the three calls raise `KeyError` where they would raise a jdssc error.

###### A share read during the share comment fault

JovianDSS 2 answers a share read with code 500 and no `class` or `errno` during the share comment fault.
The recordings hold 2487 such replies ([recording](https://github.com/open-e/jdss-rest-api-spec/blob/d10f693da89b3f0f25790bd275859ecdf69acf2a/empirical/jdss2/v4/d/shares/+sharename+/GET-doc#L39-L46)).

##### Effect

On JovianDSS 2, a rejected login or a share read during the share comment fault ends in a Python error.

##### Evidence

The recordings of JovianDSS 2 named under each case, and code reading.

##### Found by

The full code review of v1.0.0, dated 2026-07-28, found that these three calls index the error object without a check ([D10](../issues/code-review-v1.0.0-full.md#d10-medium--none-unsafe-rest-error-handling)).
The review does not name who ran it, or which model.
Claude Opus 5.5 (`claude-opus-5-5`) matched the fault to the replies of JovianDSS 2 on 2026-12-17, in its scan of every REST call.

##### Assigned to

[impl_plugin_jdssc_rest_proxy_failed_reply_error_object_completed](#impl_plugin_jdssc_rest_proxy_failed_reply_error_object_completed), stage 1, which completes `class`.

#### bug_plugin_jdssc_rest_general_error_message_names_no_http_code

##### Where

`_general_error`, [rest.py:115–130](../../jdssc/jdssc/jovian_common/rest.py#L115-L130).

##### What happens

The message reads the `code` field of the error object, which no recorded error object has.
So every general error reads "code: Unknown".

##### Effect

The message does not say whether the appliance answered 400, 404 or 500.

##### Evidence

Code reading.
The error objects of the recordings hold `class`, `errno`, `message` and `url` only.

##### Found by

A live run on pve-91-1, on 2026-08-12, saw that the HTTP code is lost on its way to the error message ([ISSUES.md, Issue 10](../issues/ISSUES.md#issue-10-activation-retry-ladder-retries-non-retryable-errors)).
The commit that added that text, `13d3f95`, calls the file an AI-generated issue list, and names no model.
Claude Opus 5.5 (`claude-opus-5-5`) traced the message to `_general_error` on 2026-12-17, while writing this document.

##### Assigned to

[impl_plugin_jdssc_rest_general_error_names_http_code](#impl_plugin_jdssc_rest_general_error_names_http_code), stage 1.

#### bug_plugin_jdssc_rest_proxy_os_error_reply_ends_as_communication_failure

##### Where

- The hook `_handle_500`, [rest_proxy.py:294–322](../../jdssc/jdssc/jovian_common/rest_proxy.py#L294-L322).
- The catch-all of the request loop, [rest_proxy.py:197–201](../../jdssc/jdssc/jovian_common/rest_proxy.py#L197-L201).

##### What happens

The hook raises `JDSSOSException` inside the send.
The loop takes it as a failed send and goes on with the next host.
Once every round is spent, it raises `JDSSCommunicationFailure`.
An OS error without `errno` raises `KeyError` in the hook, with the same result.
The diagram shows a request whose every attempt meets an OS error reply.

```mermaid
sequenceDiagram
    participant C as REST call in rest.py
    participant R as request, the loop of the proxy
    participant S as _send and the hook _handle_500
    participant A as Appliance
    C->>R: request
    loop each of 17 rounds, by default
        loop each host
            R->>S: send to the host
            S->>A: the request
            A-->>S: 500, class ScstAdminError
            S--xR: the hook raises JDSSOSException
            Note over R: the catch-all takes it as a failed send, and goes on with the next host
        end
        Note over R: sleeps 3 seconds
    end
    R--xC: raises JDSSCommunicationFailure
```

##### Effect

The caller sees a communication failure in place of the appliance's message.

##### Evidence

Code reading, and a run with a fake connection ([Measurements](#measurements)).
In that run, every call answered with `ScstAdminError` raised `JDSSCommunicationFailure`.
No recording shows either class ([gap_jdss_rest_os_error_reply_classes](#gap_jdss_rest_os_error_reply_classes)).

##### Found by

The full code review of v1.0.0, dated 2026-07-28, found it as [D1](../issues/code-review-v1.0.0-full.md#d1-high--transport-retriesmasks-genuine-storage-errors).
The review does not name who ran it, or which model.
Claude Opus 5.5 (`claude-opus-5-5`) found it again on 2026-12-17, in its scan of every REST call.

##### Assigned to

[impl_plugin_jdssc_rest_proxy_os_error_raised_after_resends](#impl_plugin_jdssc_rest_proxy_os_error_raised_after_resends), stage 2.

##### Supersedes

`bug_plugin_jdssc_rest_proxy_os_error_reply_sent_again_as_communication_failure`, which held this fault and the resends as one bug until 2026-12-18.
This document fixes the error that the caller sees, and [decision 3](#3-td_plugin_jdssc_rest_os_error_reply_resends_kept) keeps the resends, so each got a name of its own.

#### bug_plugin_jdssc_rest_unexpected_success_code_raises_python_error

##### Where

- `extend_lun`, [rest.py:257–281](../../jdssc/jdssc/jovian_common/rest.py#L257-L281)
- `delete_lun`, [rest.py:435–512](../../jdssc/jdssc/jovian_common/rest.py#L435-L512)
- `create_target`, [rest.py:539–592](../../jdssc/jdssc/jovian_common/rest.py#L539-L592)
- `delete_target_user`, [rest.py:873–896](../../jdssc/jdssc/jovian_common/rest.py#L873-L896)
- `attach_target_vol`, [rest.py:962–1011](../../jdssc/jdssc/jovian_common/rest.py#L962-L1011)
- `create_share`, [rest.py:1790–1837](../../jdssc/jdssc/jovian_common/rest.py#L1790-L1837)
- `delete_share`, [rest.py:1839–1854](../../jdssc/jdssc/jovian_common/rest.py#L1839-L1854)
- `extend_nas_volume`, [rest.py:2143–2167](../../jdssc/jdssc/jovian_common/rest.py#L2143-L2167)

##### What happens

Each takes one success code, such as 201 or 204.
Another success code goes down the error path with `"error": null`, where the call raises `AttributeError` or `TypeError`.

##### Effect

An operation that the appliance carried out ends in a Python error.

##### Evidence

Code reading, and a run of every call with code 200 ([Measurements](#measurements)).
The recordings show each of these requests answered with the code that its call expects.

##### Found by

Claude Opus 5.5 (`claude-opus-5-5`), on 2026-12-17, in a scan that answered every REST call with a success code that the call does not expect.
The user asked for the scan.

##### Assigned to

Not assigned: [question 2](#open-questions) decides what such a code means.

### Code segments
[Code_segments](#code-segments)

The first six segments show the core of each option, as a diff against the current code with ten lines of context.
Each applies alone, and the 184 unit tests of jdssc pass with it.
The last three are the diffs of the implementation items, the whole change of stages 1 and 2.

#### diff_plugin_jdssc_rest_error_object_completed_in_proxy

Diff of [aopt_plugin_jdssc_rest_error_object_completed_in_proxy](#aopt_plugin_jdssc_rest_error_object_completed_in_proxy), an option of [Group 1](#group-1-reading-an-incomplete-error-object).
`_send` completes the error object of every reply from code 300 up.
The change of `_general_error`, which the option also makes, is left out.

```diff
--- a/jdssc/jdssc/jovian_common/rest_proxy.py
+++ b/jdssc/jdssc/jovian_common/rest_proxy.py
@@ -55,20 +55,36 @@
     """
     value = config.get(key)
     if value is None or value == '':
         return default
     return int(value)
 
 
 LOG = logging.getLogger(__name__)
 
 
+def _error_fields(error):
+    """Return the error object of a failed reply with the fields jdssc reads.
+
+    A failed reply may carry no error object, or one without `class`,
+    `errno` or `message`. The REST calls read these fields directly, so
+    give `class` and `message` an empty string and `errno` None where
+    the reply has none.
+    """
+    fields = dict(error) if isinstance(error, dict) else {}
+    for key in ('class', 'message'):
+        if not isinstance(fields.get(key), str):
+            fields[key] = ''
+    fields.setdefault('errno', None)
+    return fields
+
+
 class JovianDSSRESTProxy(object):
     """Jovian REST API proxy"""
 
     def __init__(self, config):
         """:param config: list of config values."""
 
         self.proto = 'http'
         if config.get('driver_use_ssl', True):
             self.proto = 'https'
 
@@ -282,20 +298,23 @@
                 LOG.error(("Authentication Error. Please make sure that "
                            "user name and password are correct"))
                 # TODO: provide proper error handling with dedicated exception
                 exit(1)
 
         data = json.loads(response_obj.text)
 
         ret["error"] = data.get("error")
         ret["data"] = data.get("data")
 
+        if ret['code'] >= 300:
+            ret["error"] = _error_fields(ret["error"])
+
         return ret
 
     @staticmethod
     def _handle_500(resp, *args, **kwargs):
         """Handle OS error on a storage side"""
 
         error = None
         if resp.status_code == 500:
             try:
                 data = json.loads(resp.text)
```

#### diff_plugin_jdssc_rest_error_fields_read_with_defaults_in_each_call

Diff of [aopt_plugin_jdssc_rest_error_fields_read_with_defaults_in_each_call](#aopt_plugin_jdssc_rest_error_fields_read_with_defaults_in_each_call), an option of [Group 1](#group-1-reading-an-incomplete-error-object).
The helper, and two of the about thirty places that read a field: `_general_error` and `create_snapshot`.

```diff
--- a/jdssc/jdssc/jovian_common/rest.py
+++ b/jdssc/jdssc/jovian_common/rest.py
@@ -105,28 +105,39 @@
         self.dataset_exists_msg = (
             re.compile(r"^cannot create '.*': dataset already exists$"))
 
         self.no_space_left = (
             re.compile(r"^New zvol size\(\d+\) exceeds available space on pool"
                        r" .+\(\d+\).$"))
 
         self.message_vip_allowed_portals_not_supported = (
             re.compile((r"^Additional properties are not allowed \('vip_allowed_portals' was unexpected\)$")))
 
+    @staticmethod
+    def _error_field(resp, key, default=None):
+        """Return a field of the error object of a reply, or default.
+
+        A failed reply may carry no error object, or one without the field.
+        """
+        error = resp.get('error')
+        if not isinstance(error, dict):
+            return default
+        return error.get(key, default)
+
     def _general_error(self, url, resp):
         reason = "Request %s failure" % url
         LOG.debug("error resp %s", resp)
         if 'error' in resp:
 
-            eclass = resp['error'].get('class', 'Unknown')
-            code = resp['error'].get('code', 'Unknown')
-            msg = resp['error'].get('message', 'Unknown')
+            eclass = self._error_field(resp, 'class', 'Unknown')
+            code = self._error_field(resp, 'code', 'Unknown')
+            msg = self._error_field(resp, 'message', 'Unknown')
 
             reason = _("Request to %(url)s failed with code: %(code)s "
                        "of type: %(eclass)s reason: %(message)s")
             reason = (reason % {'url': url,
                                 'code': code,
                                 'eclass': eclass,
                                 'message': msg})
         raise jexc.JDSSException(reason=reason)
 
     def get_active_host(self):
@@ -1056,24 +1067,24 @@
                  {'snap': jcom.idname(snapshot_name),
                   'vol': jcom.idname(volume_name)})
 
         resp = self.rproxy.pool_request('POST', req, json_data=jbody)
 
         if not resp["error"] and resp["code"] in (200, 201, 204):
             return
 
         if resp["code"] == 500:
             if resp["error"]:
-                if resp["error"]["errno"] == 5:
+                if self._error_field(resp, 'errno') == 5:
                     raise jexc.JDSSSnapshotExistsException(
                         snapshot_name, volume_name)
-                if resp["error"]["errno"] == 1:
+                if self._error_field(resp, 'errno') == 1:
                     raise jexc.JDSSVolumeNotFoundException(
                         volume=volume_name)
 
         self._general_error(req, resp)
 
     def create_volume_from_snapshot(self, volume_name, snapshot_name,
                                     original_vol_name, **options):
         """create_volume_from_snapshot.
 
         POST /volumes/<string:volumename>/clone
```

#### diff_plugin_jdssc_rest_python_errors_converted_at_call_boundary

Diff of [aopt_plugin_jdssc_rest_python_errors_converted_at_call_boundary](#aopt_plugin_jdssc_rest_python_errors_converted_at_call_boundary), an option of [Group 1](#group-1-reading-an-incomplete-error-object).
A class decorator wraps every public method of `JovianRESTAPI`.

```diff
--- a/jdssc/jdssc/jovian_common/rest.py
+++ b/jdssc/jdssc/jovian_common/rest.py
@@ -8,20 +8,21 @@
 #         http://www.apache.org/licenses/LICENSE-2.0
 #
 #    Unless required by applicable law or agreed to in writing, software
 #    distributed under the License is distributed on an "AS IS" BASIS, WITHOUT
 #    WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied. See the
 #    License for the specific language governing permissions and limitations
 #    under the License.
 
 
 """REST cmd interoperation class for Open-E JovianDSS driver."""
+import functools
 import re
 import time
 import random
 
 import logging
 
 from jdssc.jovian_common import exception as jexc
 from jdssc.jovian_common import rest_proxy
 from jdssc.jovian_common.stub import _
 
@@ -34,20 +35,45 @@
 # the password length was also confirmed live - HTTP 400 ValidationError
 # "Password is allowed to contain from 12 to 255 characters").
 # re.ASCII pins \w to ASCII - the appliance rule is ASCII.
 chapUserNamePattern = re.compile(r'^\w([a-zA-Z0-9-_]*\w)?$', re.ASCII)
 chapPasswordPattern = re.compile(r'^[a-zA-Z0-9-_!@%()+?.:;]+$', re.ASCII)
 
 CHAP_PASSWORD_MIN_LEN = 12
 CHAP_PASSWORD_MAX_LEN = 255
 
 
+def _jdss_errors_only(cls):
+    """Make every public method of cls raise jdssc errors only.
+
+    A method that raises any other exception raises JDSSException in its
+    place, with the method's name and the original error.
+    """
+    def wrap(method):
+        @functools.wraps(method)
+        def wrapper(*args, **kwargs):
+            try:
+                return method(*args, **kwargs)
+            except jexc.JDSSException:
+                raise
+            except Exception as err:
+                raise jexc.JDSSException(
+                    reason="%s failed: %r" % (method.__name__, err)) from err
+        return wrapper
+
+    for name, member in list(vars(cls).items()):
+        if not name.startswith('_') and callable(member):
+            setattr(cls, name, wrap(member))
+    return cls
+
+
+@_jdss_errors_only
 class JovianRESTAPI(object):
     """Jovian REST API"""
 
     def __init__(self, config):
 
         self.pool = config.get('jovian_pool', 'Pool-0')
         self.configuration = config
         self.rproxy = rest_proxy.JovianDSSRESTProxy(config)
 
         self.resource_dne_msg = (
```

#### diff_plugin_jdssc_rest_proxy_os_error_raised_after_resends_loop

Diff of [aopt_plugin_jdssc_rest_proxy_os_error_raised_after_resends](#aopt_plugin_jdssc_rest_proxy_os_error_raised_after_resends), an option of [Group 2](#group-2-the-error-of-the-os-error-hook).
The loop keeps the OS error and raises it after the last round.
The hook's change, which reads the error object through `_error_fields` of Group 1, is left out.

```diff
--- a/jdssc/jdssc/jovian_common/rest_proxy.py
+++ b/jdssc/jdssc/jovian_common/rest_proxy.py
@@ -149,20 +149,21 @@
         self.active_host = (self.active_host + 1) % len(self.hosts)
 
     def request(self, request_method, req, json_data=None, apiv=4):
         """Send request to the specific url.
 
         :param request_method: GET, POST, DELETE
         :param req: where to send
         :param json_data: data
         """
         out = None
+        os_error = None
         for i in range(self.request_send_cycle_attempts):
 
             for i in range(len(self.hosts)):
                 try:
                     addr = "%(base)s%(req)s" % {
                         'base': self._get_base_url(apiv),
                         'req': req}
                     # LOG.debug("Sending %(t)s to %(addr)s data %(data)s",
                     #          {'t': request_method,
                     #           'addr': addr,
@@ -187,20 +188,26 @@
                 except requests.exceptions.ConnectionError as conerr:
                     LOG.debug("Connection error %(cerr)s", {'cerr': conerr})
                     self._next_host()
                     continue
 
                 except json.JSONDecodeError as decodeerr:
                     LOG.debug("Decode error %(derr)s", {'derr': decodeerr})
                     self._next_host()
                     continue
 
+                except jexc.JDSSOSException as oserr:
+                    LOG.debug("OS error %(oserr)s", {'oserr': oserr.message})
+                    os_error = oserr
+                    self._next_host()
+                    continue
+
                 except Exception as gerr:
                     LOG.debug("Request sending Error %(gerr)s",
                               {'gerr': str(gerr)})
                     self._next_host()
                     continue
 
                 # LOG.debug("Geting %(data)s from %(t)s to %(addr)s",
                 #          {'data': out, 't': request_method, 'addr': addr})
 
                 # JovianDSS under heavy load can answer a GET with a
@@ -224,20 +231,22 @@
                             LOG.debug("GET %(addr)s returned no data, "
                                       "retrying", {'addr': addr})
                             self._next_host()
                             continue
 
                 return out
 
             # Sleep between retry rounds; 0 retries without sleeping.
             if self.request_send_cycle_delay:
                 time.sleep(self.request_send_cycle_delay)
+        if os_error is not None:
+            raise os_error
         raise jexc.JDSSCommunicationFailure(self.hosts, req)
 
     def pool_request(self, request_method, req, json_data=None, apiv=4):
         """Send request to the specific url.
 
         :param request_method: GET, POST, DELETE
         :param url: where to send
         :param json_data: data
         """
         req = "/pools/{pool}{req}".format(pool=self.pool, req=req)
```

#### diff_plugin_jdssc_rest_proxy_jdss_errors_passed_through_request_loop

Diff of [aopt_plugin_jdssc_rest_proxy_jdss_errors_passed_through_request_loop](#aopt_plugin_jdssc_rest_proxy_jdss_errors_passed_through_request_loop), an option of [Group 2](#group-2-the-error-of-the-os-error-hook).
A jdssc error leaves the loop before its catch-all.

```diff
--- a/jdssc/jdssc/jovian_common/rest_proxy.py
+++ b/jdssc/jdssc/jovian_common/rest_proxy.py
@@ -187,20 +187,23 @@
                 except requests.exceptions.ConnectionError as conerr:
                     LOG.debug("Connection error %(cerr)s", {'cerr': conerr})
                     self._next_host()
                     continue
 
                 except json.JSONDecodeError as decodeerr:
                     LOG.debug("Decode error %(derr)s", {'derr': decodeerr})
                     self._next_host()
                     continue
 
+                except jexc.JDSSException:
+                    raise
+
                 except Exception as gerr:
                     LOG.debug("Request sending Error %(gerr)s",
                               {'gerr': str(gerr)})
                     self._next_host()
                     continue
 
                 # LOG.debug("Geting %(data)s from %(t)s to %(addr)s",
                 #          {'data': out, 't': request_method, 'addr': addr})
 
                 # JovianDSS under heavy load can answer a GET with a
```

#### diff_plugin_jdssc_rest_proxy_os_error_hook_removed

Diff of [aopt_plugin_jdssc_rest_proxy_os_error_hook_removed](#aopt_plugin_jdssc_rest_proxy_os_error_hook_removed), an option of [Group 2](#group-2-the-error-of-the-os-error-hook).
The session no longer registers the hook, and the hook itself goes.

```diff
--- a/jdssc/jdssc/jovian_common/rest_proxy.py
+++ b/jdssc/jdssc/jovian_common/rest_proxy.py
@@ -116,21 +116,20 @@
         self.session = self._get_session()
 
     def _get_session(self):
         """Create and init new session object"""
 
         session = requests.Session()
         session.auth = (self.user, self.password)
         session.headers.update({'Connection': 'keep-alive',
                                 'Content-Type': 'application/json',
                                 'Authorization': 'Basic'})
-        session.hooks['response'] = [JovianDSSRESTProxy._handle_500]
         session.verify = self.verify
         if self.verify and self.cert:
             session.verify = self.cert
         return session
 
     def _get_base_url(self, apiv):
         """Get url prefix with active host"""
 
         api = 'v4'
         if str(apiv) == '3':
@@ -284,43 +283,13 @@
                 # TODO: provide proper error handling with dedicated exception
                 exit(1)
 
         data = json.loads(response_obj.text)
 
         ret["error"] = data.get("error")
         ret["data"] = data.get("data")
 
         return ret
 
-    @staticmethod
-    def _handle_500(resp, *args, **kwargs):
-        """Handle OS error on a storage side"""
-
-        error = None
-        if resp.status_code == 500:
-            try:
-                data = json.loads(resp.text)
-                error = data.get("error")
-            except json.JSONDecodeError as decodeerr:
-                LOG.error("JSON Decode error: %(derr)s",
-                          {'derr': str(decodeerr)})
-                return
-        else:
-            return
-
-        if error:
-            if "class" in error:
-                if error["class"] == "opene.tools.scstadmin.ScstAdminError":
-                    LOG.debug("ScstAdminError %(code)d %(msg)s",
-                              {'code': error["errno"],
-                               'msg': error["message"]})
-                    raise jexc.JDSSOSException(_(error["message"]))
-
-                if error["class"] == "exceptions.OSError":
-                    LOG.debug("OSError %(code)d %(msg)s",
-                              {'code': error["errno"],
-                               'msg': error["message"]})
-                    raise jexc.JDSSOSException(_(error["message"]))
-
     def get_active_host(self):
         """Return address of currently used host."""
         return self.hosts[self.active_host]
```

#### diff_plugin_jdssc_rest_proxy_failed_reply_error_object_completed

Diff of [impl_plugin_jdssc_rest_proxy_failed_reply_error_object_completed](#impl_plugin_jdssc_rest_proxy_failed_reply_error_object_completed), stage 1.
`_error_fields` gives a failed reply the three fields that the calls read.
The diff applies to the current code.

```diff
--- a/jdssc/jdssc/jovian_common/rest_proxy.py
+++ b/jdssc/jdssc/jovian_common/rest_proxy.py
@@ -62,6 +62,22 @@
 LOG = logging.getLogger(__name__)
 
 
+def _error_fields(error):
+    """Return the error object of a failed reply with the fields jdssc reads.
+
+    A failed reply may carry no error object, or one without `class`,
+    `errno` or `message`. The REST calls read these fields directly, so
+    give `class` and `message` an empty string and `errno` None where
+    the reply has none.
+    """
+    fields = dict(error) if isinstance(error, dict) else {}
+    for key in ('class', 'message'):
+        if not isinstance(fields.get(key), str):
+            fields[key] = ''
+    fields.setdefault('errno', None)
+    return fields
+
+
 class JovianDSSRESTProxy(object):
     """Jovian REST API proxy"""
 
@@ -274,6 +290,7 @@
 
         ret['code'] = response_obj.status_code
         if ret['code'] == 204:
+            ret["error"] = None
             ret["data"] = None
             return ret
 
@@ -289,6 +306,9 @@
         ret["error"] = data.get("error")
         ret["data"] = data.get("data")
 
+        if ret['code'] >= 300:
+            ret["error"] = _error_fields(ret["error"])
+
         return ret
 
     @staticmethod
```

#### diff_plugin_jdssc_rest_general_error_names_http_code

Diff of [impl_plugin_jdssc_rest_general_error_names_http_code](#impl_plugin_jdssc_rest_general_error_names_http_code), stage 1.
`_general_error` builds its message from what the reply holds, and names the HTTP code.
The diff applies to the current code.

```diff
--- a/jdssc/jdssc/jovian_common/rest.py
+++ b/jdssc/jdssc/jovian_common/rest.py
@@ -113,20 +113,15 @@
             re.compile((r"^Additional properties are not allowed \('vip_allowed_portals' was unexpected\)$")))
 
     def _general_error(self, url, resp):
-        reason = "Request %s failure" % url
         LOG.debug("error resp %s", resp)
-        if 'error' in resp:
+        error = resp.get('error') or {}
 
-            eclass = resp['error'].get('class', 'Unknown')
-            code = resp['error'].get('code', 'Unknown')
-            msg = resp['error'].get('message', 'Unknown')
-
-            reason = _("Request to %(url)s failed with code: %(code)s "
-                       "of type: %(eclass)s reason: %(message)s")
-            reason = (reason % {'url': url,
-                                'code': code,
-                                'eclass': eclass,
-                                'message': msg})
+        reason = _("Request to %(url)s failed with code: %(code)s "
+                   "of type: %(eclass)s reason: %(message)s")
+        reason = (reason % {'url': url,
+                            'code': resp.get('code', 'Unknown'),
+                            'eclass': error.get('class') or 'Unknown',
+                            'message': error.get('message') or 'Unknown'})
         raise jexc.JDSSException(reason=reason)
 
     def get_active_host(self):
```

#### diff_plugin_jdssc_rest_proxy_os_error_raised_after_resends_loop_and_hook

Diff of [impl_plugin_jdssc_rest_proxy_os_error_raised_after_resends](#impl_plugin_jdssc_rest_proxy_os_error_raised_after_resends), stage 2.
The loop keeps an OS error and raises it after the last round, and the hook reads a completed error object.
The diff applies after stage 1.

```diff
--- a/jdssc/jdssc/jovian_common/rest_proxy.py
+++ b/jdssc/jdssc/jovian_common/rest_proxy.py
@@ -172,6 +172,7 @@
         :param json_data: data
         """
         out = None
+        os_error = None
         for i in range(self.request_send_cycle_attempts):
 
             for i in range(len(self.hosts)):
@@ -210,6 +211,12 @@
                     self._next_host()
                     continue
 
+                except jexc.JDSSOSException as oserr:
+                    LOG.debug("OS error %(oserr)s", {'oserr': oserr.message})
+                    os_error = oserr
+                    self._next_host()
+                    continue
+
                 except Exception as gerr:
                     LOG.debug("Request sending Error %(gerr)s",
                               {'gerr': str(gerr)})
@@ -247,6 +254,8 @@
             # Sleep between retry rounds; 0 retries without sleeping.
             if self.request_send_cycle_delay:
                 time.sleep(self.request_send_cycle_delay)
+        if os_error is not None:
+            raise os_error
         raise jexc.JDSSCommunicationFailure(self.hosts, req)
 
     def pool_request(self, request_method, req, json_data=None, apiv=4):
@@ -327,19 +336,13 @@
         else:
             return
 
-        if error:
-            if "class" in error:
-                if error["class"] == "opene.tools.scstadmin.ScstAdminError":
-                    LOG.debug("ScstAdminError %(code)d %(msg)s",
-                              {'code': error["errno"],
-                               'msg': error["message"]})
-                    raise jexc.JDSSOSException(_(error["message"]))
-
-                if error["class"] == "exceptions.OSError":
-                    LOG.debug("OSError %(code)d %(msg)s",
-                              {'code': error["errno"],
-                               'msg': error["message"]})
-                    raise jexc.JDSSOSException(_(error["message"]))
+        error = _error_fields(error)
+        if error["class"] in ("opene.tools.scstadmin.ScstAdminError",
+                              "exceptions.OSError"):
+            LOG.debug("%(cls)s %(code)s %(msg)s",
+                      {'cls': error["class"], 'code': error["errno"],
+                       'msg': error["message"]})
+            raise jexc.JDSSOSException(_(error["message"]))
 
     def get_active_host(self):
         """Return address of currently used host."""
```

### Evidence
[Evidence](#evidence)

**Table 4 — Evidence sources** · `tbl_evidence_sources`

| Source | What it is | Use |
|---|---|---|
| Code reading | `rest.py`, `rest_proxy.py`, the driver, the commands and the plugin at the current code | where each reply is read, and who handles the result |
| Runs through the proxy | every REST call of the current code and of a prototype of stages 1 and 2, sent through the real proxy with a fake connection | which calls raise a Python error for each reply, and how often a request is sent |
| API recordings | the REST replies of JovianDSS 1 and 2, recorded with hurl, at commit `d10f693` of jdss-rest-api-spec | which error objects the appliance sends, and which fields they lack |
| Share comment fault report | the report of the fault on JovianDSS 2, in the same repository | the replies to share requests once the fault is present |
| Issue on a failed reply without an error object | the first finding, with its effect on a disk delete of ADR 0011 | the effect on a disk delete |

The recordings win over the comments in the code when the two disagree.
The runs show what the code does with a reply, not whether the appliance sends it.

### Evidence gaps
[Evidence_gaps](#evidence-gaps)

#### gap_jdss_rest_failed_reply_without_error_object

| | |
|---|---|
| Kind | a situation never recorded |
| Situation | a reply with a failure code and a JSON body whose `error` is null or missing |
| Why it matters | [bug_plugin_jdssc_rest_failed_reply_without_error_object_raises_python_error](#bug_plugin_jdssc_rest_failed_reply_without_error_object_raises_python_error) rests on code reading alone, and so does Testing step 1 |
| Result | not seen. Every failed reply of the recordings with a JSON body carries an error object |

#### gap_jdss_rest_os_error_reply_classes

| | |
|---|---|
| Kind | a situation never recorded |
| Situation | a reply of class `opene.tools.scstadmin.ScstAdminError` or `exceptions.OSError` |
| Why it matters | the hook, [bug_plugin_jdssc_rest_proxy_os_error_reply_ends_as_communication_failure](#bug_plugin_jdssc_rest_proxy_os_error_reply_ends_as_communication_failure), [kisoofs_plugin_jdssc_rest_proxy_os_error_reply_resent_every_round](#kisoofs_plugin_jdssc_rest_proxy_os_error_reply_resent_every_round) and decision 3 rest on it. No one knows how often such an error comes, or whether a second attempt survives it |
| Result | not seen in the recordings |

#### gap_lab_jdssc_against_jovian_dss_2

| | |
|---|---|
| Kind | a situation never recorded |
| Situation | jdssc sending requests to an appliance of JovianDSS 2 |
| Why it matters | the recorded replies that reach [bug_plugin_jdssc_rest_error_object_without_class_raises_key_error](#bug_plugin_jdssc_rest_error_object_without_class_raises_key_error) come from JovianDSS 2. jdssc logs in with Basic only, and the recordings of JovianDSS 2 use a token |
| Result | not run |

No run has tried to close these gaps yet.
[Testing step 9](#testing) would close the last one on the lab appliance.
The first two need recordings of the appliance under faults that no test has brought about.

### ID sources
[ID_sources](#id-sources)

**Table 5 — Names and IDs** · `tbl_id_sources`

| Names and IDs | Meaning | Source |
|---|---|---|
| `bug_`, `kisoofs_`, `gap_`, `rule_`, `impl_`, `aopt_`, `diff_`, `td_`, `tbl_`, question numbers | Findings, known issues out of scope, evidence gaps, requirements, work items, options, code segments, decisions, tables and questions | This document; no name comes from another record ([Imported names](#imported-names)) |
| F-16 | Review finding on the REST retries | [Review of commit 4e6281d](../issues/code-review-4e6281d.md#f-16-rest-failover-retry-window-cut-below-joviandss-vip-failover-time) |
| JovianDSS 1, JovianDSS 2 | The two appliance releases of the recordings, `jdss1/` and `jdss2/` there | [Recordings README](https://github.com/open-e/jdss-rest-api-spec/blob/d10f693da89b3f0f25790bd275859ecdf69acf2a/empirical/README.md?plain=1#L8-L9) |
| 0010 | Number shared with the JWT authentication design | [Decision 1](#1-td_adr_record_number_0010_shared_with_jwt_design) |

### Known issues out of scope
[Known_issues_out_of_scope](#known-issues-out-of-scope)

Each known issue is a fault that this document found and proposes not to address.
Each entry says why, and who takes it.

#### kisoofs_plugin_jdssc_list_volumes_turns_jdss_error_into_python_exception

##### Where

`list_volumes`, [driver.py:1930–1938](../../jdssc/jdssc/jovian_common/driver.py#L1930-L1938).

##### What happens

It passes `JDSSCommunicationFailure` on.
It logs any other jdssc error, and raises a plain `Exception` with the error's message.
Neither caller in `volumes.py` catches that `Exception`. [volumes.py:248](../../jdssc/jdssc/volumes.py#L248), [volumes.py:281–289](../../jdssc/jdssc/volumes.py#L281-L289)

##### Effect

A volume list that fails with a jdssc error ends in a traceback and status 1, past the handlers of the commands.

##### Evidence

Code reading.

##### Found by

Claude Opus 5.5 (`claude-opus-5-5`), on 2026-12-18, by code reading while it weighed risk 1 of stage 2.

##### Why out of scope

The fault is in the driver, and this document changes only the REST layer (priority 5, [Decision](#decision)).

##### Left to

Nobody yet: no record or issue takes it.

#### kisoofs_plugin_jdssc_rest_proxy_plain_text_401_exits_past_handlers

##### Where

`_send`, [rest_proxy.py:280–285](../../jdssc/jdssc/jovian_common/rest_proxy.py#L280-L285).

##### What happens

On a 401 reply whose body is the text `401 unauthorized`, it logs an authentication error and calls `exit(1)`.
Its comment asks for a dedicated exception.

##### Effect

jdssc ends with status 1, past every handler of the driver and the commands, as a Python error does, but on purpose.

##### Evidence

Code reading.
JovianDSS 1 answers every rejected login this way ([recording](https://github.com/open-e/jdss-rest-api-spec/blob/d10f693da89b3f0f25790bd275859ecdf69acf2a/empirical/hurl/project-status.md?plain=1#L447)).

##### Found by

The full code review of v1.0.0, dated 2026-07-28, found that this exit passes all cleanup of the driver ([D11](../issues/code-review-v1.0.0-full.md#d11-medium--transport-retry-semantics-resend-non-idempotent-requests)).
The review does not name who ran it, or which model.

##### Why out of scope

The exit is deliberate and logs a clear message.
It is not an error reply that jdssc misreads.

##### Left to

[Future work: 401 replies in plain text](#future-work-401-replies-in-plain-text).

#### kisoofs_plugin_jdssc_rest_proxy_os_error_reply_resent_every_round

##### Where

The catch-all of the request loop, [rest_proxy.py:197–201](../../jdssc/jdssc/jovian_common/rest_proxy.py#L197-L201).

##### What happens

The loop sends a request that got an OS error reply again, once per host in each of 17 rounds.
The sequence diagram of [bug_plugin_jdssc_rest_proxy_os_error_reply_ends_as_communication_failure](#bug_plugin_jdssc_rest_proxy_os_error_reply_ends_as_communication_failure) shows the path.

##### Effect

A create reaches the appliance again in each round, and the caller waits at least 51 seconds for the error.

##### Evidence

Code reading, and the run with a fake connection under [Measurements](#measurements).
Each call answered with `ScstAdminError` sent its request in every round.
The gap [gap_jdss_rest_os_error_reply_classes](#gap_jdss_rest_os_error_reply_classes) holds here too.

##### Found by

The full code review of v1.0.0, dated 2026-07-28, found the resends: 17 per host, 3 seconds apart ([D1](../issues/code-review-v1.0.0-full.md#d1-high--transport-retriesmasks-genuine-storage-errors)).
Its finding [D11](../issues/code-review-v1.0.0-full.md#d11-medium--transport-retry-semantics-resend-non-idempotent-requests) adds that a POST goes to each host again.
The review does not name who ran it, or which model.

##### Why out of scope

Ending the resends would fail an operation whose OS error passes on a later attempt, against priority 1.
[Decision 3](#3-td_plugin_jdssc_rest_os_error_reply_resends_kept) keeps them.

##### Left to

[Future work: resends of an OS error reply](#future-work-resends-of-an-os-error-reply).

##### Supersedes

`bug_plugin_jdssc_rest_proxy_os_error_reply_sent_again_as_communication_failure`, until 2026-12-18.
That bug also held the error that the caller sees, which [bug_plugin_jdssc_rest_proxy_os_error_reply_ends_as_communication_failure](#bug_plugin_jdssc_rest_proxy_os_error_reply_ends_as_communication_failure) now holds.

#### kisoofs_plugin_jdssc_rest_success_reply_without_expected_data_key_raises_key_error

##### Where

- `is_target_lun`, [rest.py:923](../../jdssc/jdssc/jovian_common/rest.py#L923)
- `get_snapshots`, [rest.py:1237](../../jdssc/jdssc/jovian_common/rest.py#L1237)
- `get_snapshots_page`, [rest.py:1433](../../jdssc/jdssc/jovian_common/rest.py#L1433)
- `get_volume_snapshots_page`, [rest.py:1479](../../jdssc/jdssc/jovian_common/rest.py#L1479)
- `get_nas_volume_snapshots_page`, [rest.py:1533](../../jdssc/jdssc/jovian_common/rest.py#L1533)
- `get_shares_page`, [rest.py:2121](../../jdssc/jdssc/jovian_common/rest.py#L2121)
- `get_targets_page`, [rest.py:2140](../../jdssc/jdssc/jovian_common/rest.py#L2140)

##### What happens

Each reads `entries` or `lun` of `data` without checking it, and raises `KeyError` when the key is missing.

##### Effect

A success reply of another shape ends in a Python error.

##### Evidence

Code reading, and a run with `"data": {}` ([Measurements](#measurements)).
No recording shows such a reply.

##### Found by

Claude Opus 5.5 (`claude-opus-5-5`), on 2026-12-17, in a scan that answered every REST call with code 200 and data without `entries` or `lun`.
The user asked for the scan.

##### Why out of scope

This document treats error replies, and these are success replies ([Options considered](#options-considered)).

##### Left to

[Future work: success replies without the expected data](#future-work-success-replies-without-the-expected-data).

##### Supersedes

`bug_plugin_jdssc_rest_success_reply_without_expected_data_key_raises_key_error`, a bug until 2026-12-18, when this document left success replies out of scope.

### Measurements
[Measurements](#measurements)

**Python errors among the 59 REST calls of `rest.py`, for each reply, at the current code and with a prototype of stages 1 and 2.**
Each call was sent through the real proxy with a fake connection, to one host in two rounds.

**Table 6 — Python errors among the REST calls, by reply** · `tbl_python_errors_by_reply`

| Reply | Current code | Prototype |
|---|---|---|
| 500, `"error": null` | 56 | 0 |
| 500, `"error": {}` | 4 | 0 |
| 500, `class` and `message`, no `errno` | 5 | 0 |
| 500, `message` and `url` only | 8 | 0 |
| 401, `message` and `url` only | 3 | 0 |
| 200, where the call expects 201 or 204 | 8 | 3 |
| 500, class `opene.tools.scstadmin.ScstAdminError` | 0. Each call sent the request in both rounds and raised `JDSSCommunicationFailure` | 0. Each call sent the request in both rounds and raised `JDSSOSException` |

Six complete error objects used classes and `errno` values that the recordings show.
For each of them, every call raised the same error with the prototype as with the current code.
With `"error": {}`, `extend_lun` and `extend_nas_volume` raised `JDSSRESTException` with the prototype, and a general error with the current code. [Risk 5](#risks)
Every other change was a Python error that became a jdssc error.
The 184 unit tests of jdssc passed with the prototype.

**An OS error that passes on a later attempt.**
The proxy was run alone, with replies of `ScstAdminError` first and 201 after.
The cases were one host with one such reply, and two hosts with one and with five.
In each case the current code and the prototype sent the request as often, and the create succeeded.
A prototype of [aopt_plugin_jdssc_rest_proxy_jdss_errors_passed_through_request_loop](#aopt_plugin_jdssc_rest_proxy_jdss_errors_passed_through_request_loop) raised `JDSSOSException` after the first send in each case.

### Terms
[Terms](#terms)

**Table 7 — Terms** · `tbl_terms`

| Term | Meaning |
|---|---|
| Error object | the `error` member of the JSON body of a reply. In the recordings it holds `class`, `errno`, `message` and `url`, or some of them |
| Failed reply | a reply with an HTTP code from 300 up |
| jdssc error | `JDSSException` or one of its subclasses |
| Python error | any other exception, such as `AttributeError`, `KeyError` or `TypeError` |
| REST call | a method of the REST client in `rest.py` that sends a request |
| Request loop | the loop of the proxy that sends a request to each host, in rounds, until one answers. [rest_proxy.py:151–234](../../jdssc/jdssc/jovian_common/rest_proxy.py#L151-L234) |
| OS error reply | a code-500 reply of class `opene.tools.scstadmin.ScstAdminError` or `exceptions.OSError` |
| Share comment fault | the fault of JovianDSS 2 in which a share comment with a newline breaks every later share request |

### What "compliant" means
[What_compliant_means](#what-compliant-means)

#### rule_plugin_jdssc_rest_every_error_reply_raises_jdss_exception

| | |
|---|---|
| Requirement | every reply with a code from 300 up makes the REST call raise `JDSSException` or a subclass of it, whatever its error object holds |
| Checked against | the runs through the proxy ([Measurements](#measurements)), and Testing steps 1 to 3 |

#### rule_plugin_jdssc_rest_recognised_error_reply_keeps_its_exception

| | |
|---|---|
| Requirement | a complete error object that a call recognises in the current code raises the same error after the change |
| Checked against | the run with six complete error objects ([Measurements](#measurements)), and Testing step 4 |

#### rule_plugin_jdssc_rest_proxy_resends_as_today

| | |
|---|---|
| Requirement | the proxy sends a request again in the same cases and as often as in the current code. When no attempt succeeds and the appliance answered with an OS error, the call raises `JDSSOSException` with the appliance's message |
| Checked against | the runs with an `ScstAdminError` reply and with an OS error that passes on a later attempt ([Measurements](#measurements)), and Testing steps 5, 6 and 10 |
