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
  - [Stage_1_replies_read_by_the_REST_calls](#stage-1-replies-read-by-the-rest-calls)
  - [Stage_2_errors_raised_after_the_resends](#stage-2-errors-raised-after-the-resends)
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
  - [Future_work_the_result_of_targets_delete_with_an_empty_target_left](#future-work-the-result-of-targets-delete-with-an-empty-target-left)
- [Advice](#advice)
- [Appendix](#appendix)
  - [Bugs](#bugs)
  - [Code_segments](#code-segments)
  - [Evidence](#evidence-7)
  - [Evidence_gaps](#evidence-gaps)
  - [ID_sources](#id-sources)
  - [Known_issues_out_of_scope](#known-issues-out-of-scope)
  - [Measurements](#measurements)
  - [Terms](#terms)
  - [What_compliant_means](#what-compliant-means)

## List of Tables
[List_of_Tables](#list-of-tables)

1. `tbl_reply_shapes` — **Reply shapes that the REST calls cannot read**
2. `tbl_success_codes_by_call` — **Success codes of eight calls: jdssc, the specification and the recordings**
3. `tbl_systems_affected` — **Affected systems**
4. `tbl_files_affected` — **Affected files**
5. `tbl_evidence_sources` — **Evidence sources**
6. `tbl_id_sources` — **Names and IDs**
7. `tbl_python_errors_by_reply` — **Python errors among the REST calls, by reply**
8. `tbl_terms` — **Terms**

## Metadata
[Metadata](#metadata)

Date: decision taken 2026-12-23; written down 2026-12-17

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
Some REST calls raise a Python error when the object or one of these fields is missing.
That error passes the handlers of the driver and the commands, which catch jdssc errors, and jdssc ends with a traceback and status 1.
The proxy mishandles two more kinds of reply.
It recognises an OS error of the appliance, but sends the request again and in the end reports a communication failure.
A reply whose body is not JSON ends the same way, and what it said is lost.
When a REST call must report a failure, its caller needs a jdssc error carrying the available appliance message.
Some calls already handle specific failure replies as normal results.

## Context
[Context](#context)

### How jdssc reads a reply
[How_jdssc_reads_a_reply](#how-jdssc-reads-a-reply)

**Each REST call of `rest.py` sends its request through the proxy and reads the reply that the proxy returns.**
The proxy returns the HTTP code, the `error` object of the body and its `data`. [rest_proxy.py:265–292](../../jdssc/jdssc/jovian_common/rest_proxy.py#L265-L292)
The error object is `None` when the body has none, and a reply with code 204 has no error field at all.
A body that is not JSON is sent up to five times to a host. [rest_proxy.py:252–263](../../jdssc/jdssc/jovian_common/rest_proxy.py#L252-L263)
Once every host and round is spent, it ends as a communication failure. [rest_proxy.py:192–195](../../jdssc/jdssc/jovian_common/rest_proxy.py#L192-L195), [rest_proxy.py:234](../../jdssc/jdssc/jovian_common/rest_proxy.py#L234)
A call compares the error object with the replies it recognises, such as a missing resource or a busy dataset.
A recognised failure can raise a specific jdssc error, return `False` from an existence check, or complete an idempotent delete when the volume is already absent. [rest.py:467–473](../../jdssc/jdssc/jovian_common/rest.py#L467-L473)
Calls that fall through to `_general_error` get a `JDSSException` when it can read the reply. [rest.py:115–130](../../jdssc/jdssc/jovian_common/rest.py#L115-L130)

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
    S -->|"hook raises JDSSOSException"| X["The loop: next host, send again"]
    S -->|"the body is not JSON"| X
    X --> L
    L -->|"every host and round spent"| CF["JDSSCommunicationFailure"]
    S --> R["_send returns code, error and data"]
    R --> F["The call reads fields of the error object"]
    F -->|"recognised normal result"| N["Return to caller"]
    F -->|"recognised error or general error"| J["jdssc error"]
    F -->|"a field is missing"| P["Python error: AttributeError, TypeError or KeyError"]
    J --> H["Handlers of the driver, the commands and the plugin"]
    P --> M["main of jdssc: traceback and status 1"]
```

### Replies the REST calls cannot read
[Replies_the_REST_calls_cannot_read](#replies-the-rest-calls-cannot-read)

**A call raises a Python error when the reply lacks a field that the call reads.**
`_general_error` reads the error object without checking that the reply has one. [rest.py:118–122](../../jdssc/jdssc/jovian_common/rest.py#L118-L122)
So every call that reaches it raises `AttributeError` for a failed reply without an error object.
Forty more lines test `'message' in resp['error']` or a similar condition, and those that no test of the error object guards raise `TypeError` for the same reply.
Five calls read `errno` and three read `class` without checking that the field exists.
A success code that a call does not expect takes the error path as well.
The specification documents one such code, for a target attach, and the recordings show none ([What the recordings show](#what-the-recordings-show)).
Table 1 lists the shapes, and [Measurements](#measurements) counts the calls for each.
The findings are under [Bugs](#bugs).

**Table 1 — Reply shapes that the REST calls cannot read** · `tbl_reply_shapes`

| Reply | Calls that raise a Python error | Recorded |
|---|---|---|
| A failure code without an error object | 57 of the 60 calls at code 500, with `AttributeError` or `TypeError`. [bug_plugin_jdssc_rest_failed_reply_without_error_object_raises_python_error](#bug_plugin_jdssc_rest_failed_reply_without_error_object_raises_python_error) | No. [gap_jdss_rest_failed_reply_without_error_object](#gap_jdss_rest_failed_reply_without_error_object) |
| Code 500, an error object without `errno` | `modify_property_lun`, `create_snapshot`, `create_volume_from_snapshot`, `delete_snapshot` and `get_snapshot_rollback`, with `KeyError`, and `make_readonly_lun` through `modify_property_lun`. [bug_plugin_jdssc_rest_error_object_without_errno_raises_key_error](#bug_plugin_jdssc_rest_error_object_without_errno_raises_key_error) | Yes, on these requests only for input that jdssc does not send |
| A code other than 404, an error object without `class` | `delete_target`, `delete_nas_volume` and `get_share`, with `KeyError`. [bug_plugin_jdssc_rest_error_object_without_class_raises_key_error](#bug_plugin_jdssc_rest_error_object_without_class_raises_key_error) | Yes, on JovianDSS 2 |

**A success reply without the data that a call expects raises a Python error as well.**
Seven calls read a key of `data` without checking it. [kisoofs_plugin_jdssc_rest_success_reply_without_expected_data_key_raises_key_error](#kisoofs_plugin_jdssc_rest_success_reply_without_expected_data_key_raises_key_error)
Such a reply is not an error reply.
The recordings show one, the target list, for a call that nothing uses.

### The OS error hook
[The_OS_error_hook](#the-os-error-hook)

**The proxy recognises two error classes of the appliance as an OS error, but that error never reaches a caller.**
A response hook raises `JDSSOSException` for a code-500 reply of class `opene.tools.scstadmin.ScstAdminError` or `exceptions.OSError`. [rest_proxy.py:126](../../jdssc/jdssc/jovian_common/rest_proxy.py#L126), [rest_proxy.py:294–322](../../jdssc/jdssc/jovian_common/rest_proxy.py#L294-L322)
The hook runs inside the send, within the request loop.
The loop takes any exception there as a failed send, moves to the next host and sends the request again. [rest_proxy.py:197–201](../../jdssc/jdssc/jovian_common/rest_proxy.py#L197-L201)
Once every host and round is spent, it raises `JDSSCommunicationFailure`. [rest_proxy.py:234](../../jdssc/jdssc/jovian_common/rest_proxy.py#L234)
By default that is 17 rounds over every host, with 3 seconds after each round. [rest_proxy.py:44–45](../../jdssc/jdssc/jovian_common/rest_proxy.py#L44-L45)
A create request reaches the appliance again in each of them.
The plugin limits the timeout of one jdssc call to 117 seconds, and stops the process one second after it. [Common.pm:1462–1463](../../OpenEJovianDSS/Common.pm#L1462-L1463), [Common.pm:1481](../../OpenEJovianDSS/Common.pm#L1481)
So the resends normally run their course, and an OS error that passes on a later attempt does not reach the plugin.
The hook reads `errno` without checking it, so an OS error without `errno` raises `KeyError` there, and the loop treats it the same way.
It also tests `"class" in error` without checking that `error` is an object, so a 500 whose `error` is a number raises `TypeError` there, and the loop goes on with the next host in the same way. [rest_proxy.py:310–311](../../jdssc/jdssc/jovian_common/rest_proxy.py#L310-L311)
No recording holds an `error` that is neither an object nor null.
Nothing in jdssc catches `JDSSOSException` by name.
No recording shows either class. [gap_jdss_rest_os_error_reply_classes](#gap_jdss_rest_os_error_reply_classes)

### What the recordings show
[What_the_recordings_show](#what-the-recordings-show)

**Every failed reply in the recordings that has a JSON body carries an error object, but many lack `errno` or `class`.**
The recordings cover JovianDSS 1, which takes Basic login, and JovianDSS 2, which takes a token. [Recordings README](https://github.com/open-e/jdss-rest-api-spec/blob/d10f693da89b3f0f25790bd275859ecdf69acf2a/empirical/README.md?plain=1#L8-L9)
The failed replies without an error object have a body that is not JSON, recorded for names with an encoded slash.
jdssc ends such a reply as a communication failure. [bug_plugin_jdssc_rest_proxy_reply_not_json_ends_as_communication_failure](#bug_plugin_jdssc_rest_proxy_reply_not_json_ends_as_communication_failure)
A snapshot delete under the path of a dataset answered code 500 with class `opene.storage.zfs.zfs.ZfsOeError` and no `errno`. [Snapshot delete recording](https://github.com/open-e/jdss-rest-api-spec/blob/d10f693da89b3f0f25790bd275859ecdf69acf2a/empirical/jdss1/v4/d/pools/+poolname+/volumes/+volumename+/snapshots/+snapshotname+/DELETE-doc#L163-L188)
Replies of class `builtins.UnicodeDecodeError` to the same request had no `errno` either. [Error fields of the snapshot delete](https://github.com/open-e/jdss-rest-api-spec/blob/d10f693da89b3f0f25790bd275859ecdf69acf2a/empirical/jdss1/v4/d/pools/+poolname+/volumes/+volumename+/snapshots/+snapshotname+/DELETE-doc#L48-L58)
On JovianDSS 2, every 401 reply is JSON with only `message` and `url`. [Differences between the releases](https://github.com/open-e/jdss-rest-api-spec/blob/d10f693da89b3f0f25790bd275859ecdf69acf2a/empirical/hurl/project-status.md?plain=1#L447)
JovianDSS 1 answers a 401 in plain text, and the proxy then calls `exit(1)` itself. [kisoofs_plugin_jdssc_rest_proxy_plain_text_401_exits_past_handlers](#kisoofs_plugin_jdssc_rest_proxy_plain_text_401_exits_past_handlers)

**On JovianDSS 2, one share comment with a newline breaks every later share request.**
After the appliance accepted such a comment, every share request tried answered 500, and so did every delete of a NAS volume, snapshot or clone. [Share comment fault report](https://github.com/open-e/jdss-rest-api-spec/blob/d10f693da89b3f0f25790bd275859ecdf69acf2a/bug-reports/report-share-comment-newline.md?plain=1#L18-L27)
A restart did not clear the fault.
The recordings hold 2487 such replies to a share read, none with `class` or `errno`. [Share read recording](https://github.com/open-e/jdss-rest-api-spec/blob/d10f693da89b3f0f25790bd275859ecdf69acf2a/empirical/jdss2/v4/d/shares/+sharename+/GET-doc#L39-L46)
JovianDSS 1 showed the same fault, but its replies carry the class `builtins.ValueError`, which jdssc reads as a general error. [JovianDSS 1 fault report](https://github.com/open-e/jdss-rest-api-spec/blob/d10f693da89b3f0f25790bd275859ecdf69acf2a/bug-reports/report-share-comment-newline-jdss1.md?plain=1#L18-L24)

**The appliance answers with the success codes that jdssc expects.**
Eight calls take 201 or 204 as their one success code, such as 201 for a target create, and the recordings show each request answered with that code. [Target create recording](https://github.com/open-e/jdss-rest-api-spec/blob/d10f693da89b3f0f25790bd275859ecdf69acf2a/empirical/jdss1/v4/d/pools/+poolname+/san/iscsi/targets/POST-doc#L3-L5)
Seven calls, such as a snapshot create, take 200, 201 or 204 and read the error object in the same test.
Their requests got 200 or 201, never 204. [Snapshot create recording](https://github.com/open-e/jdss-rest-api-spec/blob/d10f693da89b3f0f25790bd275859ecdf69acf2a/empirical/jdss1/v4/d/pools/+poolname+/volumes/+volumename+/snapshots/POST-doc#L3-L4)
The recordings show code 204 for deletes only, and every delete call takes it.
The specification documents the same codes, with one exception.
For a target attach it documents 200 and no data, and both releases sent 201 with the LUN. [Target attach recording](https://github.com/open-e/jdss-rest-api-spec/blob/d10f693da89b3f0f25790bd275859ecdf69acf2a/empirical/jdss1/v4/d/pools/+poolname+/san/iscsi/targets/+targetname+/luns/POST-doc#L3-L9)
jdssc expects 201 there.
Table 2 lists the codes of the eight calls, under [impl_plugin_jdssc_rest_unexpected_success_code_reported_as_jdssc_error](#impl_plugin_jdssc_rest_unexpected_success_code_reported_as_jdssc_error).
The driver uses the LUN of the reply where there is one, and reads it from the appliance otherwise. [driver.py:1646–1650](../../jdssc/jdssc/jovian_common/driver.py#L1646-L1650)

**jdssc logs in with Basic only, and no one has run it against JovianDSS 2.** [gap_lab_jdssc_against_jovian_dss_2](#gap_lab_jdssc_against_jovian_dss_2)
The JWT authentication design keeps Basic login for JovianDSS 1 and brings token login for JovianDSS 2. [JWT authentication design](https://github.com/open-e/JovianDSS-Proxmox/blob/adefebdc941053df84ff0ce25347cb6adaca8b95/docs/design/0010-jwt-rest-authentication-design.md)

### Key observations
[Key_observations](#key-observations)

1. **Missing fields cause Python errors in the calls in Table 1.**
   A field of the wrong type can also raise a Python error. [Decision 19](#19-td_plugin_jdssc_rest_error_message_of_wrong_type_left_as_it_is)
2. **The recordings show incomplete error objects.**
   The incomplete ones come from inputs that jdssc does not send, or from JovianDSS 2.
3. **One place sees every reply before a call reads it.**
   The proxy's `_send` builds the reply that all 60 calls read.
4. **The OS error hook has never delivered its error.**
   The resend comes from the catch-all of the loop, not from a choice.
5. **The appliance sends the success codes that jdssc expects.**
   The specification differs once: for a target attach it documents 200, where the appliance sends 201.
6. **Resending an OS error reply is behaviour that works today.**
   An operation whose OS error passes on a later attempt succeeds, and its caller never sees the error.
7. **A reply that is not JSON never reaches a caller either.**
   The loop drops it, and reports that no host responded.

## Priorities
[Priorities](#priorities)

The project values that weigh on this document, in the order they weigh here.
The user put priority 1 first in [decision 4](#4-td_plugin_jdssc_rest_error_handling_priorities_no_regression_first).

1. **No regression and no new bug.**
   What works today keeps working, and the change brings no failure of its own.
2. **Every error reply ends in a jdssc error that names the request, the code and what the appliance said.**
   This goal applies where the REST call reports failure.
   Existence checks and idempotent deletes keep their recognised normal results.
3. **A reply that jdssc recognises today keeps the error it raises today.**
   The handlers and the plugin's text matches depend on these errors.
4. **jdssc's own programming errors stay visible as such.**
   A fault in jdssc must not look like an error of the appliance.
5. **The change is small, stays in the REST layer, and can be checked against the recordings.**

## Options considered
[Options_considered](#options-considered)

The problem has two parts that are decided apart, and each has a group of options below.
The reply that is not JSON was decided as question 9, and [aopt_plugin_jdssc_rest_proxy_os_error_raised_after_resends](#aopt_plugin_jdssc_rest_proxy_os_error_raised_after_resends) holds its handling ([decision 9](#9-td_plugin_jdssc_rest_proxy_reply_not_json_kept_like_os_error)).
The success codes stay as they are, but for a target attach, since the appliance sends those that jdssc expects ([decision 2](#2-td_plugin_jdssc_rest_success_code_kept_where_spec_and_appliance_agree)).
A success reply without its data is left to [a later record](#future-work-success-replies-without-the-expected-data).
A 401 reply in plain text, which ends jdssc on purpose, is left to [a later record](#future-work-401-replies-in-plain-text) as well.

### Group 1: reading an incomplete error object
[Group_1_reading_an_incomplete_error_object](#group-1-reading-an-incomplete-error-object)

Each option of this group decides where an incomplete error object becomes readable.

#### aopt_plugin_jdssc_rest_error_object_completed_in_proxy

**Complete the error object in the proxy, before any call reads it.**
For a failed reply, `_send` gives the error object every field that the calls read, with an empty value where the reply has none.
`_general_error` accepts a reply without an error object.
The 60 calls keep their code.
The option changes `rest_proxy.py` and one function of `rest.py`.
Its diff, [diff_plugin_jdssc_rest_error_object_completed_in_proxy](#diff_plugin_jdssc_rest_error_object_completed_in_proxy), shows the core of the change.

Advantages: one place covers every call of today and every call added later (priorities 2, 5).
A complete error object passes unchanged, so every recognised reply keeps its error (priorities 1, 3).
Disadvantages: a completed empty error object passes the test `if resp["error"]:`, which `{}` fails.
So `extend_lun` and `extend_nas_volume` would raise `JDSSRESTException` for `{}`, in place of a general error (priority 1). [Measurements](#measurements)
The calls still read the fields without checking, and rely on the proxy for them.
A unit test that hands a call a reply directly does not get the completed object.
A call that reads a fourth field would raise a Python error again (priority 2).

#### aopt_plugin_jdssc_rest_error_fields_read_with_defaults_in_each_call

**Read each field with a default at every place where a call reads it.**
A helper of `rest.py` returns a field of the error object, or a default where the reply lacks the field or holds null.
Every place that reads a field uses it.
The option changes `rest.py` only.
Its diff, [diff_plugin_jdssc_rest_error_fields_read_with_defaults_in_each_call](#diff_plugin_jdssc_rest_error_fields_read_with_defaults_in_each_call), shows the core of the change.

Advantages: each call is safe on its own, also under a unit test that hands it a reply (priority 2).
A reply that a call reads today without a Python error takes the same path, so every recognised reply keeps its error (priorities 1, 3).
Disadvantages: the change touches 108 lines in 33 calls, and `_general_error`, and each edit can bring a new bug (priorities 1, 5).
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

**Keep the resends of an OS error reply, and raise the OS error once every round is spent, where the last attempt met it.**
The request loop notes the OS error that the hook raises as the error of that attempt, and moves to the next host as it does today.
If the last attempt of the last round ends with an OS error, the loop raises that error in place of `JDSSCommunicationFailure`. [Decision 14](#14-td_plugin_jdssc_rest_proxy_error_of_last_attempt_raised)
If a later host returns an ordinary HTTP error reply, the REST call handles that reply.
The loop notes a decode error that reaches it in the same way. [Decision 9](#9-td_plugin_jdssc_rest_proxy_reply_not_json_kept_like_os_error)
If the last attempt ends with one, the loop raises an error that quotes the start of the body.
The hook reads the fields of its error object with defaults.
The option changes the request loop and the hook, and adds an exception class.
Its diff, [diff_plugin_jdssc_rest_proxy_os_error_raised_after_resends_loop](#diff_plugin_jdssc_rest_proxy_os_error_raised_after_resends_loop), shows the core of the change.

Advantages: a request that succeeds on a later attempt after an OS error still succeeds (priority 1).
The caller gets the appliance's message, or the start of a body that is not JSON, in place of a communication failure, where the last attempt met it (priority 2).
Disadvantages: a create still reaches the appliance once per host in each round, and the caller waits at least 51 seconds for the error.
An OS error or a reply that is not JSON from an earlier attempt is lost when the last attempt ends in another failure, such as a refused connection ([decision 14](#14-td_plugin_jdssc_rest_proxy_error_of_last_attempt_raised)).
The loop gets a few more lines than with a plain pass-through (priority 5).

#### aopt_plugin_jdssc_rest_proxy_jdss_errors_passed_through_request_loop

**Let a jdssc error leave the request loop at once.**
The loop raises a `JDSSException` again before its catch-all, so the OS error of the hook reaches the call.
Its hook reads each field of the error object with a default.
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

**Read each field of the error object with a default, at every place where a REST call reads it, [aopt_plugin_jdssc_rest_error_fields_read_with_defaults_in_each_call](#aopt_plugin_jdssc_rest_error_fields_read_with_defaults_in_each_call).
Keep resending requests after an OS error or a decode error, as in [aopt_plugin_jdssc_rest_proxy_os_error_raised_after_resends](#aopt_plugin_jdssc_rest_proxy_os_error_raised_after_resends).
On retry exhaustion, the proxy raises the error of the last attempt of the last round: an OS error, an error that quotes the start of a body that is not JSON, or a communication failure ([decision 14](#14-td_plugin_jdssc_rest_proxy_error_of_last_attempt_raised)).
The change stays in `rest.py`, in the request loop and the hook of `rest_proxy.py`, and in one new exception class.
The proxy must preserve the current retry behavior.
`attach_target_vol` takes code 200 as a success as well as 201, since the specification documents 200.
A success reply without its data is left to a later record.**

Rationale: a reply that a call reads today takes the same path, so recognised replies keep their errors (priorities 1, 3).
Keeping failover lets an operation succeed when a later host can answer (priority 1).
The hook of stage 2 keeps the two tests of the current code for that reason, and the target cleanup is left to ADR 0011. [Decision 20](#20-td_plugin_jdssc_zombie_cleanup_failed_volume_check_left_to_adr_0011)
The defaults let the REST calls report failures with missing fields through their existing jdssc errors, including when a unit test supplies the reply directly (priority 2).
Unlike a conversion of every Python error, the defaults leave jdssc's own faults visible as Python errors (priority 4).
The price: 108 edited lines in 33 calls, each of which could bring a bug of its own (priorities 1, 5). [Risk 6](#risks)
A call added later can read a field directly again, and nothing in the code stops it (priority 2). [Risk 3](#risks)
When the last attempt of the last round ends with an OS error or a reply that is not JSON, callers that handle communication failures see another error (priority 1). [Risk 1](#risks)
An OS error reply still ends as a communication failure where the last attempt goes to a host that refuses the connection. [Decision 14](#14-td_plugin_jdssc_rest_proxy_error_of_last_attempt_raised)
Keeping the resends keeps their cost: with the default settings, a request that exhausts its 17 rounds waits 51 seconds and can repeat a create on every host.
Taking 200 for a target attach keeps attaches working on a release that follows its specification and answers with a JSON body (priority 1).
An empty HTTP 200 on attach triggers a retry whose outcome depends on the next reply. [Decision 15](#15-td_plugin_jdssc_rest_target_attach_empty_200_reply_not_accepted)
A driver handler can continue after a reply that stops jdssc today, including a rejected final target DELETE. [Decision 13](#13-td_plugin_jdssc_driver_handlers_after_jdssc_error_left_as_they_are) · [Decision 21](#21-td_plugin_jdssc_targets_delete_result_after_rejected_target_delete_left_to_adr_0011) · [Risk 2](#risks)
An OS error or a reply that is not JSON is lost when a later attempt ends in another failure. [Decision 14](#14-td_plugin_jdssc_rest_proxy_error_of_last_attempt_raised)
A reader who wants one change in the proxy for every call would choose [aopt_plugin_jdssc_rest_error_object_completed_in_proxy](#aopt_plugin_jdssc_rest_error_object_completed_in_proxy), at the cost of a changed error in the two extend calls.
A reader who puts a fast, single attempt above priority 1 would choose [aopt_plugin_jdssc_rest_proxy_jdss_errors_passed_through_request_loop](#aopt_plugin_jdssc_rest_proxy_jdss_errors_passed_through_request_loop).

[Decision 1](#1-td_adr_record_number_0010_shared_with_jwt_design) gives this document the number 0010, which it shares with the JWT authentication design.
[Decision 3](#3-td_plugin_jdssc_rest_os_error_reply_resends_kept) keeps the resends, and [decision 4](#4-td_plugin_jdssc_rest_error_handling_priorities_no_regression_first) puts priority 1 first.
[Decision 8](#8-td_plugin_jdssc_rest_error_fields_defaulted_in_each_call) adopts the option of Group 1, and [decision 9](#9-td_plugin_jdssc_rest_proxy_reply_not_json_kept_like_os_error) treats a reply that is not JSON as an OS error is treated.
[Decision 14](#14-td_plugin_jdssc_rest_proxy_error_of_last_attempt_raised) lets the last attempt of the last round decide the error that the proxy raises after the resends.
[Decision 2](#2-td_plugin_jdssc_rest_success_code_kept_where_spec_and_appliance_agree) keeps the success codes and adds 200 for a target attach, and [decision 10](#10-td_plugin_jdssc_rest_no_content_reply_left_as_it_is) leaves a 204 reply as it is, but for the text of the general error in `create_lun` and `create_share`.
[Decision 12](#12-td_plugin_jdssc_rest_failed_reply_without_error_object_is_a_bug) takes the crash on a failed reply without an error object as a bug of jdssc, though no recording shows the reply.
[Decision 13](#13-td_plugin_jdssc_driver_handlers_after_jdssc_error_left_as_they_are) leaves the handlers of the driver as they are, [decision 15](#15-td_plugin_jdssc_rest_target_attach_empty_200_reply_not_accepted) takes only a JSON reply for a target attach, and [decision 19](#19-td_plugin_jdssc_rest_error_message_of_wrong_type_left_as_it_is) leaves a message of the wrong type as it is.

## Tactical concerns
[Tactical_concerns](#tactical-concerns)

### Open questions
[Open_questions](#open-questions)

No question is open.
Questions 12 to 21 are decided, and stand under [Tactical decisions](#tactical-decisions).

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

#### 2 `td_plugin_jdssc_rest_success_code_kept_where_spec_and_appliance_agree`

**Question**

Should a call that expects one success code accept another one?

**Choices**

- Accept any code from 200 to 299 in the eight calls that take 201 or 204 only: a reply whose meaning changed would pass unnoticed.
- Raise a jdssc error that names the code: an operation that succeeded is reported as failed.
- Keep the code that the specification and the appliance agree on, and accept the documented code where they differ.

**Decision**

The third choice.
Each REST call keeps the success code that the specification documents and the appliance sends.
`attach_target_vol` takes 200, which the specification documents, as well as 201, which the appliance sends.
In the eight calls of Table 2, any other success code ends in a jdssc error once stage 1 is in, except 204, which [decision 10](#10-td_plugin_jdssc_rest_no_content_reply_left_as_it_is) leaves as it is.
Any other success code is work of stage 1, [impl_plugin_jdssc_rest_unexpected_success_code_reported_as_jdssc_error](#impl_plugin_jdssc_rest_unexpected_success_code_reported_as_jdssc_error), and no longer a finding under Bugs.
That item gives the name of the finding under Supersedes, a form that the spec takes with this document: [ADR.spec.md](./ADR.spec.md#impl_).

**Original decision**

The agent compared the success codes of the eight calls with the recordings, and the user answered:

> wait, I'm not sure what is the bug is
> looks like things are in accordance with specification except for attack_target_vol

The agent proposed to remove the entry from Bugs, to close questions 2 and 10 with no change, and to record the codes.
The user answered:

> I like your propositions with 1 addition
> it is good that you have checked and found difference between code and specification
> in this case please change code to treat both 200 and 201 as success(attach_target_volume)

The agent asked whether to keep the name of the entry in the record.
The user answered:

> you can leave bug record present, but also add rescription and logic behind not taking it as a bug
> providing table with code and other referencies

The agent kept the case under Bugs, with the reasons why it is not a bug.
The user answered:

> make it impl_
> and add to some stage before testing and when thigs are covered

**Decided by**

The user.

**References**

[What the recordings show](#what-the-recordings-show), [impl_plugin_jdssc_rest_target_attach_codes_200_and_201_accepted](#impl_plugin_jdssc_rest_target_attach_codes_200_and_201_accepted), [impl_plugin_jdssc_rest_unexpected_success_code_reported_as_jdssc_error](#impl_plugin_jdssc_rest_unexpected_success_code_reported_as_jdssc_error), [diff_plugin_jdssc_rest_target_attach_codes_200_and_201_accepted](#diff_plugin_jdssc_rest_target_attach_codes_200_and_201_accepted)

#### 3 `td_plugin_jdssc_rest_os_error_reply_resends_kept`

**Question**

Should the proxy send a request again after an OS error reply?

**Choices**

- Raise the OS error at once, and end the resends.
- Keep the resends, and raise the OS error once every round is spent.
- Leave the handling of an OS error reply as it is today.

**Decision**

Keep resending after an OS error so a later successful reply can complete the operation.
If the proxy exhausts the retry loop, the caller gets the OS error in place of a communication failure, where the last attempt of the last round met it ([decision 14](#14-td_plugin_jdssc_rest_proxy_error_of_last_attempt_raised)).

**Original decision**

The user chose this answer from the agent's list:

> Keep resend, better error (Recommended)
> Keep today's resends unchanged; once the rounds are spent, raise JDSSOSException with the appliance's message instead of a communication failure. No operation that succeeds today would fail. Adds a new option to the ADR and changes the decision; a few more lines in the request loop.

**Decided by**

The user.

**References**

[aopt_plugin_jdssc_rest_proxy_os_error_raised_after_resends](#aopt_plugin_jdssc_rest_proxy_os_error_raised_after_resends), [Stage 2](#stage-2-errors-raised-after-the-resends), [Measurements](#measurements)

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
A known issue holds its fault, and a Future work subsection links it where a later record takes it.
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

#### 8 `td_plugin_jdssc_rest_error_fields_defaulted_in_each_call`

**Question**

Which option of Group 1 should the document adopt?

**Choices**

- [aopt_plugin_jdssc_rest_error_object_completed_in_proxy](#aopt_plugin_jdssc_rest_error_object_completed_in_proxy): complete the error object in the proxy.
- [aopt_plugin_jdssc_rest_error_fields_read_with_defaults_in_each_call](#aopt_plugin_jdssc_rest_error_fields_read_with_defaults_in_each_call): read each field with a default where a call reads it.
- [aopt_plugin_jdssc_rest_python_errors_converted_at_call_boundary](#aopt_plugin_jdssc_rest_python_errors_converted_at_call_boundary): convert any Python error at the boundary of the REST client.

**Decision**

Read each field with a default where a call reads it.
Stage 1 changes `rest.py` only, and no reply that a call reads today changes its path.

**Original decision**

Until this answer, this document proposed the completion in the proxy.

> lets get back to options of adr 0010
> for first I will pick aopt_plugin_jdssc_rest_error_fields_read_with_defaults_in_each_call
> please provide entire list of edits

The agent gave the list of edits and ran every REST call of the edited code through the proxy.
The user answered:

> yes, update adr 0010

**Decided by**

The user.

**References**

[Group 1](#group-1-reading-an-incomplete-error-object), [Decision](#decision), [Stage 1](#stage-1-replies-read-by-the-rest-calls), [diff_plugin_jdssc_rest_error_field_reads_given_defaults](#diff_plugin_jdssc_rest_error_field_reads_given_defaults)

#### 9 `td_plugin_jdssc_rest_proxy_reply_not_json_kept_like_os_error`

**Question**

Should the proxy keep the error of a reply that is not JSON, as it keeps an OS error, and raise it after the resends?

**Choices**

- Leave it as today: the reply ends as a communication failure.
- Keep it as the OS error is kept, and raise an error that quotes the body.

**Decision**

Raise `JDSSResponseDecodeException` with the request and the start of the body when the loop exhausts retries.
[Decision 14](#14-td_plugin_jdssc_rest_proxy_error_of_last_attempt_raised) lets the last attempt of the last round decide which error the loop raises, in place of the order first chosen here, which put an OS error first.
The resends stay as they are.

**Original decision**

> for second aopt_plugin_jdssc_rest_proxy_os_error_raised_after_resends
> also I think that same error recording should be done for Decode Error

The agent chose a new exception class, the OS error first where both came, and the first 200 characters of the body for the message.
It reported these choices, and the user answered:

> yes, update adr 0010

**Decided by**

The user.

**References**

[bug_plugin_jdssc_rest_proxy_reply_not_json_ends_as_communication_failure](#bug_plugin_jdssc_rest_proxy_reply_not_json_ends_as_communication_failure), [impl_plugin_jdssc_rest_proxy_reply_not_json_raised_after_resends](#impl_plugin_jdssc_rest_proxy_reply_not_json_raised_after_resends), [Risk 1](#risks)

#### 10 `td_plugin_jdssc_rest_no_content_reply_left_as_it_is`

**Question**

Should `_send` give a reply with code 204 an `error` field of `None`?

**Choices**

- Add the line to stage 1: the Python errors of 44 calls on a 204 reply become returns or jdssc errors.
- Leave it: no request of these calls is documented or recorded with code 204.

**Decision**

Leave it.
Seven of the 44 calls list 204 among their success codes, but the specification documents 200 or 201 for their requests, and the appliance sends that code.
The other 37 calls do not take 204.
This document lists no finding for a 204 reply, since no request of these calls is recorded with that code.

**Original decision**

The agent proposed to close the question with no change, together with question 2.
The user accepted the proposal with the answer quoted under [decision 2](#2-td_plugin_jdssc_rest_success_code_kept_where_spec_and_appliance_agree).
Commit 002a989 had listed a finding for a 204 reply under Bugs, which the proposal dropped.
The agent asked whether to restore it.
The user answered:

> regarding 204 -- if there are no recorded case do not add it as a bug to pve-testing

**Decided by**

The user.

**References**

[What the recordings show](#what-the-recordings-show), [Measurements](#measurements)

#### 11 `td_adr_code_segments_named_diff_after_what_they_show`

**Question**

How should a record show the code of each option, so that a reader can compare the options and refer to each piece of code?

**Choices**

- Keep the code of the options together under Code segments, without headings.
- Give each piece of code a heading and a name of its own, of a new kind `diff_`.

**Decision**

Each option gets a diff of the core of its change, with ten lines of context above and below.
Each diff has a `diff_` name as a `####` heading under Code segments, and its option or item links it.
The name is the name of what the diff shows, with `diff` for the kind.
Where one entry has more than one diff, the names add context words at the end.
The spec takes the kind: [ADR.spec.md](./ADR.spec.md#diff_).

**Original decision**

> can you please add acode segments for each option
> I would like them in a diff format
> not big, covering core changes + 10 lines above and below

The agent added the diffs as one block, and the user answered:

> this is good that you have added code segments, but  the problem is that they are all togather, unseparated by markdown headings and not referecable

The agent gave each diff a plain heading, and the user asked:

> do we have diff_ prefix in adr?

The agent answered that the spec had no such kind, and described one.
The user answered:

> yes, add diff_ kind and switch the segments
> I see it as 'Diff of aopt_plugin_jdssc_rest_error_object_completed_in_proxy' can be referenced as diff_plugin_jdssc_rest_error_object_completed_in_proxy
> if single aopt have multiple diffs, expand original aopt with some context words

**Decided by**

The user.

**References**

[Options considered](#options-considered), [Code segments](#code-segments)

#### 12 `td_plugin_jdssc_rest_failed_reply_without_error_object_is_a_bug`

**Question**

jdssc crashes on a failed reply without an error object, but no appliance was seen to send one: is that a bug of jdssc?

**Choices**

- It is a bug: jdssc must not crash on such a reply, and a code reading is evidence enough.
- It is no bug, as with a success code that no specification or recording gives: the case becomes work that stage 1 covers.

**Decision**

It is a bug, and jdssc must not crash on such a reply.
[bug_plugin_jdssc_rest_failed_reply_without_error_object_raises_python_error](#bug_plugin_jdssc_rest_failed_reply_without_error_object_raises_python_error) stays under Bugs, and stage 1 closes it.
Its evidence stays a code reading and a simulated reply, since no recording shows the reply. [gap_jdss_rest_failed_reply_without_error_object](#gap_jdss_rest_failed_reply_without_error_object)
The OS error reply needs no question, though no recording shows it either: the code already expects it, since the hook names both of its classes. [rest_proxy.py:310–322](../../jdssc/jdssc/jovian_common/rest_proxy.py#L310-L322)
[bug_plugin_jdssc_rest_proxy_os_error_reply_ends_as_communication_failure](#bug_plugin_jdssc_rest_proxy_os_error_reply_ends_as_communication_failure) stays a bug for that reason.
[Decision 2](#2-td_plugin_jdssc_rest_success_code_kept_where_spec_and_appliance_agree) and [decision 10](#10-td_plugin_jdssc_rest_no_content_reply_left_as_it_is) stay as they are for a success code that no specification or recording gives.
This decision settles these two replies, and gives no rule for a reply that a later finding makes by hand.

**Original decision**

The consistency review found that the test of [decision 10](#10-td_plugin_jdssc_rest_no_content_reply_left_as_it_is) had decided two cases, and that four findings would not pass it. [C-14](../issues/code-review-adr-0010-and-adr-spec-consistency.md#c-14-the-test-for-a-bug-decided-two-cases-and-four-findings-would-not-pass-it)
The question first covered the failed reply without an error object and the OS error reply together, under this title:

> Does a fault need a documented or a recorded reply to be a bug of this document?

On 2026-12-23 the user found that title unclear, and named the sources that make a reply count:

> success tests should verity that plugin handles valed return codes(one defined by rest api spec and official spec + old ones that already present in a code base)
>
> other codes should be considered as error one
>
> if some code late to be found that is returned by joviandss, it should first be added to rest api spec

The agent proposed to split the two cases.
Case 1 was the failed reply without an error object, the only one to ask about.
Case 2 was the OS error reply, to be stated as a bug without a question, since the code base already holds it.
The user answered:

> yes, narrow question 12 to case 1 and mark that this is a bug and jdssc should not crash on it

And of the OS error reply:

> \+ create a but instance for case 2 if it does not exist already

The bug of the OS error reply existed already, so none was created.

**Decided by**

The user.

**References**

[Bugs](#bugs), [What the recordings show](#what-the-recordings-show), [gap_jdss_rest_os_error_reply_classes](#gap_jdss_rest_os_error_reply_classes), review finding [C-14](../issues/code-review-adr-0010-and-adr-spec-consistency.md#c-14-the-test-for-a-bug-decided-two-cases-and-four-findings-would-not-pass-it)

#### 13 `td_plugin_jdssc_driver_handlers_after_jdssc_error_left_as_they_are`

**Question**

Which driver operations should stop when an appliance failure has no error object?

**Choices**

- Stop on the reply, by a change in the handler: stage 1 then reaches into the driver, and needs tests of the caller's result and of what is left on the appliance.
- Accept what the handler does, and list it in risk 2: a target may be deleted, or success reported after a failure, for a reply that stops jdssc today.
- Record it as a known issue out of scope: the fault stays, for this reply as for the replies that reach the handler today.
- Defer a driver fix to a named issue, and document which outcome callers can see in the meantime.

**Decision**

None of them stops through this document: stage 1 changes no handler of the driver.
[kisoofs_plugin_jdssc_driver_handlers_go_on_after_jdssc_error](#kisoofs_plugin_jdssc_driver_handlers_go_on_after_jdssc_error) holds the fault, and [risk 2](#risks) holds what stage 1 adds to it.
Today a failed reply without an error object raises a Python error, and jdssc stops before a handler of the driver acts on it.
With stage 1 the same reply raises a jdssc error, and the handler goes on.
The four handlers in the known issue can already take these recovery paths on a failed reply carrying a complete error object.
The final DELETE of an empty target exposes a separate change in CLI exit status for a 401 error object without `class`. [Decision 21](#21-td_plugin_jdssc_targets_delete_result_after_rejected_target_delete_left_to_adr_0011)
No recording shows the reply ([gap_jdss_rest_failed_reply_without_error_object](#gap_jdss_rest_failed_reply_without_error_object)), and a change in a handler takes stage 1 out of the REST layer (priority 5).
The price is that of risk 2: for a reply that stops jdssc today, a target could be deleted, or success reported after a failure.
The fourth choice comes to the same as the third: the review of the error handling of jdssc is the issue file that holds the handlers. [Handlers that take a jdssc error for success](../issues/code-review-jdssc-error-handling-and-adr-0010.md#1-handlers-that-take-a-jdssc-error-for-success)

**Original decision**

The agent reviewed the open questions on 2026-12-23, and reported that this one follows from priority 5 and from what the handlers do today. [Review of inconsistencies and open questions](../issues/code-review-adr-0010-inconsistencies-and-open-questions.md#2-the-open-questions)
It proposed the third choice.
The user answered:

> also please address issues that does not require my attention

**Decided by**

The agent, Claude Fable 5.2 (`claude-fable-5-2`), on 2026-12-23, at the user's request quoted above.

**References**

[Risk 2](#risks), [kisoofs_plugin_jdssc_driver_handlers_go_on_after_jdssc_error](#kisoofs_plugin_jdssc_driver_handlers_go_on_after_jdssc_error), [Testing step 7](#testing), [Verification](../issues/adr-0010-rest-exception-handling-review.md#verification-against-914d727), review finding [C-08](../issues/code-review-adr-0010-and-adr-spec-consistency.md#c-08-stage-1-still-widens-two-destructive-handlers-against-priority-1)

#### 14 `td_plugin_jdssc_rest_proxy_error_of_last_attempt_raised`

**Question**

Which error does jdssc end with when a reply that is not JSON is followed by a connection failure in the same attempt?

**Choices**

- Record the reply where it is first decoded: jdssc ends with the error that quotes the reply whenever one came.
- Leave stage 2 as it was: the last send of an attempt decides for that attempt, and an error kept from an earlier attempt still goes before a later connection failure.
- Let the last attempt of the last round decide: jdssc ends with the error of that attempt alone.

**Decision**

The last attempt of the last round decides.
An attempt is the part of a round that goes to one host, with its up to five sends. [Terms](#terms)
Where that attempt ends with an OS error reply, the request raises `JDSSOSException`.
Where it ends with a reply that is not JSON, the request raises `JDSSResponseDecodeException`.
Where it ends in any other way, such as a refused connection, the request raises `JDSSCommunicationFailure`, as in the current code.
An OS error or a reply that is not JSON from an earlier attempt is not kept.
So the case of the question ends in `JDSSCommunicationFailure`.
The answer goes further than the question.
It ends the order that [decision 9](#9-td_plugin_jdssc_rest_proxy_reply_not_json_kept_like_os_error) gave, in which an OS error from any attempt went before a reply that is not JSON, and either went before a connection failure.
The price shows with two hosts of which one refuses the connection.
A request that starts at the host that answers ends each round at the host that refuses, so an OS error reply still ends in `JDSSCommunicationFailure`. [Measurements](#measurements)
The resends stay as they are.

**Original decision**

The consistency review found that stage 2 kept a reply that is not JSON only where it was the last failure of an attempt. [C-06](../issues/code-review-adr-0010-and-adr-spec-consistency.md#c-06-the-guarantee-of-stage-2-for-a-reply-that-is-not-json-is-wider-than-its-diff)
The agent asked which error jdssc should end with in that case, and the user answered:

> and it should fail with the error it had during last attempt

The agent showed that this read two ways, the last send of one attempt or the last attempt of the whole request, with the outcome of three sequences for each.
It recommended the first, since with the second an OS error reply ends as a communication failure when the other of two hosts is down.
The user answered:

> 14 last attempt of last round

**Decided by**

The user.

**References**

[impl_plugin_jdssc_rest_proxy_os_error_raised_after_resends](#impl_plugin_jdssc_rest_proxy_os_error_raised_after_resends), [impl_plugin_jdssc_rest_proxy_reply_not_json_raised_after_resends](#impl_plugin_jdssc_rest_proxy_reply_not_json_raised_after_resends), [rule_plugin_jdssc_rest_proxy_resends_as_today](#rule_plugin_jdssc_rest_proxy_resends_as_today), [Risk 1](#risks), [Measurements](#measurements), [decision 3](#3-td_plugin_jdssc_rest_os_error_reply_resends_kept), [decision 9](#9-td_plugin_jdssc_rest_proxy_reply_not_json_kept_like_os_error), review finding [C-06](../issues/code-review-adr-0010-and-adr-spec-consistency.md#c-06-the-guarantee-of-stage-2-for-a-reply-that-is-not-json-is-wider-than-its-diff)

#### 15 `td_plugin_jdssc_rest_target_attach_empty_200_reply_not_accepted`

**Question**

Should a target attach accept an HTTP 200 response with an empty body?

**Choices**

- Accept only a decoded JSON reply and let an empty body trigger the existing retry.
- Accept an empty body for this request as well: the place where the reply is decoded gets one more branch, for a reply that no recording shows.
- Wait for a recording of a release that answers 200: until then nothing says whether an empty body has to pass.

**Decision**

Accept only a decoded JSON reply.
The specification says that the request returns no data, and code 200 on success.
It does not say whether the body is empty, or JSON with `"data": null`.
The recordings show what the appliance sends where the specification documents code 200.
A target update, documented with code 200 and no data, was answered 200 with a JSON body on both releases. [Target update on JovianDSS 1](https://github.com/open-e/jdss-rest-api-spec/blob/d10f693da89b3f0f25790bd275859ecdf69acf2a/empirical/jdss1/v4/d/pools/+poolname+/san/iscsi/targets/+targetname+/PUT-doc#L3-L14), [on JovianDSS 2](https://github.com/open-e/jdss-rest-api-spec/blob/d10f693da89b3f0f25790bd275859ecdf69acf2a/empirical/jdss2/v4/d/pools/+poolname+/san/iscsi/targets/+targetname+/PUT-doc#L3-L15)
A rollback of a NAS snapshot, documented with code 200 alone, was answered 200 with `{"data": null, "error": null}` on both. [Rollback on JovianDSS 1](https://github.com/open-e/jdss-rest-api-spec/blob/d10f693da89b3f0f25790bd275859ecdf69acf2a/empirical/jdss1/v4/d/pools/+poolname+/nas-volumes/+datasetname+/snapshots/+snapshotname+/rollback/POST-doc#L14), [on JovianDSS 2](https://github.com/open-e/jdss-rest-api-spec/blob/d10f693da89b3f0f25790bd275859ecdf69acf2a/empirical/jdss2/v4/d/pools/+poolname+/nas-volumes/+datasetname+/snapshots/+snapshotname+/rollback/POST-doc#L11)
On each release, the recordings of the v4 API compare the replies of 40 requests answered 200 and of 9 answered 201, all with a JSON body, and of 10 answered 204, all without one. [jdss-rest-api-spec](https://github.com/open-e/jdss-rest-api-spec/tree/d10f693da89b3f0f25790bd275859ecdf69acf2a/empirical)
No recording shows code 200 for a target attach: both releases send 201 with the LUN.
With no recorded empty 200 for target attach, this decision keeps the attach call's existing JSON requirement. [Decision 10](#10-td_plugin_jdssc_rest_no_content_reply_left_as_it_is)
`_send` decodes the body of every reply but a 204. [rest_proxy.py:275–287](../../jdssc/jdssc/jovian_common/rest_proxy.py#L275-L287)
In a run of the prototype with one host and two rounds, a 200 with the body `{"data": null, "error": null}` returned `None` after one send.
Ten consecutive empty HTTP 200 replies exhausted the retries and raised `JDSSResponseDecodeException`.
In a separate run, the first POST attached the LUN and returned an empty 200, then the second POST returned 409 because the volume was already attached.
The driver confirmed the requested target and LUN and returned its SCSI ID after two POSTs. [Verification against c8462ee](../issues/adr-0010-rest-exception-handling-review.md#verification-against-c8462ee)

**Original decision**

The agent reviewed the open questions on 2026-12-23, and reported that the recordings answer this one. [Review of inconsistencies and open questions](../issues/code-review-adr-0010-inconsistencies-and-open-questions.md#2-the-open-questions)
It proposed the first choice.
The user answered:

> also please address issues that does not require my attention

**Decided by**

The agent, Claude Fable 5.2 (`claude-fable-5-2`), on 2026-12-23, at the user's request quoted above.

**References**

[impl_plugin_jdssc_rest_target_attach_codes_200_and_201_accepted](#impl_plugin_jdssc_rest_target_attach_codes_200_and_201_accepted), [Testing step 8](#testing), [What the recordings show](#what-the-recordings-show), review finding [C-07](../issues/code-review-adr-0010-and-adr-spec-consistency.md#c-07-200-without-data-for-a-target-attach-covers-two-bodies-with-two-outcomes)

#### 16 `td_adr_evidence_part_linked_by_numbered_anchor`

**Question**

Which heading keeps the anchor `#evidence`?

**Choices**

- Rename the part, for example to Evidence sources: it then stands after Evidence gaps, and ADR 0009 keeps the old name.
- Rename the aspect, for example to Shown by: each finding and known issue in this document and the spec changes.
- Keep both names, and link the part by its number: the link has to be checked whenever a finding is added or removed.

**Decision**

Keep both names, and link the part by its number.
Since [decision 6](#6-td_adr_findings_described_in_subsections_with_found_by), each finding has a heading `##### Evidence`, and the Appendix has a part `### Evidence`.
GitHub gives `#evidence` to the first heading with that text, the aspect of the first bug, and numbers the others.
Seven Evidence aspects precede the Appendix part, whose current anchor is `#evidence-7`.
The number moves when a bug is added or removed.
The link is then checked by hand, since a numbered link that is out of date still resolves, to another heading.
The skeleton of the spec says how the part is linked in a record with findings. [ADR.spec.md](./ADR.spec.md#skeleton)
ADR 0009 has no Evidence aspect, so its part keeps `#evidence`.

**Original decision**

The agent reviewed the open questions on 2026-12-23, and reported that this document already links the part by its number. [Review of inconsistencies and open questions](../issues/code-review-adr-0010-inconsistencies-and-open-questions.md#2-the-open-questions)
It proposed the third choice.
The user answered:

> also please address issues that does not require my attention

**Decided by**

The agent, Claude Fable 5.2 (`claude-fable-5-2`), on 2026-12-23, at the user's request quoted above.

**References**

[Evidence](#evidence-7), [Bugs](#bugs), review finding [C-11](../issues/code-review-adr-0010-and-adr-spec-consistency.md#c-11-the-link-evidence-opens-the-evidence-aspect-of-the-first-bug)

#### 17 `td_adr_dropped_names_left_to_git_history`

**Question**

Where is a dropped name recorded, so that it is not given again?

**Choices**

- List dropped names in ID sources, and let the check read them there.
- Give each dropped name under Supersedes in the entry closest to it.
- Let a dropped name go.

**Decision**

Let a dropped name go.
The matter is out of the scope of this project and of this document, and nothing is done about it.
The git history is the record of a dropped name.
Three names of this document were dropped: `impl_plugin_jdssc_rest_proxy_failed_reply_error_object_completed` and `diff_plugin_jdssc_rest_proxy_failed_reply_error_object_completed` with [decision 8](#8-td_plugin_jdssc_rest_error_fields_defaulted_in_each_call), and `bug_plugin_jdssc_rest_no_content_reply_without_error_field_raises_python_error` with [decision 10](#10-td_plugin_jdssc_rest_no_content_reply_left_as_it_is).
They stand in earlier commits of this document, and in no list of it.
The spec gets no rule for a dropped name, and the row of the first name in the registry of pve-testing stays as it is.

**Original decision**

The consistency review found that the three names were dropped without a trace, and that the check of the spec for a new name cannot find them. [C-13](../issues/code-review-adr-0010-and-adr-spec-consistency.md#c-13-three-names-were-dropped-without-a-trace)
The agent gave the three choices, and explained the question on 2026-12-23.
The user answered:

> 17 is out of scope of this project and adr
>
> do nothing about it, it is reconrded in git changes

**Decided by**

The user.

**References**

[ADR.spec.md](./ADR.spec.md#names-not-ids), review finding [C-13](../issues/code-review-adr-0010-and-adr-spec-consistency.md#c-13-three-names-were-dropped-without-a-trace)

#### 18 `td_adr_item_diffs_hold_whole_change_in_this_record`

**Question**

Does the diff of an implementation item hold the whole change, or only its core?

**Choices**

- The whole change, as this document does.
- Only the core, as for an option.
- The core in the record and the whole change in a file beside it.

**Decision**

The whole change, for this document.
Its Code segments stay as they are: the diff of each item of stages 1 and 2 holds the item's whole change, with one diff of 530 lines.
The decision is for this document alone, and changes nothing in the spec.
The three texts of the spec on what a code segment holds stay as they are, and so does the sentence of its section on `impl_` that cannot be read.
[Decision 11](#11-td_adr_code_segments_named_diff_after_what_they_show) still gives an option a diff of the core of its change.

**Original decision**

The consistency review found that the spec describes code segments in three ways. [C-24](../issues/code-review-adr-0010-and-adr-spec-consistency.md#c-24-code-segments-are-described-in-three-ways)
The agent gave the three choices, and recommended the whole change, since the item diffs of this document could be applied in order to the current code and tested.
The user answered:

> 18 for this adr go with full diff

**Decided by**

The user.

**References**

[Code segments](#code-segments), [decision 11](#11-td_adr_code_segments_named_diff_after_what_they_show), review finding [C-24](../issues/code-review-adr-0010-and-adr-spec-consistency.md#c-24-code-segments-are-described-in-three-ways)

#### 19 `td_plugin_jdssc_rest_error_message_of_wrong_type_left_as_it_is`

**Question**

How should jdssc report a failed reply when `error.message` is present and has the wrong type?

**Choices**

- Check the message before it is matched, and raise a general error with the request, the code and the value received: the handlers that this error reaches need tests.
- Keep the existing field readers even where pattern matching raises `TypeError`.

**Decision**

Leave it.
Stage 1 gives a default to a field that is absent or null, as [decision 8](#8-td_plugin_jdssc_rest_error_fields_defaulted_in_each_call) chose, and checks no type.
A call that matches the message against a pattern raises `TypeError` when the message is a number, as `get_lun` does. [rest.py:350–353](../../jdssc/jdssc/jovian_common/rest.py#L350-L353)
A run of the prototype with code 500 and `{"error": {"message": 5}}` showed it for `get_lun`. [Verification](../issues/adr-0010-rest-exception-handling-review.md#verification-against-914d727)
With that reply, 29 of the 60 calls raise a Python error in the current code, 20 of them `TypeError` and 9 `KeyError`, and 22 raise `TypeError` with the prototype.
For `targets delete`, a rejected final DELETE with this reply changes the command's exit status from 1 to 0. [Decision 21](#21-td_plugin_jdssc_targets_delete_result_after_rejected_target_delete_left_to_adr_0011)
The reply was made by hand.
The recordings and the specification hold 8,372 values of `message` that are text and 4 that are null, and none of another type. [jdss-rest-api-spec](https://github.com/open-e/jdss-rest-api-spec/tree/d10f693da89b3f0f25790bd275859ecdf69acf2a/empirical)
The decision to leave REST field types unchecked follows the evidence criterion from [decision 10](#10-td_plugin_jdssc_rest_no_content_reply_left_as_it_is).
[Decision 12](#12-td_plugin_jdssc_rest_failed_reply_without_error_object_is_a_bug) settles the reply without an error object alone, and gives no rule for a reply made by hand.

**Original decision**

The agent reviewed the open questions on 2026-12-23, and reported that the reply was made by hand, and that the recordings hold no message that is not text. [Review of inconsistencies and open questions](../issues/code-review-adr-0010-inconsistencies-and-open-questions.md#2-the-open-questions)
It proposed the second choice.
The user answered:

> also please address issues that does not require my attention

**Decided by**

The agent, Claude Fable 5.2 (`claude-fable-5-2`), on 2026-12-23, at the user's request quoted above.

**References**

[impl_plugin_jdssc_rest_error_field_reads_given_defaults](#impl_plugin_jdssc_rest_error_field_reads_given_defaults), [rule_plugin_jdssc_rest_every_error_reply_raises_jdss_exception](#rule_plugin_jdssc_rest_every_error_reply_raises_jdss_exception), [Testing step 13](#testing)

#### 20 `td_plugin_jdssc_zombie_cleanup_failed_volume_check_left_to_adr_0011`

**Question**

Is the target cleanup guarded against a failed volume lookup in stage 2, or in ADR 0011?

**Choices**

- Restore the resend only: stage 2 stays in `rest_proxy.py`, and the cleanup stays as it is until ADR 0011.
- Restore the resend and bring the `get_lun` check of ADR 0011 forward: the cleanup detaches a LUN only when the appliance reports its volume missing, and stage 2 then changes `driver.py` as well.

**Decision**

Restore the resend only, and leave the cleanup to ADR 0011.
The hook of stage 2 keeps the two tests of the current code, `if error` and `"class" in error`. [rest_proxy.py:310–311](../../jdssc/jdssc/jovian_common/rest_proxy.py#L310-L311)
On a 500 whose `error` is a number such as 5, the second test raises `TypeError`, the request loop takes it for a failed send, and the request goes to the next host, as today. [rest_proxy.py:197–201](../../jdssc/jdssc/jovian_common/rest_proxy.py#L197-L201)
The hook changes only how it reads `errno` and `message`.
So stage 2 adds no reply to those after which the cleanup detaches a LUN, and it stays in `rest_proxy.py`.
The cleanup itself stays as it is.
It still takes an ordinary failed volume lookup, such as a 500 with a complete error object, for a missing volume. [Earlier cleanup finding](../issues/code-review-jdssc-error-handling-and-adr-0010.md#e-08-three-probe-calls-answer-absent-for-any-failed-reply)
ADR 0011 takes that fault in its stage 2, which removes the random run of the cleanup and checks the volume with `get_lun`. [Related documents](#related-documents)
Until ADR 0011 is implemented, the fault is as in the current code.
The resend rests on an error that the two tests raise, and on no branch written for it, so [Testing step 15](#testing) holds the case. [Risk 7](#risks)
The step checks the lookup alone.
The run of the cleanup with such a reply is out of the scope of this document, and ADR 0011 has to address it.

**Original decision**

A comparison of the current CLI with the prototype found that the hook of stage 2 stopped the resend for a 500 with `{"error":5}`, and that the cleanup then detached the LUN of a volume that exists. [Verification against c8462ee](../issues/adr-0010-rest-exception-handling-review.md#verification-against-c8462ee)
That hook returned for an `error` that is not an object.
The agent explained that stage 2 of ADR 0011 removes the random run of the cleanup and changes its check, and that this speaks for leaving the cleanup to it.
The user answered:

> 20 leave cleanup to adr 0011

The agent chose how the resend is restored.
It kept the two tests of the current code, since that gave the result of the current code in each of the 14 runs of the cleanup. [Measurements](#measurements)
A review of this document on the same day found that Testing step 15 could not start the cleanup, which `targets delete` runs by a random draw.
The user answered:

> out of scope, mark to be addressed in adr 0011

The agent kept the lookup in step 15, which needs no cleanup, and marked the run of the cleanup for ADR 0011.

**Decided by**

The user.

**References**

[impl_plugin_jdssc_rest_proxy_os_error_raised_after_resends](#impl_plugin_jdssc_rest_proxy_os_error_raised_after_resends), [rule_plugin_jdssc_rest_proxy_resends_as_today](#rule_plugin_jdssc_rest_proxy_resends_as_today), [bug_plugin_jdssc_rest_proxy_skips_next_host_on_numeric_error](#bug_plugin_jdssc_rest_proxy_skips_next_host_on_numeric_error), [Risk 7](#risks), [Testing step 15](#testing), [Measurements](#measurements), [Related documents](#related-documents), [earlier cleanup finding](../issues/code-review-jdssc-error-handling-and-adr-0010.md#e-08-three-probe-calls-answer-absent-for-any-failed-reply), [Verification against c8462ee](../issues/adr-0010-rest-exception-handling-review.md#verification-against-c8462ee)

#### 21 `td_plugin_jdssc_targets_delete_result_after_rejected_target_delete_left_to_adr_0011`

**Question**

`targets delete` detaches the LUN, then the delete of the empty target is rejected: exit 0 or 1?

**Choices**

- Exit 1 for every rejected delete of the empty target: the plugin learns that the target is left, and the status changes from 0 to 1 for a rejection with a complete error object.
- Exit 1 only for the rejections that stop jdssc today: every exit status of today stays, and `remove_export` has to tell those replies apart.
- Exit 0 with a warning for every rejected delete, as stage 1 gives: the plugin sees success, and the empty target stays for a later cleanup.
- Leave the result of the command to ADR 0011.

**Decision**

Leave it to ADR 0011.
What a command does and reports when it leaves an empty target is the subject of ADR 0011, and this document changes only how a reply is read.
This document changes nothing in `remove_export`. [driver.py:845–849](../../jdssc/jdssc/jovian_common/driver.py#L845-L849)
So with stage 1 every rejected delete of the empty target ends as a warning and exit 0, as a rejection with a complete error object does today.
For a rejection that `delete_target` cannot read today, the exit status changes from 1 to 0. [Risks](#risks)
Two such replies were run: the 401 of JovianDSS 2 whose error object holds only `message` and `url`, and a 500 with a numeric message made by hand. [401 recording](https://github.com/open-e/jdss-rest-api-spec/blob/d10f693da89b3f0f25790bd275859ecdf69acf2a/empirical/hurl/project-status.md?plain=1#L447)
ADR 0011 gives the same result to a disk delete whose target delete fails: a warning, status 0, and an empty target that waits for the cleanup command of its stage 2. [Related documents](#related-documents)
ADR 0011 does not name `targets delete` yet, so it has to address the case. [Future work: the result of targets delete with an empty target left](#future-work-the-result-of-targets-delete-with-an-empty-target-left)
The fault is now [kisoofs_plugin_jdssc_targets_delete_reports_success_with_empty_target_remaining](#kisoofs_plugin_jdssc_targets_delete_reports_success_with_empty_target_remaining).

**Original decision**

A comparison of the current CLI with the prototype found that stage 1 changes the exit status of `targets delete` from 1 to 0 for two rejections of the final target delete. [Verification against c8462ee](../issues/adr-0010-rest-exception-handling-review.md#verification-against-c8462ee)
The agent asked whether the command exits 0 or 1 in that case, with the first three choices.
The user answered:

> 21 looks like something in a scope of adr 0011

The agent checked ADR 0011, found that it treats a failed target delete of a disk delete, and took the answer for a decision to leave the result of the command to it, as [decision 20](#20-td_plugin_jdssc_zombie_cleanup_failed_volume_check_left_to_adr_0011) leaves the cleanup.
The agent drew what follows for this document: stage 1 stays as it is, which gives the result of the third choice until ADR 0011 decides.
A review of this document on the same day found that ADR 0011 does not hold the case.
The user answered:

> mark it that is have to be addressed in following adr and provide description(well it is already there ) but make reference to it in related documents or future work

The description is the known issue, and the references stand under [Related documents](#related-documents) and in [Future work: the result of targets delete with an empty target left](#future-work-the-result-of-targets-delete-with-an-empty-target-left).

**Decided by**

The user.

**References**

[kisoofs_plugin_jdssc_targets_delete_reports_success_with_empty_target_remaining](#kisoofs_plugin_jdssc_targets_delete_reports_success_with_empty_target_remaining), [Risk 2](#risks), [Testing step 16](#testing), [Related documents](#related-documents), [decision 13](#13-td_plugin_jdssc_driver_handlers_after_jdssc_error_left_as_they_are), [decision 20](#20-td_plugin_jdssc_zombie_cleanup_failed_volume_check_left_to_adr_0011), [Verification against c8462ee](../issues/adr-0010-rest-exception-handling-review.md#verification-against-c8462ee)

## What changes
[What_changes](#what-changes)

Each stage is one commit.

### Stage 1: replies read by the REST calls
[Stage_1_replies_read_by_the_REST_calls](#stage-1-replies-read-by-the-rest-calls)

#### impl_plugin_jdssc_rest_error_field_reads_given_defaults

**Read every field of the error object through a helper that gives a default.**
Add a static method `_error_field(resp, key, default=None)` to `JovianRESTAPI`, before `_general_error`. [rest.py:115](../../jdssc/jdssc/jovian_common/rest.py#L115)
It returns the field where the reply has an error object that holds it with a value other than `None`, and `default` otherwise.
That covers a reply without an error object, an error object that is not a dict, and a field that is missing or null.
Rewrite the 108 lines of 33 calls that read a field of the error object, in four forms:

- a test such as `'message' in resp['error']` or `'class' in resp.get('error', {})`, 40 of them, becomes `self._error_field(resp, 'message') is not None`;
- an index such as `resp['error']['errno']`, 62 of them, becomes `self._error_field(resp, 'errno')`;
- a call such as `resp['error'].get('message')`, 6 of them, becomes `self._error_field(resp, 'message')`;
- a field handed to a regular expression, 48 of the reads above, gets `''` as its default, as in `self.resource_dne_msg.match(self._error_field(resp, 'message', ''))`.

None of the 20 regular expressions of `JovianRESTAPI` matches an empty string, so the default matches no recognised reply.
A test of the error object itself, such as `if resp["error"]:`, stays as it is.
`delete_lun` holds the most edits, 18, and `modify_lun` the next most, 7.
Its diff is [diff_plugin_jdssc_rest_error_field_reads_given_defaults](#diff_plugin_jdssc_rest_error_field_reads_given_defaults).

Closes [bug_plugin_jdssc_rest_failed_reply_without_error_object_raises_python_error](#bug_plugin_jdssc_rest_failed_reply_without_error_object_raises_python_error), with the item below.
Closes [bug_plugin_jdssc_rest_error_object_without_errno_raises_key_error](#bug_plugin_jdssc_rest_error_object_without_errno_raises_key_error) and [bug_plugin_jdssc_rest_error_object_without_class_raises_key_error](#bug_plugin_jdssc_rest_error_object_without_class_raises_key_error).
Meets [rule_plugin_jdssc_rest_every_error_reply_raises_jdss_exception](#rule_plugin_jdssc_rest_every_error_reply_raises_jdss_exception) and [rule_plugin_jdssc_rest_recognised_error_reply_keeps_its_exception](#rule_plugin_jdssc_rest_recognised_error_reply_keeps_its_exception).
What must hold: no line of `rest.py` outside `_error_field` reads a field of the error object directly.
A missing or null error field must not by itself cause a Python error in a REST call reading a failed reply delivered by the proxy.
For example, the pool, volume and target existence checks return `False` on a delivered 500, and `is_target_lun` returns `False` on a delivered 404.
`delete_lun` still succeeds on a 500 whose message confirms the volume is absent.
Errors raised by the proxy reach the caller before these checks run.
A numeric message can still raise `TypeError` in calls that match it against a pattern. [Decision 19](#19-td_plugin_jdssc_rest_error_message_of_wrong_type_left_as_it_is)

#### impl_plugin_jdssc_rest_general_error_names_http_code

**Let `_general_error` read the reply through `_error_field`, and name the HTTP code in its message.**
Read `class` and `message` through `_error_field`, with "Unknown" as the default. [rest.py:115–130](../../jdssc/jdssc/jovian_common/rest.py#L115-L130)
Take the code from the `code` of the reply, in place of the `code` field of the error object, which no recorded error object has.
Build the full message for every reply, also for a 204 reply, which has no `error` field and today gives the text "Request ... failure".
Keep the rest of the message as it is, so that the appliance's message stays in it and the plugin's text matches still find it.
The item comes after the one above, whose helper it uses.
Its diff is [diff_plugin_jdssc_rest_general_error_names_http_code](#diff_plugin_jdssc_rest_general_error_names_http_code).

Closes [bug_plugin_jdssc_rest_general_error_message_names_no_http_code](#bug_plugin_jdssc_rest_general_error_message_names_no_http_code).
Closes [bug_plugin_jdssc_rest_failed_reply_without_error_object_raises_python_error](#bug_plugin_jdssc_rest_failed_reply_without_error_object_raises_python_error), with the item above.
Meets [rule_plugin_jdssc_rest_every_error_reply_raises_jdss_exception](#rule_plugin_jdssc_rest_every_error_reply_raises_jdss_exception), together with the item above.
What must hold: the message of a general error holds the request, the HTTP code, the error class and the appliance's message.
A part that the reply lacks, or that is null, reads "Unknown".

#### impl_plugin_jdssc_rest_target_attach_codes_200_and_201_accepted

**Let `attach_target_vol` take code 200 as a success, as well as 201.**
Change its success test from `resp["code"] == 201` to `resp["code"] in (200, 201)`, and return the data of the reply in both cases. [rest.py:989](../../jdssc/jdssc/jovian_common/rest.py#L989)
The specification documents 200 and no data for a target attach, and both releases send 201 with the LUN ([What the recordings show](#what-the-recordings-show)).
A decoded HTTP 200 response with `"data": null` returns `None`.
A zero-length HTTP body fails in the decoder before this method sees the status. [Decision 15](#15-td_plugin_jdssc_rest_target_attach_empty_200_reply_not_accepted)
The driver then reads the LUN from the appliance, as it does today when the reply holds no `scsi_id`. [driver.py:1294–1300](../../jdssc/jdssc/jovian_common/driver.py#L1294-L1300), [driver.py:1646–1650](../../jdssc/jdssc/jovian_common/driver.py#L1646-L1650)
The item comes after the two above, in the same commit.
Its diff is [diff_plugin_jdssc_rest_target_attach_codes_200_and_201_accepted](#diff_plugin_jdssc_rest_target_attach_codes_200_and_201_accepted).

Follows [decision 2](#2-td_plugin_jdssc_rest_success_code_kept_where_spec_and_appliance_agree).
What must hold: an attach answered 200 or 201 with a decoded JSON object and no error returns its `data`.
Every other reply to an attach takes the path that it takes after the items above.

#### impl_plugin_jdssc_rest_unexpected_success_code_reported_as_jdssc_error

**Report a success code other than 204 that a call does not take as a jdssc error that names the code.**
Eight calls take 201 or 204 as their one success code, and Table 2 lists them.
Today another success code goes down the error path with `"error": null`, where each of them raises `AttributeError` or `TypeError`.
The item adds no code of its own, since the items above cover it.
[impl_plugin_jdssc_rest_error_field_reads_given_defaults](#impl_plugin_jdssc_rest_error_field_reads_given_defaults) lets the error path read a null error object, and [impl_plugin_jdssc_rest_general_error_names_http_code](#impl_plugin_jdssc_rest_general_error_names_http_code) names the HTTP code in the error.
[impl_plugin_jdssc_rest_target_attach_codes_200_and_201_accepted](#impl_plugin_jdssc_rest_target_attach_codes_200_and_201_accepted) takes code 200 for a target attach, the one code that the specification documents and a call does not take.
The item comes last in stage 1, and is checked once the three items above are in, before the steps of [Testing](#testing).
Its diffs are those of the three items above.

The codes of the calls stay as they are, but for a target attach ([decision 2](#2-td_plugin_jdssc_rest_success_code_kept_where_spec_and_appliance_agree)).
The specification documents no other success code for these requests.
The recordings hold 4,459 successes of the eight requests on JovianDSS 1 and 2,210 on JovianDSS 2, each with the code that its call takes.
Accepting any success code would pass a reply whose meaning changed, so a jdssc error reports it.
A scan of every REST call found the case, with replies made by hand ([Measurements](#measurements)).
The last column of Table 2 gives the line that raises in each call today.

**Table 2 — Success codes of eight calls: jdssc, the specification and the recordings** · `tbl_success_codes_by_call`

| Call | Request | jdssc takes | Specification | JovianDSS 1 sent | JovianDSS 2 sent | Code 200 today |
|---|---|---|---|---|---|---|
| `extend_lun` | `PUT pools/<pool>/volumes/<volume>` | [201](../../jdssc/jdssc/jovian_common/rest.py#L273) | [201](https://github.com/open-e/jdss-rest-api-spec/blob/d10f693da89b3f0f25790bd275859ecdf69acf2a/empirical/jdss1/v4/d/pools/+poolname+/volumes/+volumename+/PUT-doc#L3) | [201: 40 in 14 runs](https://github.com/open-e/jdss-rest-api-spec/blob/d10f693da89b3f0f25790bd275859ecdf69acf2a/empirical/jdss1/v4/d/pools/+poolname+/volumes/+volumename+/PUT-doc#L5-L6) | [201: 25 in 8 runs](https://github.com/open-e/jdss-rest-api-spec/blob/d10f693da89b3f0f25790bd275859ecdf69acf2a/empirical/jdss2/v4/d/pools/+poolname+/volumes/+volumename+/PUT-doc#L5-L6) | `AttributeError`, [rest.py:120](../../jdssc/jdssc/jovian_common/rest.py#L120) |
| `delete_lun` | `DELETE pools/<pool>/volumes/<volume>` | [204](../../jdssc/jdssc/jovian_common/rest.py#L462) | [204](https://github.com/open-e/jdss-rest-api-spec/blob/d10f693da89b3f0f25790bd275859ecdf69acf2a/empirical/jdss1/v4/d/pools/+poolname+/volumes/+volumename+/DELETE-doc#L3) | [204: 2509 in 26 runs](https://github.com/open-e/jdss-rest-api-spec/blob/d10f693da89b3f0f25790bd275859ecdf69acf2a/empirical/jdss1/v4/d/pools/+poolname+/volumes/+volumename+/DELETE-doc#L4-L5) | [204: 1259 in 8 runs](https://github.com/open-e/jdss-rest-api-spec/blob/d10f693da89b3f0f25790bd275859ecdf69acf2a/empirical/jdss2/v4/d/pools/+poolname+/volumes/+volumename+/DELETE-doc#L4-L5) | `AttributeError`, [rest.py:120](../../jdssc/jdssc/jovian_common/rest.py#L120) |
| `create_target` | `POST pools/<pool>/san/iscsi/targets` | [201](../../jdssc/jdssc/jovian_common/rest.py#L581) | [201](https://github.com/open-e/jdss-rest-api-spec/blob/d10f693da89b3f0f25790bd275859ecdf69acf2a/empirical/jdss1/v4/d/pools/+poolname+/san/iscsi/targets/POST-doc#L3) | [201: 461 in 16 runs](https://github.com/open-e/jdss-rest-api-spec/blob/d10f693da89b3f0f25790bd275859ecdf69acf2a/empirical/jdss1/v4/d/pools/+poolname+/san/iscsi/targets/POST-doc#L4-L5) | [201: 277 in 8 runs](https://github.com/open-e/jdss-rest-api-spec/blob/d10f693da89b3f0f25790bd275859ecdf69acf2a/empirical/jdss2/v4/d/pools/+poolname+/san/iscsi/targets/POST-doc#L4-L5) | `TypeError`, [rest.py:588](../../jdssc/jdssc/jovian_common/rest.py#L588) |
| `delete_target_user` | `DELETE pools/<pool>/san/iscsi/targets/<target>/incoming-users/<user>` | [204](../../jdssc/jdssc/jovian_common/rest.py#L890) | [204](https://github.com/open-e/jdss-rest-api-spec/blob/d10f693da89b3f0f25790bd275859ecdf69acf2a/empirical/jdss1/v4/d/pools/+poolname+/san/iscsi/targets/+targetname+/incoming-users/+username+/DELETE-doc#L3) | [204: 237 in 15 runs](https://github.com/open-e/jdss-rest-api-spec/blob/d10f693da89b3f0f25790bd275859ecdf69acf2a/empirical/jdss1/v4/d/pools/+poolname+/san/iscsi/targets/+targetname+/incoming-users/+username+/DELETE-doc#L4-L5) | [204: 84 in 8 runs](https://github.com/open-e/jdss-rest-api-spec/blob/d10f693da89b3f0f25790bd275859ecdf69acf2a/empirical/jdss2/v4/d/pools/+poolname+/san/iscsi/targets/+targetname+/incoming-users/+username+/DELETE-doc#L4-L5) | `AttributeError`, [rest.py:120](../../jdssc/jdssc/jovian_common/rest.py#L120) |
| `attach_target_vol` | `POST pools/<pool>/san/iscsi/targets/<target>/luns` | [201](../../jdssc/jdssc/jovian_common/rest.py#L989) | [**200**](https://github.com/open-e/jdss-rest-api-spec/blob/d10f693da89b3f0f25790bd275859ecdf69acf2a/empirical/jdss1/v4/d/pools/+poolname+/san/iscsi/targets/+targetname+/luns/POST-doc#L3) | [201: 263 in 16 runs](https://github.com/open-e/jdss-rest-api-spec/blob/d10f693da89b3f0f25790bd275859ecdf69acf2a/empirical/jdss1/v4/d/pools/+poolname+/san/iscsi/targets/+targetname+/luns/POST-doc#L4-L5) | [201: 122 in 8 runs](https://github.com/open-e/jdss-rest-api-spec/blob/d10f693da89b3f0f25790bd275859ecdf69acf2a/empirical/jdss2/v4/d/pools/+poolname+/san/iscsi/targets/+targetname+/luns/POST-doc#L4-L5) | `TypeError`, [rest.py:1001](../../jdssc/jdssc/jovian_common/rest.py#L1001) |
| `create_share` | `POST shares` | [201](../../jdssc/jdssc/jovian_common/rest.py#L1834) | [201](https://github.com/open-e/jdss-rest-api-spec/blob/d10f693da89b3f0f25790bd275859ecdf69acf2a/empirical/jdss1/v4/d/shares/POST-doc#L3) | [201: 386 in 14 runs](https://github.com/open-e/jdss-rest-api-spec/blob/d10f693da89b3f0f25790bd275859ecdf69acf2a/empirical/jdss1/v4/d/shares/POST-doc#L6-L7) | [201: 185 in 8 runs](https://github.com/open-e/jdss-rest-api-spec/blob/d10f693da89b3f0f25790bd275859ecdf69acf2a/empirical/jdss2/v4/d/shares/POST-doc#L6-L7) | `AttributeError`, [rest.py:120](../../jdssc/jdssc/jovian_common/rest.py#L120) |
| `delete_share` | `DELETE shares/<share>` | [204](../../jdssc/jdssc/jovian_common/rest.py#L1846) | [204](https://github.com/open-e/jdss-rest-api-spec/blob/d10f693da89b3f0f25790bd275859ecdf69acf2a/empirical/jdss1/v4/d/shares/+sharename+/DELETE-doc#L3) | [204: 356 in 9 runs](https://github.com/open-e/jdss-rest-api-spec/blob/d10f693da89b3f0f25790bd275859ecdf69acf2a/empirical/jdss1/v4/d/shares/+sharename+/DELETE-doc#L4-L5) | [204: 149 in 5 runs](https://github.com/open-e/jdss-rest-api-spec/blob/d10f693da89b3f0f25790bd275859ecdf69acf2a/empirical/jdss2/v4/d/shares/+sharename+/DELETE-doc#L5-L6) | `TypeError`, [rest.py:1848](../../jdssc/jdssc/jovian_common/rest.py#L1848) |
| `extend_nas_volume` | `PUT pools/<pool>/nas-volumes/<dataset>` | [201](../../jdssc/jdssc/jovian_common/rest.py#L2159) | [201](https://github.com/open-e/jdss-rest-api-spec/blob/d10f693da89b3f0f25790bd275859ecdf69acf2a/empirical/jdss1/v4/d/pools/+poolname+/nas-volumes/+datasetname+/PUT-doc#L3) | [201: 207 in 13 runs](https://github.com/open-e/jdss-rest-api-spec/blob/d10f693da89b3f0f25790bd275859ecdf69acf2a/empirical/jdss1/v4/d/pools/+poolname+/nas-volumes/+datasetname+/PUT-doc#L5-L6) | [201: 109 in 8 runs](https://github.com/open-e/jdss-rest-api-spec/blob/d10f693da89b3f0f25790bd275859ecdf69acf2a/empirical/jdss2/v4/d/pools/+poolname+/nas-volumes/+datasetname+/PUT-doc#L5-L6) | `AttributeError`, [rest.py:120](../../jdssc/jdssc/jovian_common/rest.py#L120) |

A link in the specification column goes to the line of the recording that quotes the specification.

What must hold: in the eight calls, an unexpected success code other than 204 raises a jdssc error naming the code when the proxy delivers the decoded reply.
A target attach answered 200 with a JSON object returns its data.
A 204 reply has no body, and stays as [decision 10](#10-td_plugin_jdssc_rest_no_content_reply_left_as_it_is) leaves it: four of the calls raise `KeyError` on it.

##### Supersedes

`bug_plugin_jdssc_rest_unexpected_success_code_raises_python_error`, which described the case as a bug from 2026-12-17 to 2026-12-22.
No specification or recording gives such a code, so the case is work that stage 1 covers, not a fault met in use.

### Stage 2: errors raised after the resends
[Stage_2_errors_raised_after_the_resends](#stage-2-errors-raised-after-the-resends)

#### impl_plugin_jdssc_rest_proxy_os_error_raised_after_resends

**Resend after the hook's OS error as today, and raise it after the last round, where the last attempt met it.**
Add `except jexc.JDSSOSException` before the catch-all of the request loop. [rest_proxy.py:197–201](../../jdssc/jdssc/jovian_common/rest_proxy.py#L197-L201)
It notes the error as that of the attempt, moves to the next host and goes on, as the catch-all does today.
Each attempt starts with no error noted, so only the last attempt counts ([decision 14](#14-td_plugin_jdssc_rest_proxy_error_of_last_attempt_raised)).
After the last round, raise the error noted in the last attempt, if there is one, in place of `JDSSCommunicationFailure`. [rest_proxy.py:234](../../jdssc/jdssc/jovian_common/rest_proxy.py#L234)
The hook keeps the two tests of the current code, `if error` and `"class" in error`, and reads `errno` and `message` with `get`. [rest_proxy.py:294–322](../../jdssc/jdssc/jovian_common/rest_proxy.py#L294-L322)
The tests stay because the resend of a 500 whose `error` is a number rests on them: `"class" in 5` raises `TypeError`, and the catch-all of the loop then moves to the next host ([decision 20](#20-td_plugin_jdssc_zombie_cleanup_failed_volume_check_left_to_adr_0011)).
Log `errno` with `%s`, since it can be missing.
Where the reply has no message, give `JDSSOSException` the class of the reply in its place.
The message of `JDSSOSException` holds what the appliance said alone, without the request or the HTTP code. [exception.py:295–301](../../jdssc/jdssc/jovian_common/exception.py#L295-L301)
Its diff is [diff_plugin_jdssc_rest_proxy_os_error_raised_after_resends_loop_and_hook](#diff_plugin_jdssc_rest_proxy_os_error_raised_after_resends_loop_and_hook).

Closes [bug_plugin_jdssc_rest_proxy_os_error_reply_ends_as_communication_failure](#bug_plugin_jdssc_rest_proxy_os_error_reply_ends_as_communication_failure), where the last attempt of the last round meets the OS error reply.
Where that attempt ends in another failure, the request still raises `JDSSCommunicationFailure` ([decision 14](#14-td_plugin_jdssc_rest_proxy_error_of_last_attempt_raised)).
Closes [bug_plugin_jdssc_rest_proxy_skips_next_host_on_numeric_error](#bug_plugin_jdssc_rest_proxy_skips_next_host_on_numeric_error), a fault of the hook as first proposed, by keeping the two tests of the current code ([decision 20](#20-td_plugin_jdssc_zombie_cleanup_failed_volume_check_left_to_adr_0011)).
The resends stay, by [decision 3](#3-td_plugin_jdssc_rest_os_error_reply_resends_kept). [kisoofs_plugin_jdssc_rest_proxy_os_error_reply_resent_every_round](#kisoofs_plugin_jdssc_rest_proxy_os_error_reply_resent_every_round)
Must meet [rule_plugin_jdssc_rest_proxy_resends_as_today](#rule_plugin_jdssc_rest_proxy_resends_as_today), including the two-host case in [Testing step 15](#testing).
What must hold: the proxy sends a request again in the same cases and as often as in the current code.
When the proxy exhausts retries without returning a reply, and the last attempt of the last round ended with an OS error reply, it raises `JDSSOSException` with the appliance's message.
Where that attempt ended with a reply that is not JSON, it raises the decode error described below, and otherwise `JDSSCommunicationFailure`.
A later ordinary HTTP error reply goes directly to the REST call.

#### impl_plugin_jdssc_rest_proxy_reply_not_json_raised_after_resends

**Resend after a reply that is not JSON as today, and raise its error after the last round, where the last attempt met it.**
Add the class `JDSSResponseDecodeException`, a subclass of `JDSSException`, to `exception.py`, after `JDSSOSException`. [exception.py:295–301](../../jdssc/jdssc/jovian_common/exception.py#L295-L301)
It takes the request and the body, and its message names the request and quotes the first 200 characters of the body.
In the branch of the request loop for `json.JSONDecodeError`, note such an error as that of the attempt, built from the request and the body that the decode error holds. [rest_proxy.py:192–195](../../jdssc/jdssc/jovian_common/rest_proxy.py#L192-L195)
Then move to the next host, as today.
After the last round, the item above raises the error noted in the last attempt, and `JDSSCommunicationFailure` where that attempt noted none.
No error goes before another, since the last attempt decides ([decision 14](#14-td_plugin_jdssc_rest_proxy_error_of_last_attempt_raised)).
The message holds no HTTP code: the decode error leaves `_send` before `_send` returns the code. [rest_proxy.py:275–287](../../jdssc/jdssc/jovian_common/rest_proxy.py#L275-L287)
The item comes after the one above, in the same commit.
Its diff is [diff_plugin_jdssc_rest_proxy_reply_not_json_raised_after_resends](#diff_plugin_jdssc_rest_proxy_reply_not_json_raised_after_resends).

Closes [bug_plugin_jdssc_rest_proxy_reply_not_json_ends_as_communication_failure](#bug_plugin_jdssc_rest_proxy_reply_not_json_ends_as_communication_failure), by [decision 9](#9-td_plugin_jdssc_rest_proxy_reply_not_json_kept_like_os_error), where the last attempt of the last round ends with such a reply.
Meets [rule_plugin_jdssc_rest_proxy_resends_as_today](#rule_plugin_jdssc_rest_proxy_resends_as_today).
What must hold: every request is sent as often as in the current code.
After retries are exhausted, if the last attempt of the last round ended with a reply that is not JSON, the proxy raises `JDSSResponseDecodeException` quoting that body.
A body that another failure follows, within the same attempt or in a later one, is not kept ([decision 14](#14-td_plugin_jdssc_rest_proxy_error_of_last_attempt_raised)).
A 401 reply whose body is `401 unauthorized` still ends jdssc through `exit(1)`.

### Stage 3: changelog
[Stage_3_changelog](#stage-3-changelog)

#### impl_docs_changelog_jdssc_rest_error_replies

**Record stages 1 and 2 in `debian/changelog`.**
Say that missing or null error fields no longer cause Python errors when a REST call reads a failed reply, and that a general jdssc error names the HTTP code.
Say that when the proxy exhausts its retries without returning a reply, it ends with the error of its last attempt: the appliance's message for an OS error, or the start of the body for a reply that is not JSON.
The proxy delivers an ordinary HTTP error reply from a later host to the REST call.
Say that a target attach accepts a decoded HTTP 200 reply with null data as well as a 201 with the LUN.
Say that eight calls report a success code that they do not take, other than 204, as a jdssc error that names the code.
What must hold: the changelog entry of the release that carries stages 1 and 2 names these changes.

## Consequences
[Consequences](#consequences)

- A call that needs to report a failed reply could raise a jdssc error even when the error object or its fields are missing.
  Existence checks and idempotent deletes would keep their normal results for recognised replies.
- A disk delete whose detach gets a reply without an error object would log the warning of `_delete_volume` and delete the zvol.
  Today jdssc stops there with status 1.
- Commands with a matching handler would log the error.
  Other commands could still end in a traceback. [Risk 1](#risks)
- On JovianDSS 2, a share read during the share comment fault would end in a jdssc error that names code 500.
- The three calls that currently raise `KeyError` on the recorded JovianDSS 2 login rejection would raise jdssc errors.
- A general error would name the HTTP code, where it reads "Unknown" today, and a null field would read "Unknown", where it reads "None".
- If the proxy exhausts retries and its last attempt ended with an OS error reply, that error would reach the caller with the appliance's message.
  An ordinary HTTP failure returned by a later host would reach the REST call even if an earlier host reported an OS error.
- If the last attempt ended with a reply that is not JSON, the message would quote the start of the body, such as a proxy's error page.
- An OS error or a reply that is not JSON that another failure follows would not be kept, and the request would end in a communication failure, as today ([decision 14](#14-td_plugin_jdssc_rest_proxy_error_of_last_attempt_raised)).
- A target attach answered 200 with a JSON object containing null data would succeed and issue a read for the LUN.
- In the eight calls of Table 2, a success code that the call does not take would end in a jdssc error, in place of a Python error, but for code 204 ([decision 10](#10-td_plugin_jdssc_rest_no_content_reply_left_as_it_is)).

Confidence: high for the replies that the recordings show.
A prototype of stages 1 and 2 was run against all 60 calls through the real proxy, with 3,759 replies each. [Measurements](#measurements)
The 184 unit tests of jdssc passed with it.
Re-evaluate when a REST call reads a field of the error object other than through `_error_field`.
Re-evaluate as well when the appliance answers a request of jdssc with an error under a success code, or with a success code that the specification does not document.
Re-evaluate the resends once recordings show how often an OS error reply passes on a later attempt.

## Risks
[Risks](#risks)

**Backward compatibility, preserved.** Stage 1 would keep the normal results and the exception types of the recognised failure replies that reach the REST calls.
The names and the options of the commands would stay the same.
Stage 2 keeps the current retry counts, including the volume lookup on the second host after a 500 whose `error` is a number. [Decision 20](#20-td_plugin_jdssc_zombie_cleanup_failed_volume_check_left_to_adr_0011)

**Backward compatibility, not preserved.** The text of a general error would change, since it would name the HTTP code.
A null field of the error object would read "Unknown" in place of "None".
A 204 reply that `create_lun` or `create_share` does not expect would no longer give the text "Request ... failure".
When the proxy exhausts retries, it would raise `JDSSOSException` or `JDSSResponseDecodeException` where its last attempt ended with such a reply.
The five command handlers that exit with status 4 for a communication failure would exit with status 1 for either error ([risk 1](#risks)).
A handler that goes on after a jdssc error would also go on after replies that stop jdssc today.
So `targets delete` would exit with status 0 and a warning, in place of status 1 and a traceback, where the delete of the empty target is rejected with a reply that jdssc cannot read today ([decision 21](#21-td_plugin_jdssc_targets_delete_result_after_rejected_target_delete_left_to_adr_0011)).

1. **A caller that treats a communication failure apart could act differently on an OS error or a reply that is not JSON.**
   After stage 2, a request whose last attempt of the last round ends with an OS error or a reply that is not JSON would raise `JDSSOSException` or `JDSSResponseDecodeException` in place of `JDSSCommunicationFailure`.
   Such a reply in an earlier attempt changes nothing: where the last attempt ends in another failure, the request raises `JDSSCommunicationFailure`, as today ([decision 14](#14-td_plugin_jdssc_rest_proxy_error_of_last_attempt_raised)).
   Nine command handlers log their own message for a communication failure, and five of them exit with its status 4. [volume.py:244–250](../../jdssc/jdssc/volume.py#L244-L250)
   Four of the nine have a handler for any other jdssc error after it, and would log the error's message instead. [volume.py:252–254](../../jdssc/jdssc/volume.py#L252-L254)
   The other five have none, so the error would leave the command and end in the traceback of `main`. [volumes.py:283–289](../../jdssc/jdssc/volumes.py#L283-L289), [pool.py:101–107](../../jdssc/jdssc/pool.py#L101-L107)
   The five that exit with status 4 would exit with status 1.
   `list_volumes` passes a communication failure on, but turns any other jdssc error into a plain `Exception`. [kisoofs_plugin_jdssc_list_volumes_turns_jdss_error_into_python_exception](#kisoofs_plugin_jdssc_list_volumes_turns_jdss_error_into_python_exception)
   An OS error there would end in a traceback that holds the appliance's message, where today it ends in the communication failure.
   Guard: the plugin fails the operation either way.
   The plugin checks only whether jdssc exited with status 0. [Common.pm:1507–1520](../../OpenEJovianDSS/Common.pm#L1507-L1520)
2. **A handler that goes on after a jdssc error could go on where jdssc stops today.**
   For example, `_delete_volume` would log a warning and delete the zvol after a failed detach, and the target could keep its LUN entry. [driver.py:427–432](../../jdssc/jdssc/jovian_common/driver.py#L427-L432)
   Guard: the warning that `_delete_volume` logs, for the disk delete alone.
   A failed create of a CHAP user could delete a target that other disks use.
   A snapshot delete and a NAS unpublish could report success after a failure.
   These have no guard: [decision 13](#13-td_plugin_jdssc_driver_handlers_after_jdssc_error_left_as_they_are) leaves the handlers as they are, and [kisoofs_plugin_jdssc_driver_handlers_go_on_after_jdssc_error](#kisoofs_plugin_jdssc_driver_handlers_go_on_after_jdssc_error) holds the fault.
   With stage 1, `targets delete` also reports success for every rejected final DELETE of an empty target, and [decision 21](#21-td_plugin_jdssc_targets_delete_result_after_rejected_target_delete_left_to_adr_0011) leaves the result of the command to ADR 0011. [kisoofs_plugin_jdssc_targets_delete_reports_success_with_empty_target_remaining](#kisoofs_plugin_jdssc_targets_delete_reports_success_with_empty_target_remaining)
3. **A REST call added later could read a field of the error object directly.**
   It would then raise a Python error for an incomplete error object.
   Guard: [rule_plugin_jdssc_rest_every_error_reply_raises_jdss_exception](#rule_plugin_jdssc_rest_every_error_reply_raises_jdss_exception), which [Testing step 1](#testing) checks when it is run.
   No check in the code stops such a read.
4. **No longer a risk: a unit test that does not see the completion of the proxy.**
   It came with [aopt_plugin_jdssc_rest_error_object_completed_in_proxy](#aopt_plugin_jdssc_rest_error_object_completed_in_proxy), which [decision 8](#8-td_plugin_jdssc_rest_error_fields_defaulted_in_each_call) did not adopt.
5. **No longer a risk: an empty error object that changes the error of the two extend calls.**
   It came with the same option, and [Testing step 11](#testing) checks that their error stays as it is.
6. **One of the 108 edited lines could change what a call does with a reply.**
   A wrong default or a wrong form of test would send a reply down another path, or change the error that a call raises.
   Guard: a run of every REST call with 3,759 replies, in which no reply that the current code reads changed its path or error type. [Measurements](#measurements)
   [Testing step 4](#testing) repeats the check for the complete error objects that the recordings show.
7. **Orphan cleanup can detach a different volume's valid LUN.**
   The cleanup takes every failed volume lookup for a missing volume, as in the current code, and stays so until ADR 0011 ([decision 20](#20-td_plugin_jdssc_zombie_cleanup_failed_volume_check_left_to_adr_0011)).
   The driver acts on `False` and can delete the target after detaching its last LUN.
   Stage 2 must add no reply to those: its hook keeps the two tests of the current code, so a 500 whose `error` is a number still goes to the next host.
   That resend rests on a `TypeError` that the tests raise, so a later change of the hook can remove it unnoticed. [Failover finding](#bug_plugin_jdssc_rest_proxy_skips_next_host_on_numeric_error) · [Testing step 15](#testing)

## Affected systems and files
[Affected_systems_and_files](#affected-systems-and-files)

**Table 3 — Affected systems** · `tbl_systems_affected`

| System | Effect of this document | Where |
|---|---|---|
| jdssc REST layer | Reads every field of the error object with a default, names the HTTP code in a general error, raises an OS error or the error of a reply that is not JSON once the resends are spent, where the last attempt met it, and takes code 200 for a target attach | Stages 1 and 2 |
| jdssc driver and commands | Existing handlers receive more jdssc errors. Some continue or run cleanup ([risk 2](#risks), [kisoofs_plugin_jdssc_driver_handlers_go_on_after_jdssc_error](#kisoofs_plugin_jdssc_driver_handlers_go_on_after_jdssc_error)). After stage 2, the five command handlers that exit with status 4 for a communication failure exit with status 1 for an OS error or a reply that is not JSON ([risk 1](#risks)) | — |
| Proxmox plugin | Sees the command's exit status and output, including success when a handler suppresses a failure | — |
| JovianDSS appliance | Keeping failover is a requirement. Stage 2 sends each request as often as the current code, including a volume lookup on the next host ([risk 7](#risks)) | — |
| Packaging | The changelog names the change | Stage 3 |
| Not affected | The REST endpoints and request formats, the names and options of the jdssc commands, and the plugin's Perl code and configuration | |

**Table 4 — Affected files** · `tbl_files_affected`

| File | Change | Stage |
|---|---|---|
| `jdssc/jdssc/jovian_common/rest.py` | Add `_error_field`, read every field of the error object through it in 33 calls, name the HTTP code in `_general_error`, and take code 200 in `attach_target_vol` | 1 |
| `jdssc/jdssc/jovian_common/rest_proxy.py` | Note an OS error or the error of a reply that is not JSON in each attempt of the request loop, raise the one of the last attempt after the last round, and read the hook's `errno` and `message` with `get` | 2 |
| `jdssc/jdssc/jovian_common/exception.py` | Add `JDSSResponseDecodeException` | 2 |
| `debian/changelog` | Record stages 1 and 2 | 3 |

## Testing
[Testing](#testing)

1. **A failed reply without an error object** ([bug_plugin_jdssc_rest_failed_reply_without_error_object_raises_python_error](#bug_plugin_jdssc_rest_failed_reply_without_error_object_raises_python_error)).
   Sent through the proxy with code 500 and `"error": null`, `is_pool_exists`, `is_lun` and `is_target` return `False`, as in the current code.
   The other 57 REST calls raise `JDSSException` or a subclass, and none raises a Python error.
   The message of a general error names the request and code 500.
   Handed to a call directly, without the proxy, the same reply gives the same result.
2. **An error object without `errno`** ([bug_plugin_jdssc_rest_error_object_without_errno_raises_key_error](#bug_plugin_jdssc_rest_error_object_without_errno_raises_key_error)).
   A snapshot delete answered with code 500, class `opene.storage.zfs.zfs.ZfsOeError` and no `errno` raises `JDSSException`.
   The recordings show this reply for a snapshot delete under the path of a dataset.
3. **An error object without `class`** ([bug_plugin_jdssc_rest_error_object_without_class_raises_key_error](#bug_plugin_jdssc_rest_error_object_without_class_raises_key_error)).
   The REST call `delete_target` answered 401 with only `message` and `url`, as JovianDSS 2 answers, raises `JDSSException` with the appliance's message.
   [Testing step 16](#testing) checks what the command reports for that reply.
   A share read answered 500 with only `message` and `url`, as during the share comment fault, does the same.
4. **Recognised error replies** ([rule_plugin_jdssc_rest_recognised_error_reply_keeps_its_exception](#rule_plugin_jdssc_rest_recognised_error_reply_keeps_its_exception)).
   For recognised failure replies delivered to a REST call, check that it returns the same result or raises the same exception type as today.
   In particular, `is_target_lun` returns `False` on 404, and `delete_lun` returns normally on a 500 with the message `Zfs resource: Pool-0/v not found in this collection.`
   The cases are a missing resource with `errno` 1, a 404 `ItemNotFoundError` and a 409 conflict.
   They also include a busy dataset with `errno` 1000, an existing snapshot with `errno` 5 and a 400 validation error.
5. **A GET without data** ([rule_plugin_jdssc_rest_proxy_resends_as_today](#rule_plugin_jdssc_rest_proxy_resends_as_today)).
   A GET answered 200 with `"data": null` and `"error": null` is still sent again to the next host.
   It ends as a communication failure once every round is spent.
6. **An OS error reply** ([bug_plugin_jdssc_rest_proxy_os_error_reply_ends_as_communication_failure](#bug_plugin_jdssc_rest_proxy_os_error_reply_ends_as_communication_failure), [decision 3](#3-td_plugin_jdssc_rest_os_error_reply_resends_kept)).
   A create answered 500 with class `opene.tools.scstadmin.ScstAdminError` on every attempt reaches the appliance as often as in the current code.
   It then raises `JDSSOSException` with the appliance's message.
   An `exceptions.OSError` reply without `errno` does the same.
   `is_lun` answered that way on every attempt raises `JDSSOSException` as well, since the proxy raises before the check can return `False`.
   With two hosts, an OS error reply from the host where the request starts and a refused connection from the other, the request raises `JDSSCommunicationFailure`, as in the current code ([decision 14](#14-td_plugin_jdssc_rest_proxy_error_of_last_attempt_raised)).
   In the other order it raises `JDSSOSException`.
7. **Driver handling of a failed reply with a null error** ([risk 2](#risks), [decision 13](#13-td_plugin_jdssc_driver_handlers_after_jdssc_error_left_as_they_are)).
   A disk delete whose detach gets such a reply logs the warning of `_delete_volume` and deletes the zvol, and jdssc exits with status 0.
   Each handler of [kisoofs_plugin_jdssc_driver_handlers_go_on_after_jdssc_error](#kisoofs_plugin_jdssc_driver_handlers_go_on_after_jdssc_error) does with such a reply what it does in the current code with a failed reply that carries an error object.
   The step takes the caller's result, the requests sent and what is left on the appliance.
   A return value alone does not show whether a snapshot was deleted, or whether a target that existed before is still there.
8. **A success code** ([impl_plugin_jdssc_rest_target_attach_codes_200_and_201_accepted](#impl_plugin_jdssc_rest_target_attach_codes_200_and_201_accepted), [impl_plugin_jdssc_rest_unexpected_success_code_reported_as_jdssc_error](#impl_plugin_jdssc_rest_unexpected_success_code_reported_as_jdssc_error), [decision 2](#2-td_plugin_jdssc_rest_success_code_kept_where_spec_and_appliance_agree)).
   An attach answered 200 with a JSON body and `"data": null` succeeds after one POST, and the driver then reads the LUN from the appliance.
   An attach answered 201 with the LUN succeeds, and the driver takes the `scsi_id` from the reply.
   If every POST returns an empty 200, the proxy exhausts its retries and raises `JDSSResponseDecodeException`. [Decision 15](#15-td_plugin_jdssc_rest_target_attach_empty_200_reply_not_accepted)
   If the first POST attached the LUN and its retry returns 409 “volume already used”, the driver must confirm the attachment on the requested target and LUN and return its SCSI ID after two POSTs.
   Each of the other seven calls of Table 2, answered with a success code other than 204 that it does not take, raises a jdssc error that names the code.
9. **jdssc against JovianDSS 2** ([gap_lab_jdssc_against_jovian_dss_2](#gap_lab_jdssc_against_jovian_dss_2)).
   On the lab appliance of JovianDSS 2, send a target delete through jdssc with the storage's Basic login.
   Record the reply and the error that jdssc raises.
   A Python error, or a reply other than the recorded 401, leaves the gap open.
10. **An OS error that passes on a later attempt** ([rule_plugin_jdssc_rest_proxy_resends_as_today](#rule_plugin_jdssc_rest_proxy_resends_as_today)).
    A create answered with an OS error on its first attempt and with 201 on its second succeeds, as in the current code.
    If a volume read gets an OS error from the first host and an ordinary HTTP 500 from the second, the caller must receive the second error and its message.
11. **An empty error object in the extend calls** ([rule_plugin_jdssc_rest_recognised_error_reply_keeps_its_exception](#rule_plugin_jdssc_rest_recognised_error_reply_keeps_its_exception)).
    `extend_lun` and `extend_nas_volume` answered 500 with `"error": {}` raise a general error, as in the current code.
12. **A reply that is not JSON** ([bug_plugin_jdssc_rest_proxy_reply_not_json_ends_as_communication_failure](#bug_plugin_jdssc_rest_proxy_reply_not_json_ends_as_communication_failure), [decision 9](#9-td_plugin_jdssc_rest_proxy_reply_not_json_kept_like_os_error)).
    A request answered 502 with an HTML page on every attempt reaches the appliance as often as in the current code.
    It then raises `JDSSResponseDecodeException` with the request and the start of the page.
    With an OS error reply from one host and an HTML page from another, the call raises the error of the host that the last attempt went to ([decision 14](#14-td_plugin_jdssc_rest_proxy_error_of_last_attempt_raised)).
    A 502 HTML page that a connection failure follows, within the same attempt or in a later one, ends in `JDSSCommunicationFailure`, as in the current code.
    A 401 reply whose body is `401 unauthorized` still ends jdssc with status 1.
13. **A null field** ([impl_plugin_jdssc_rest_general_error_names_http_code](#impl_plugin_jdssc_rest_general_error_names_http_code)).
    A 500 reply whose `class`, `errno` and `message` are null raises a general error whose class and reason read "Unknown".
    [Decision 19](#19-td_plugin_jdssc_rest_error_message_of_wrong_type_left_as_it_is) covers numeric messages, and [Testing step 16](#testing) checks one at the command boundary.
14. **No longer a step: a 204 reply.** [Decision 10](#10-td_plugin_jdssc_rest_no_content_reply_left_as_it_is) leaves it as it is.
    The text of the general error that `create_lun` and `create_share` raise for it changes with [impl_plugin_jdssc_rest_general_error_names_http_code](#impl_plugin_jdssc_rest_general_error_names_http_code).
    No step checks that text, since the recordings show code 204 for deletes only ([What the recordings show](#what-the-recordings-show)).
15. **A volume lookup whose first host answers with a numeric `error`** ([rule_plugin_jdssc_rest_proxy_resends_as_today](#rule_plugin_jdssc_rest_proxy_resends_as_today), [failover finding](#bug_plugin_jdssc_rest_proxy_skips_next_host_on_numeric_error), [decision 20](#20-td_plugin_jdssc_zombie_cleanup_failed_volume_check_left_to_adr_0011)).
    With two hosts, the first host returns HTTP 500 with `{"error":5}` to the lookup of `is_lun`, and the second host returns HTTP 200 for a volume that exists.
    The lookup must reach the second host, and `is_lun` returns `True`.
    The run of the target cleanup with that reply is out of the scope of this document.
    The cleanup starts in `targets delete` by a random draw, in one call of a hundred, so the step cannot start it. [driver.py:851–852](../../jdssc/jdssc/jovian_common/driver.py#L851-L852)
    ADR 0011 has to address that run, with the cleanup as the command of its stage 2: another volume on the target's last LUN, no DELETE of that LUN or target, and both still present afterward. [Related documents](#related-documents)
16. **Rejected deletion of an empty target** ([kisoofs_plugin_jdssc_targets_delete_reports_success_with_empty_target_remaining](#kisoofs_plugin_jdssc_targets_delete_reports_success_with_empty_target_remaining), [decision 21](#21-td_plugin_jdssc_targets_delete_result_after_rejected_target_delete_left_to_adr_0011)).
    After a successful detach and an empty LUN list, reject the final target DELETE with a 401 whose error object contains only `message` and `url`.
    Repeat the case with a 500 containing `{"error":{"message":5}}`.
    In each run the LUN is detached and the empty target remains.
    The current CLI exits 1 and the prototype exits 0 for each reply, with a warning in the log.
    Status 0 with the warning is the result to expect until ADR 0011 decides ([decision 21](#21-td_plugin_jdssc_targets_delete_result_after_rejected_target_delete_left_to_adr_0011)).

These cases do not show how often either release sends a failed reply without an error object or an OS error reply. [Evidence gaps](#evidence-gaps)
The recordings hold replies that are not JSON for names with an encoded slash, and for a rejected login on JovianDSS 1. [What the recordings show](#what-the-recordings-show)

## Related documents
[Related_documents](#related-documents)

- ADR 0011, on iSCSI targets left empty after a target prefix change, relies on this document.
  Its stage 1 sends the target delete of a disk delete through `_detach_target_volume`, which passes a Python error on.
  With this document, a reply without an error object there gives the warning of its risk 2, in place of stopping the delete.
  The planned order puts this document first.
  [Decision 20](#20-td_plugin_jdssc_zombie_cleanup_failed_volume_check_left_to_adr_0011) leaves the check of the target cleanup for a missing backing volume to ADR 0011.
  ADR 0011 has to address the run of the cleanup after a volume lookup that the first of two hosts answers with a numeric `error` as well, since [Testing step 15](#testing) checks the lookup alone.
  [Decision 21](#21-td_plugin_jdssc_targets_delete_result_after_rejected_target_delete_left_to_adr_0011) leaves to it what `targets delete` reports after a rejected delete of an empty target, a case that ADR 0011 does not name yet and has to address. [Future work: the result of targets delete with an empty target left](#future-work-the-result-of-targets-delete-with-an-empty-target-left)
- The JWT authentication design shares this document's number by [decision 1](#1-td_adr_record_number_0010_shared_with_jwt_design). [JWT authentication design](https://github.com/open-e/JovianDSS-Proxmox/blob/adefebdc941053df84ff0ce25347cb6adaca8b95/docs/design/0010-jwt-rest-authentication-design.md)
  Its token login decides whether jdssc reaches the replies of JovianDSS 2. [gap_lab_jdssc_against_jovian_dss_2](#gap_lab_jdssc_against_jovian_dss_2)
- The issue on a failed reply without an error object describes the first finding and its effect on ADR 0011. [Issue](../issues/jdssc-failed-reply-without-error-object.md)
- Review finding F-16 brought the resend of a GET without data, which stage 2 keeps. [Review finding F-16](../issues/code-review-4e6281d.md#f-16-rest-failover-retry-window-cut-below-joviandss-vip-failover-time)
- The recordings of the appliance's REST API hold the reply shapes. [jdss-rest-api-spec](https://github.com/open-e/jdss-rest-api-spec/tree/d10f693da89b3f0f25790bd275859ecdf69acf2a/empirical)
- pve-testing runs this document's lab steps. Its registry of names holds this document's names as of 2026-12-18, and takes no more ([decision 7](#7-td_adr_names_imported_per_record_in_place_of_registry)). [pve-testing registry](https://github.com/open-e/pve-testing/blob/1ca90ba/issues/README.md)
- The consistency review of this document and the spec raised questions 12 to 18. [Consistency review](../issues/code-review-adr-0010-and-adr-spec-consistency.md)
- A later run of the prototype widened question 13 and raised question 19. [Verification](../issues/adr-0010-rest-exception-handling-review.md#verification-against-914d727)
- A review of this document for inconsistency weighed the open questions, and led to decisions 13, 15, 16 and 19. [Review of inconsistencies and open questions](../issues/code-review-adr-0010-inconsistencies-and-open-questions.md)
- A comparison of the current CLI and the prototype records the two regressions behind decisions [20](#20-td_plugin_jdssc_zombie_cleanup_failed_volume_check_left_to_adr_0011) and [21](#21-td_plugin_jdssc_targets_delete_result_after_rejected_target_delete_left_to_adr_0011), and the mixed replies used in Testing steps 8 and 10. [Verification against c8462ee](../issues/adr-0010-rest-exception-handling-review.md#verification-against-c8462ee)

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

### Future work: the result of targets delete with an empty target left
[Future_work_the_result_of_targets_delete_with_an_empty_target_left](#future-work-the-result-of-targets-delete-with-an-empty-target-left)

The fault is [kisoofs_plugin_jdssc_targets_delete_reports_success_with_empty_target_remaining](#kisoofs_plugin_jdssc_targets_delete_reports_success_with_empty_target_remaining), which [decision 21](#21-td_plugin_jdssc_targets_delete_result_after_rejected_target_delete_left_to_adr_0011) leaves to ADR 0011.
ADR 0011 follows this document, and does not name `targets delete` yet, so it has to address the case.
It decides what the command reports when the delete of the empty target is rejected: status 0 with a warning, as with stage 1, or a failure.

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
- 2026-12-19 — The user asked for a diff of each option, and for the kind `diff_`. [Decision 11](#11-td_adr_code_segments_named_diff_after_what_they_show)
- 2026-12-21 — The user replaced the registry of names with a list of imported names in each record, and renamed Relationship to other designs. [Decision 7](#7-td_adr_names_imported_per_record_in_place_of_registry)
- 2026-12-21 — The user chose to read each field of the error object with a default, and asked for the full list of edits. [Decision 8](#8-td_plugin_jdssc_rest_error_fields_defaulted_in_each_call)
- 2026-12-21 — The user asked that a reply that is not JSON be kept through the resends as an OS error is. [Decision 9](#9-td_plugin_jdssc_rest_proxy_reply_not_json_kept_like_os_error)
- 2026-12-21 — Runs of every REST call with 3,759 replies tested the chosen options. [Measurements](#measurements)
- 2026-12-21 — The recordings showed the success codes that jdssc expects, and a specification that documents 200 for a target attach. [What the recordings show](#what-the-recordings-show)
- 2026-12-21 — The user closed questions 2 and 10, and asked that a target attach take 200 as well. [Decision 2](#2-td_plugin_jdssc_rest_success_code_kept_where_spec_and_appliance_agree)
- 2026-12-22 — The user made the success code case an implementation item of stage 1, after the items that cover it. [impl_plugin_jdssc_rest_unexpected_success_code_reported_as_jdssc_error](#impl_plugin_jdssc_rest_unexpected_success_code_reported_as_jdssc_error)
- 2026-12-22 — The user left a 204 reply out of the findings, as no request of these calls records that code. [Decision 10](#10-td_plugin_jdssc_rest_no_content_reply_left_as_it_is)
- 2026-12-22 — A consistency review of this document and the spec corrected counts and wording, and raised questions 12 to 18. [Consistency review](../issues/code-review-adr-0010-and-adr-spec-consistency.md)
- 2026-12-22 — The follow-up reproduced the driver outcomes in question 13 and the non-text error message in question 19. [Verification](../issues/adr-0010-rest-exception-handling-review.md#verification-against-914d727)
- 2026-12-23 — A review of this document for inconsistency corrected statements that disagreed, and the agent closed questions 13, 15, 16 and 19 at the user's request. [Review of inconsistencies and open questions](../issues/code-review-adr-0010-inconsistencies-and-open-questions.md)
- 2026-12-23 — Simulated replies reproduced two regressions in the proposed patches and raised questions 20 and 21. [Verification against c8462ee](../issues/adr-0010-rest-exception-handling-review.md#verification-against-c8462ee)
- 2026-12-23 — The user narrowed question 12 to the failed reply without an error object, and decided that its crash is a bug of jdssc. [Decision 12](#12-td_plugin_jdssc_rest_failed_reply_without_error_object_is_a_bug)
- 2026-12-23 — The user decided that the last attempt of the last round gives the error that the proxy raises after the resends. [Decision 14](#14-td_plugin_jdssc_rest_proxy_error_of_last_attempt_raised)
- 2026-12-23 — The user left dropped names to the git history, as out of the scope of this project. [Decision 17](#17-td_adr_dropped_names_left_to_git_history)
- 2026-12-23 — The user kept the whole change in the item diffs of this document. [Decision 18](#18-td_adr_item_diffs_hold_whole_change_in_this_record)
- 2026-12-23 — The user left the guard of the target cleanup to ADR 0011, and the hook of stage 2 keeps the resend of the current code. [Decision 20](#20-td_plugin_jdssc_zombie_cleanup_failed_volume_check_left_to_adr_0011)
- 2026-12-23 — The user saw the result of `targets delete` after a rejected target delete as a matter of ADR 0011, and the bug became a known issue left to it. [Decision 21](#21-td_plugin_jdssc_targets_delete_result_after_rejected_target_delete_left_to_adr_0011)
- 2026-12-23 — After a review of this document, the user left the run of the cleanup of Testing step 15 to ADR 0011, and asked for a reference to the `targets delete` case under Future work. [Decision 20](#20-td_plugin_jdssc_zombie_cleanup_failed_volume_check_left_to_adr_0011), [Decision 21](#21-td_plugin_jdssc_targets_delete_result_after_rejected_target_delete_left_to_adr_0011)

## Appendix
[Appendix](#appendix)

### Bugs
[Bugs](#bugs)

The first six findings describe the current REST client and proxy.
The last describes a regression reproduced with the hook of stage 2 as first proposed.

#### bug_plugin_jdssc_rest_failed_reply_without_error_object_raises_python_error

##### Where

- `_general_error`, [rest.py:115–130](../../jdssc/jdssc/jovian_common/rest.py#L115-L130), which builds the error of almost every failed request.
- Forty more lines that test `'message' in resp['error']` or `'class' in resp.get('error', {})`, such as [rest.py:469](../../jdssc/jdssc/jovian_common/rest.py#L469), [rest.py:588](../../jdssc/jdssc/jovian_common/rest.py#L588) and [rest.py:1848](../../jdssc/jdssc/jovian_common/rest.py#L1848).

##### What happens

For a reply with a failure code and `"error": null`, `_general_error` calls `get` on `None` and raises `AttributeError`.
Those of the other lines that no test of the error object guards raise `TypeError`.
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

At code 500, 57 of the 60 calls raise a Python error.
At code 404 it is 43, since 14 more calls answer a 404 before they read the error object.
The handlers of the driver, the commands and the plugin do not run, and jdssc exits with status 1 and a traceback.

##### Evidence

Code reading, and a run of every call through the proxy ([Measurements](#measurements)).
The [issue](../issues/jdssc-failed-reply-without-error-object.md) shows the effect on a disk delete.
No recording shows such a reply ([gap_jdss_rest_failed_reply_without_error_object](#gap_jdss_rest_failed_reply_without_error_object)).
The fault is a bug all the same, since jdssc must not crash on a reply ([decision 12](#12-td_plugin_jdssc_rest_failed_reply_without_error_object_is_a_bug)).

##### Found by

The full code review of v1.0.0, dated 2026-07-28, found it first, in four calls that index `resp["error"]` without a check ([D10](../issues/code-review-v1.0.0-full.md#d10-medium--none-unsafe-rest-error-handling)).
The review does not name who ran it, or which model.
Claude Opus 5.5 (`claude-opus-5-5`), as a subagent checking ADR 0011 against the code, found it in `_general_error` on 2026-12-17.
ADR 0011 was then numbered 0010.
The [issue](../issues/jdssc-failed-reply-without-error-object.md) records that finding.

##### Assigned to

[impl_plugin_jdssc_rest_error_field_reads_given_defaults](#impl_plugin_jdssc_rest_error_field_reads_given_defaults) and [impl_plugin_jdssc_rest_general_error_names_http_code](#impl_plugin_jdssc_rest_general_error_names_http_code), stage 1.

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

[impl_plugin_jdssc_rest_error_field_reads_given_defaults](#impl_plugin_jdssc_rest_error_field_reads_given_defaults), stage 1, which reads `errno` with a default.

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

[impl_plugin_jdssc_rest_error_field_reads_given_defaults](#impl_plugin_jdssc_rest_error_field_reads_given_defaults), stage 1, which reads `class` with a default.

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
The code expects the reply all the same, since the hook names both classes. [rest_proxy.py:310–322](../../jdssc/jdssc/jovian_common/rest_proxy.py#L310-L322)
That makes the fault a bug without a recorded reply ([decision 12](#12-td_plugin_jdssc_rest_failed_reply_without_error_object_is_a_bug)).

##### Found by

The full code review of v1.0.0, dated 2026-07-28, found it as [D1](../issues/code-review-v1.0.0-full.md#d1-high--transport-retriesmasks-genuine-storage-errors).
The review does not name who ran it, or which model.
Claude Opus 5.5 (`claude-opus-5-5`) found it again on 2026-12-17, in its scan of every REST call.

##### Assigned to

[impl_plugin_jdssc_rest_proxy_os_error_raised_after_resends](#impl_plugin_jdssc_rest_proxy_os_error_raised_after_resends), stage 2.
The item closes the fault where the last attempt of the last round meets the reply ([decision 14](#14-td_plugin_jdssc_rest_proxy_error_of_last_attempt_raised)).

##### Supersedes

`bug_plugin_jdssc_rest_proxy_os_error_reply_sent_again_as_communication_failure`, which held this fault and the resends as one bug until 2026-12-18.
This document fixes the error that the caller sees, and [decision 3](#3-td_plugin_jdssc_rest_os_error_reply_resends_kept) keeps the resends, so each got a name of its own.

#### bug_plugin_jdssc_rest_proxy_reply_not_json_ends_as_communication_failure

##### Where

- `_send_with_retry` and `_send`, [rest_proxy.py:252–292](../../jdssc/jdssc/jovian_common/rest_proxy.py#L252-L292), which send a request again when its reply is not JSON, up to five times in all.
- The branch of the request loop for `json.JSONDecodeError`, [rest_proxy.py:192–195](../../jdssc/jdssc/jovian_common/rest_proxy.py#L192-L195).

##### What happens

`_send` cannot decode the body, and `_send_with_retry` sends the request again, up to five times in all.
The loop then drops the decode error and goes on with the next host.
Once every round is spent, it raises `JDSSCommunicationFailure`, whose message says that no host responded.
A plain-text 401 other than `401 unauthorized` takes the same path.
The diagram shows a request whose every reply is an HTML page.

```mermaid
sequenceDiagram
    participant C as REST call in rest.py
    participant R as request, the loop of the proxy
    participant W as _send_with_retry
    participant S as _send
    participant A as Appliance
    C->>R: request
    loop each of 17 rounds, by default
        loop each host
            R->>W: send to the host
            loop up to 5 times
                W->>S: send
                S->>A: the request
                A-->>S: 502, an HTML page
                S--xW: json.loads raises JSONDecodeError
            end
            W--xR: the last JSONDecodeError
            Note over R: the loop logs the error, drops it, and goes on with the next host
        end
        Note over R: sleeps 3 seconds
    end
    R--xC: raises JDSSCommunicationFailure
```

##### Effect

The caller sees a communication failure, though a host answered, and the body of the answer is lost.
With the defaults, a request whose every reply is not JSON is sent 85 times to each host before the error.

##### Evidence

Code reading, and a run of the request loop with two hosts and two rounds ([Measurements](#measurements)).
The recordings hold failed replies whose body is not JSON, for names with an encoded slash ([What the recordings show](#what-the-recordings-show)).

##### Found by

Andrei Perepiolkin, on 2026-12-21, while choosing the options of this document, asked that the error of such a reply be kept as the OS error is.
The [issue](../issues/jdssc-failed-reply-without-error-object.md) had described the path on 2026-12-17, and review finding [D11](../issues/code-review-v1.0.0-full.md#d11-medium--transport-retry-semantics-resend-non-idempotent-requests) its resends, without calling the lost reply a fault.

##### Assigned to

[impl_plugin_jdssc_rest_proxy_reply_not_json_raised_after_resends](#impl_plugin_jdssc_rest_proxy_reply_not_json_raised_after_resends), stage 2.
The item closes the fault where the last attempt of the last round ends with the reply ([decision 14](#14-td_plugin_jdssc_rest_proxy_error_of_last_attempt_raised)).

#### bug_plugin_jdssc_rest_proxy_skips_next_host_on_numeric_error

##### Where

- The stage 2 change to `_handle_500`, as first proposed: the hook returned for an `error` that is not an object. [Verification against c8462ee](../issues/adr-0010-rest-exception-handling-review.md#verification-against-c8462ee) · [Current hook](../../jdssc/jdssc/jovian_common/rest_proxy.py#L310-L322)
- `is_lun` and its caller `_delete_zombie_targets`. [Volume lookup](../../jdssc/jdssc/jovian_common/rest.py#L295-L299) · [Orphan cleanup](../../jdssc/jdssc/jovian_common/driver.py#L1136-L1157)

##### What happens

Orphan cleanup finds another volume on the target's last LUN and asks whether its backing volume exists.
On HTTP 500 with `{"error":5}`, the current hook raises `TypeError` and the request loop tries the next host.
A hook that returns for an `error` that is not an object, as stage 2 first proposed, hands the 500 to `is_lun`, which returns `False`.
The diagram shows the difference when the second host can confirm that the volume exists.

```mermaid
sequenceDiagram
    participant C as Orphan cleanup
    participant R as jdssc REST client and proxy
    participant A as First host
    participant B as Second host
    C->>R: Check the backing volume
    R->>A: GET volume
    A-->>R: HTTP 500, numeric error member
    alt Current code
        R->>B: GET volume
        B-->>R: HTTP 200, volume exists
        R-->>C: True
    else Hook as first proposed
        R-->>C: False
        C->>R: Detach the LUN, then delete the empty target
    end
```

##### Effect

With such a hook, the cleanup disconnects another volume and deletes its target when that was its last LUN.
The backing volume remains.

##### Evidence

In the simulated two-host run, both the current CLI and stage 1 made two volume reads and sent no DELETE.
Adding stage 2 as first proposed reduced the volume reads to one and triggered both DELETEs. [Verification against c8462ee](../issues/adr-0010-rest-exception-handling-review.md#verification-against-c8462ee)
With the hook that keeps the two tests of the current code, a simulation of the cleanup made two volume reads again and sent no DELETE. [Measurements](#measurements)

##### Found by

The driver review identified the existing cleanup behavior when `is_lun` returns `False`. [Finding E-08](../issues/code-review-jdssc-error-handling-and-adr-0010.md#e-08-three-probe-calls-answer-absent-for-any-failed-reply)
Codex (GPT-6, `gpt-6`) reproduced the change in failover on 2026-12-23 by comparing the current CLI with the prototype. [Verification](../issues/adr-0010-rest-exception-handling-review.md#verification-against-c8462ee)

##### Assigned to

[impl_plugin_jdssc_rest_proxy_os_error_raised_after_resends](#impl_plugin_jdssc_rest_proxy_os_error_raised_after_resends), stage 2, whose hook keeps the two tests of the current code ([decision 20](#20-td_plugin_jdssc_zombie_cleanup_failed_volume_check_left_to_adr_0011)).

### Code segments
[Code_segments](#code-segments)

The first six segments show the core of each option, as a diff against the current code with ten lines of context.
Each applies alone, and the 184 unit tests of jdssc pass with it.
The last five are the diffs of the implementation items, the whole change of stages 1 and 2, with three lines of context.
Each applies after the one before it, and the 184 unit tests of jdssc pass after each.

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
The helper, and two of the 34 functions that read a field: `_general_error` and `create_snapshot`.
The diffs of stage 1 hold the whole change.

```diff
--- a/jdssc/jdssc/jovian_common/rest.py
+++ b/jdssc/jdssc/jovian_common/rest.py
@@ -105,28 +105,40 @@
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
+        A failed reply may carry no error object, or one without the field,
+        or the field may be null.
+        """
+        error = resp.get('error')
+        if not isinstance(error, dict) or error.get(key) is None:
+            return default
+        return error[key]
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
@@ -1056,24 +1068,24 @@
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
The loop notes an OS error, or the error of a reply that is not JSON, in each attempt, and raises the one of the last attempt after the last round.
The new exception class is in the diff, and the change of the hook is left out.

```diff
--- a/jdssc/jdssc/jovian_common/exception.py
+++ b/jdssc/jdssc/jovian_common/exception.py
@@ -294,16 +294,26 @@
 
 class JDSSOSException(JDSSException):
     """Storage internal system error"""
 
     def __init__(self, res):
         self.message = ("JDSS internal system error %(res)s." %
                         {'res': res})
         super().__init__(self.message)
 
 
+class JDSSResponseDecodeException(JDSSException):
+    """Storage answered with a reply that is not JSON"""
+
+    def __init__(self, request, reply):
+        self.message = ("JDSS REST request %(request)s got a reply that is "
+                        "not JSON: %(reply)r." % {'request': request,
+                                                  'reply': reply[:200]})
+        super().__init__(self.message)
+
+
 class JDSSResourceExhausted(JDSSException):
     """No space left on the device"""
 
     def __init__(self):
         self.message = "JDSS Not enoung free space."
         super().__init__(self.message)
--- a/jdssc/jdssc/jovian_common/rest_proxy.py
+++ b/jdssc/jdssc/jovian_common/rest_proxy.py
@@ -149,23 +149,25 @@
         self.active_host = (self.active_host + 1) % len(self.hosts)
 
     def request(self, request_method, req, json_data=None, apiv=4):
         """Send request to the specific url.
 
         :param request_method: GET, POST, DELETE
         :param req: where to send
         :param json_data: data
         """
         out = None
+        last_error = None
         for i in range(self.request_send_cycle_attempts):
 
             for i in range(len(self.hosts)):
+                last_error = None
                 try:
                     addr = "%(base)s%(req)s" % {
                         'base': self._get_base_url(apiv),
                         'req': req}
                     # LOG.debug("Sending %(t)s to %(addr)s data %(data)s",
                     #          {'t': request_method,
                     #           'addr': addr,
                     #           'data': json_data})
                     r = None
                     if json_data is not None:
@@ -184,20 +186,28 @@
                     # TODO: provide proper handling of ssl certificate error
                     exit(1)
 
                 except requests.exceptions.ConnectionError as conerr:
                     LOG.debug("Connection error %(cerr)s", {'cerr': conerr})
                     self._next_host()
                     continue
 
                 except json.JSONDecodeError as decodeerr:
                     LOG.debug("Decode error %(derr)s", {'derr': decodeerr})
+                    last_error = jexc.JDSSResponseDecodeException(
+                        req, decodeerr.doc)
+                    self._next_host()
+                    continue
+
+                except jexc.JDSSOSException as oserr:
+                    LOG.debug("OS error %(oserr)s", {'oserr': oserr.message})
+                    last_error = oserr
                     self._next_host()
                     continue
 
                 except Exception as gerr:
                     LOG.debug("Request sending Error %(gerr)s",
                               {'gerr': str(gerr)})
                     self._next_host()
                     continue
 
                 # LOG.debug("Geting %(data)s from %(t)s to %(addr)s",
@@ -224,20 +234,22 @@
                             LOG.debug("GET %(addr)s returned no data, "
                                       "retrying", {'addr': addr})
                             self._next_host()
                             continue
 
                 return out
 
             # Sleep between retry rounds; 0 retries without sleeping.
             if self.request_send_cycle_delay:
                 time.sleep(self.request_send_cycle_delay)
+        if last_error is not None:
+            raise last_error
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

#### diff_plugin_jdssc_rest_error_field_reads_given_defaults

Diff of [impl_plugin_jdssc_rest_error_field_reads_given_defaults](#impl_plugin_jdssc_rest_error_field_reads_given_defaults), stage 1.
`_error_field`, and the 108 rewritten lines of 33 calls; `_general_error` is in the next diff.
The diff applies to the current code.

```diff
--- a/jdssc/jdssc/jovian_common/rest.py
+++ b/jdssc/jdssc/jovian_common/rest.py
@@ -112,6 +112,18 @@
         self.message_vip_allowed_portals_not_supported = (
             re.compile((r"^Additional properties are not allowed \('vip_allowed_portals' was unexpected\)$")))
 
+    @staticmethod
+    def _error_field(resp, key, default=None):
+        """Return a field of the error object of a reply, or default.
+
+        A failed reply may carry no error object, or one without the field,
+        or the field may be null.
+        """
+        error = resp.get('error')
+        if not isinstance(error, dict) or error.get(key) is None:
+            return default
+        return error[key]
+
     def _general_error(self, url, resp):
         reason = "Request %s failure" % url
         LOG.debug("error resp %s", resp)
@@ -241,16 +253,16 @@
             return
 
         if "error" in resp and resp["error"] is not None:
-            if "errno" in resp['error']:
-                if resp["error"]["errno"] == str(5):
+            if self._error_field(resp, 'errno') is not None:
+                if self._error_field(resp, 'errno') == str(5):
                     self._general_error(req, resp)
-            if "message" in resp["error"]:
-                if self.no_space_left.match(resp["error"]["message"]):
+            if self._error_field(resp, 'message') is not None:
+                if self.no_space_left.match(self._error_field(resp, 'message', '')):
                     raise jexc.JDSSResourceExhausted
                 if self.resource_already_exists_msg.match(
-                        resp["error"]["message"]):
+                        self._error_field(resp, 'message', '')):
                     raise jexc.JDSSVolumeExistsException(volume_name)
-                if self.dataset_exists_msg.match(resp["error"]["message"]):
+                if self.dataset_exists_msg.match(self._error_field(resp, 'message', '')):
                     raise jexc.JDSSDatasetExistsException(volume_name)
         self._general_error(req, resp)
 
@@ -348,8 +360,8 @@
             return resp['data']
 
         if resp['error']:
-            if 'message' in resp['error']:
-                if self.resource_dne_msg.match(resp['error']['message']):
+            if self._error_field(resp, 'message') is not None:
+                if self.resource_dne_msg.match(self._error_field(resp, 'message', '')):
                     raise jexc.JDSSResourceNotFoundException(res=volume_name)
 
         self._general_error(req, resp)
@@ -377,17 +389,17 @@
 
         if 'code' in resp and 'error' in resp:
             if resp["code"] == 500 and resp["error"] is not None:
-                if 'errno' in resp['error']:
-                    if resp["error"]["errno"] == 1:
+                if self._error_field(resp, 'errno') is not None:
+                    if self._error_field(resp, 'errno') == 1:
                         raise jexc.JDSSResourceNotFoundException(
                             res=volume_name)
-                    elif resp["error"]["errno"] == 13:
-                        if 'class' in resp['error']:
+                    elif self._error_field(resp, 'errno') == 13:
+                        if self._error_field(resp, 'class') is not None:
                             if self.class_cfg_parser_error.match(
-                                    resp['error']['class']):
-                                if 'message' in resp['error']:
+                                    self._error_field(resp, 'class', '')):
+                                if self._error_field(resp, 'message') is not None:
                                     raise jexc.JDSSCfgParserException(
-                                        resp['error']['message'])
+                                        self._error_field(resp, 'message'))
                                 else:
                                     raise jexc.JDSSCfgParserException(
                                         "Unknown cfg error")
@@ -427,7 +439,7 @@
 
         if resp["code"] == 500:
             if resp["error"] is not None:
-                if resp["error"]["errno"] == 1:
+                if self._error_field(resp, 'errno') == 1:
                     raise jexc.JDSSResourceNotFoundException(
                         res=volume_name)
         self._general_error(req, resp)
@@ -466,47 +478,47 @@
 
         # Handle "does not exist" case
         if resp["code"] == 500:
-            if 'message' in resp['error']:
-                if self.resource_dne_msg.match(resp['error']['message']):
+            if self._error_field(resp, 'message') is not None:
+                if self.resource_dne_msg.match(self._error_field(resp, 'message', '')):
                     LOG.debug("volume %s do not exists, delition success",
                               volume_name)
                     return
 
         # Handle volume busy
         if resp["code"] == 500 and resp["error"]:
-            if 'message' in resp['error'] and \
-               'class' in resp['error']:
+            if self._error_field(resp, 'message') is not None and \
+               self._error_field(resp, 'class') is not None:
                 if (self.resource_has_clones_msg.match(
-                        resp['error']['message']) and
+                        self._error_field(resp, 'message', '')) and
                    (self.resource_has_clones_class.match(
-                        resp['error']['class']) or
+                        self._error_field(resp, 'class', '')) or
                    self.resource_has_clones2_class.match(
-                        resp['error']['class']))):
+                        self._error_field(resp, 'class', '')))):
                     LOG.warning("volume %s is busy", volume_name)
                     raise jexc.JDSSResourceIsBusyException(res=volume_name)
                 if (self.resource_has_snapshots_msg.match(
-                        resp['error']['message']) and
+                        self._error_field(resp, 'message', '')) and
                    self.zfs_cmd_error_class.match(
-                        resp['error']['class'])):
+                        self._error_field(resp, 'class', ''))):
                     LOG.warning("volume %s is busy", volume_name)
                     raise jexc.JDSSResourceIsBusyException(res=volume_name)
         if 'error' in resp and resp["error"] is not None:
-            if 'message' in resp['error'] and \
-               'class' in resp['error']:
+            if self._error_field(resp, 'message') is not None and \
+               self._error_field(resp, 'class') is not None:
                 if (self.resource_has_clones_msg.match(
-                        resp['error']['message']) and
+                        self._error_field(resp, 'message', '')) and
                    (self.resource_has_clones_class.match(
-                        resp['error']['class']) or
+                        self._error_field(resp, 'class', '')) or
                    self.resource_has_clones2_class.match(
-                        resp['error']['class']))):
+                        self._error_field(resp, 'class', '')))):
                     LOG.warning("volume %s is busy", volume_name)
                     raise jexc.JDSSResourceIsBusyException(res=volume_name)
 
         if resp.get("code") == 500 and resp.get("error") is not None:
-            if resp["error"].get("errno") == 13:
-                if 'class' in resp["error"] and \
-                        self.class_cfg_parser_error.match(resp["error"]["class"]):
-                    msg = resp["error"].get("message", "Unknown cfg error")
+            if self._error_field(resp, "errno") == 13:
+                if self._error_field(resp, 'class') is not None and \
+                        self.class_cfg_parser_error.match(self._error_field(resp, 'class', '')):
+                    msg = self._error_field(resp, "message", "Unknown cfg error")
                     raise jexc.JDSSCfgParserException(msg)
 
         self._general_error(req, resp)
@@ -585,9 +597,9 @@
             raise jexc.JDSSResourceExistsException(res=target_name)
 
         if 'error' in resp:
-            if 'message' in resp['error']:
+            if self._error_field(resp, 'message') is not None:
                 if self.message_vip_allowed_portals_not_supported.match(
-                        resp['error']['message']):
+                        self._error_field(resp, 'message', '')):
                     raise jexc.JDSSOutdated("VIP Restriction")
         self._general_error(req, resp)
 
@@ -613,7 +625,7 @@
 
         not_found_err = "opene.exceptions.ItemNotFoundError"
         if (resp["code"] == 404) or \
-                (resp["error"]["class"] == not_found_err):
+                (self._error_field(resp, 'class') == not_found_err):
             raise jexc.JDSSResourceNotFoundException(res=target_name)
 
         self._general_error(req, resp)
@@ -990,16 +1002,16 @@
             return resp["data"]
 
         if resp["error"]:
-            if ('class' in resp["error"] and
+            if (self._error_field(resp, 'class') is not None and
                     self.class_item_conflict_error.match(
-                        resp['error']['class']) and
-                    'message' in resp["error"] and
+                        self._error_field(resp, 'class', '')) and
+                    self._error_field(resp, 'message') is not None and
                     self.message_volume_already_used.match(
-                        resp['error']['message'])):
+                        self._error_field(resp, 'message', ''))):
                 raise jexc.JDSSResourceIsBusyException(lun_name)
 
-        if "message" in resp["error"]:
-            if self.no_space_left.match(resp["error"]["message"]):
+        if self._error_field(resp, 'message') is not None:
+            if self.no_space_left.match(self._error_field(resp, 'message', '')):
                 raise jexc.JDSSResourceExhausted
 
         if resp['code'] == 409:
@@ -1063,10 +1075,10 @@
 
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
 
@@ -1107,16 +1119,16 @@
 
         if resp["code"] == 500:
             if resp["error"]:
-                if (resp["error"]["errno"] == 100 and
-                        ('message' in resp["error"])):
-                    if self.dataset_exists_msg.match(resp['error']['message']):
+                if (self._error_field(resp, 'errno') == 100 and
+                        (self._error_field(resp, 'message') is not None)):
+                    if self.dataset_exists_msg.match(self._error_field(resp, 'message', '')):
                         raise jexc.JDSSVolumeExistsException(volume_name)
-                if resp["error"]["errno"] == 1:
+                if self._error_field(resp, 'errno') == 1:
                     raise jexc.JDSSResourceNotFoundException(
                         res="%(vol)s@%(snap)s" % {'vol': original_vol_name,
                                                   'snap': snapshot_name})
-            if "message" in resp["error"]:
-                if self.no_space_left.match(resp["error"]["message"]):
+            if self._error_field(resp, 'message') is not None:
+                if self.no_space_left.match(self._error_field(resp, 'message', '')):
                     raise jexc.JDSSResourceExhausted
 
         self._general_error(req, resp)
@@ -1168,11 +1180,11 @@
 
         if resp["code"] == 500:
             if resp["error"]:
-                if resp["error"]["errno"] == 1000:
+                if self._error_field(resp, 'errno') == 1000:
                     raise jexc.JDSSSnapshotIsBusyException(
                         snapshot=snapshot_name)
-            if 'message' in resp['error']:
-                if self.resource_dne_msg.match(resp['error']['message']):
+            if self._error_field(resp, 'message') is not None:
+                if self.resource_dne_msg.match(self._error_field(resp, 'message', '')):
                     raise jexc.JDSSResourceNotFoundException(snapshot_name)
         self._general_error(req, resp)
 
@@ -1189,8 +1201,8 @@
             return resp["data"]
 
         if resp['code'] == 500:
-            if 'message' in resp['error']:
-                if self.resource_dne_msg.match(resp['error']['message']):
+            if self._error_field(resp, 'message') is not None:
+                if self.resource_dne_msg.match(self._error_field(resp, 'message', '')):
                     raise jexc.JDSSResourceNotFoundException(volume_name)
 
         self._general_error(req, resp)
@@ -1237,8 +1249,8 @@
             return resp["data"]["entries"]
 
         if resp['code'] == 500:
-            if 'message' in resp['error']:
-                if self.resource_dne_msg.match(resp['error']['message']):
+            if self._error_field(resp, 'message') is not None:
+                if self.resource_dne_msg.match(self._error_field(resp, 'message', '')):
                     raise jexc.JDSSResourceNotFoundException(volume_name)
 
         self._general_error(req, resp)
@@ -1276,8 +1288,8 @@
             return resp["data"]
 
         if resp['code'] == 500:
-            if 'message' in resp['error']:
-                if self.resource_dne_msg.match(resp['error']['message']):
+            if self._error_field(resp, 'message') is not None:
+                if self.resource_dne_msg.match(self._error_field(resp, 'message', '')):
                     raise jexc.JDSSResourceNotFoundException(volume_name)
 
         self._general_error(req, resp)
@@ -1344,8 +1356,8 @@
             return resp["data"]
 
         if resp['code'] == 500:
-            if 'message' in resp['error']:
-                if self.resource_dne_msg.match(resp['error']['message']):
+            if self._error_field(resp, 'message') is not None:
+                if self.resource_dne_msg.match(self._error_field(resp, 'message', '')):
                     raise jexc.JDSSResourceNotFoundException(volume_name)
 
         self._general_error(req, resp)
@@ -1383,8 +1395,8 @@
             return resp["data"]
 
         if resp['code'] == 500:
-            if 'message' in resp['error']:
-                if self.resource_dne_msg.match(resp['error']['message']):
+            if self._error_field(resp, 'message') is not None:
+                if self.resource_dne_msg.match(self._error_field(resp, 'message', '')):
                     raise jexc.JDSSResourceNotFoundException(volume_name)
 
         self._general_error(req, resp)
@@ -1479,11 +1491,11 @@
             return resp["data"]["entries"]
 
         if resp['error']:
-            if 'message' in resp['error']:
-                if self.resource_dne_msg.match(resp['error']['message']):
+            if self._error_field(resp, 'message') is not None:
+                if self.resource_dne_msg.match(self._error_field(resp, 'message', '')):
                     raise jexc.JDSSResourceNotFoundException(res=vname)
-            if 'class' in resp['error']:
-                if self.class_item_not_found_error.match(resp['error']['class']):
+            if self._error_field(resp, 'class') is not None:
+                if self.class_item_not_found_error.match(self._error_field(resp, 'class', '')):
                     raise jexc.JDSSResourceNotFoundException(res=vname)
 
         self._general_error(req, resp)
@@ -1533,8 +1545,8 @@
             return resp["data"]["entries"]
 
         if resp['error']:
-            if 'message' in resp['error']:
-                if self.resource_dne_msg.match(resp['error']['message']):
+            if self._error_field(resp, 'message') is not None:
+                if self.resource_dne_msg.match(self._error_field(resp, 'message', '')):
                     raise jexc.JDSSResourceNotFoundException(res=vname)
 
         self._general_error(req, resp)
@@ -1609,8 +1621,8 @@
         if not resp["error"] and resp["code"] == 200:
             return resp["data"]
 
-        if ("class" in resp['error'] and
-                self.class_item_not_found_error.match(resp['error']['class'])):
+        if (self._error_field(resp, 'class') is not None and
+                self.class_item_not_found_error.match(self._error_field(resp, 'class', ''))):
             raise jexc.JDSSResourceNotFoundException(res="pool %s" % self.pool)
         self._general_error(req, resp)
 
@@ -1640,7 +1652,7 @@
 
         if resp["code"] == 500:
             if resp["error"]:
-                if resp["error"]["errno"] == 1:
+                if self._error_field(resp, 'errno') == 1:
                     raise jexc.JDSSResourceNotFoundException(
                         res="%(vol)s@%(snap)s" % {'vol': volume_name,
                                                   'snap': snapshot_name})
@@ -1683,8 +1695,8 @@
         if not resp["error"] and resp["code"] == 200:
             return resp['data']
         if resp['error']:
-            if 'message' in resp['error']:
-                if self.resource_dne_msg.match(resp['error']['message']):
+            if self._error_field(resp, 'message') is not None:
+                if self.resource_dne_msg.match(self._error_field(resp, 'message', '')):
                     raise jexc.JDSSResourceNotFoundException(res=nas_volume)
         self._general_error(req, resp)
 
@@ -1728,16 +1740,16 @@
             return resp["data"]
 
         if "error" in resp and resp["error"] is not None:
-            if "message" in resp["error"]:
-                if self.no_space_left.match(resp["error"]["message"]):
+            if self._error_field(resp, 'message') is not None:
+                if self.no_space_left.match(self._error_field(resp, 'message', '')):
                     raise jexc.JDSSResourceExhausted
-                if self.dataset_exists_msg.match(resp["error"]["message"]):
+                if self.dataset_exists_msg.match(self._error_field(resp, 'message', '')):
                     raise jexc.JDSSVolumeExistsException(volume_name)
                 if self.resource_already_exists_msg.match(
-                        resp["error"]["message"]):
+                        self._error_field(resp, 'message', '')):
                     raise jexc.JDSSVolumeExistsException(volume_name)
                 if self.message_dataset_do_not_exist.match(
-                        resp['error']['message']):
+                        self._error_field(resp, 'message', '')):
                     raise jexc.JDSSPoolNotFoundException(self.pool)
 
         self._general_error(req, resp)
@@ -1765,7 +1777,7 @@
 
         not_found_err = "opene.exceptions.ItemNotFoundError"
         if (resp["code"] == 404) or \
-                (resp["error"]["class"] == not_found_err):
+                (self._error_field(resp, 'class') == not_found_err):
             raise jexc.JDSSResourceNotFoundException(res=volume_name)
 
         self._general_error(req, resp)
@@ -1782,7 +1794,7 @@
 
         not_found_err = "opene.exceptions.ItemNotFoundError"
         if (resp["code"] == 404) or \
-                (resp["error"]["class"] == not_found_err):
+                (self._error_field(resp, 'class') == not_found_err):
             raise jexc.JDSSResourceNotFoundException(res=share)
 
         self._general_error(req, resp)
@@ -1828,7 +1840,7 @@
 
         if resp["code"] == 409:
             if resp["error"]:
-                if resp["error"].get("errno") == 1:
+                if self._error_field(resp, "errno") == 1:
                     raise jexc.JDSSResourceExistsException(
                         res=share_name)
         if resp['code'] == 201:
@@ -1845,10 +1857,10 @@
 
         if resp['code'] == 204:
             return
-        if (('class' in resp.get('error', {})) and
-                ('message' in resp.get('error', {}))):
-            if (self.class_werkzeug_notfound.match(resp['error']['class']) and
-                    self.message_share_not_exists_msg.match(resp['error']['message'])):
+        if ((self._error_field(resp, 'class') is not None) and
+                (self._error_field(resp, 'message') is not None)):
+            if (self.class_werkzeug_notfound.match(self._error_field(resp, 'class', '')) and
+                    self.message_share_not_exists_msg.match(self._error_field(resp, 'message', ''))):
                 raise jexc.JDSSResourceNotFoundException(sharename)
 
         self._general_error(req, resp)
@@ -1878,10 +1890,10 @@
 
         if resp["code"] == 500:
             if resp["error"]:
-                if resp["error"].get("errno") == 5:
+                if self._error_field(resp, "errno") == 5:
                     raise jexc.JDSSSnapshotExistsException(
                         snapshot_name, dataset_name)
-                if resp["error"].get("errno") == 1:
+                if self._error_field(resp, "errno") == 1:
                     raise jexc.JDSSResourceNotFoundException(
                         res=dataset_name)
 
@@ -1913,11 +1925,11 @@
 
         if resp["code"] == 500:
             if resp["error"]:
-                if resp["error"].get("errno") == 1000:
+                if self._error_field(resp, "errno") == 1000:
                     raise jexc.JDSSSnapshotIsBusyException(
                         snapshot=snapshot_name)
-            if 'message' in resp.get('error', {}):
-                if self.resource_dne_msg.match(resp['error']['message']):
+            if self._error_field(resp, 'message') is not None:
+                if self.resource_dne_msg.match(self._error_field(resp, 'message', '')):
                     raise jexc.JDSSResourceNotFoundException(snapshot_name)
 
         self._general_error(req, resp)
@@ -1945,8 +1957,8 @@
             return resp["data"]
 
         if resp['code'] == 500:
-            if 'message' in resp.get('error', {}):
-                if self.resource_dne_msg.match(resp['error']['message']):
+            if self._error_field(resp, 'message') is not None:
+                if self.resource_dne_msg.match(self._error_field(resp, 'message', '')):
                     raise jexc.JDSSResourceNotFoundException(dataset_name)
 
         self._general_error(req, resp)
@@ -1968,8 +1980,8 @@
             return resp["data"]
 
         if resp['code'] == 500:
-            if 'message' in resp.get('error', {}):
-                if self.resource_dne_msg.match(resp['error']['message']):
+            if self._error_field(resp, 'message') is not None:
+                if self.resource_dne_msg.match(self._error_field(resp, 'message', '')):
                     raise jexc.JDSSResourceNotFoundException(dataset_name)
 
         self._general_error(req, resp)
@@ -2013,17 +2025,17 @@
 
         if resp["code"] == 500:
             if resp["error"]:
-                if 'message' in resp["error"]:
+                if self._error_field(resp, 'message') is not None:
                     if self.dataset_exists_msg.match(
-                            resp['error']['message']):
+                            self._error_field(resp, 'message', '')):
                         raise jexc.JDSSResourceExistsException(clone_name)
                     if self.resource_dne_msg.match(
-                            resp['error']['message']):
+                            self._error_field(resp, 'message', '')):
                         raise jexc.JDSSResourceNotFoundException(
                             res="%(vol)s@%(snap)s" % {
                                 'vol': dataset_name,
                                 'snap': snapshot_name})
-                    if self.no_space_left.match(resp["error"]["message"]):
+                    if self.no_space_left.match(self._error_field(resp, 'message', '')):
                         raise jexc.JDSSResourceExhausted
 
         self._general_error(req, resp)
@@ -2063,13 +2075,13 @@
             return
 
         if resp["code"] == 500:
-            if 'message' in resp.get('error', {}):
-                if self.resource_dne_msg.match(resp['error']['message']):
+            if self._error_field(resp, 'message') is not None:
+                if self.resource_dne_msg.match(self._error_field(resp, 'message', '')):
                     raise jexc.JDSSResourceNotFoundException(clone_name)
-        if (('class' in resp.get('error', {})) and
-                ('message' in resp.get('error', {}))):
-            if (self.class_werkzeug_notfound.match(resp['error']['class']) and
-                    self.message_clone_not_exists_msg.match(resp['error']['message'])):
+        if ((self._error_field(resp, 'class') is not None) and
+                (self._error_field(resp, 'message') is not None)):
+            if (self.class_werkzeug_notfound.match(self._error_field(resp, 'class', '')) and
+                    self.message_clone_not_exists_msg.match(self._error_field(resp, 'message', ''))):
                 raise jexc.JDSSResourceNotFoundException(clone_name)
         self._general_error(req, resp)
 
@@ -2095,8 +2107,8 @@
             return resp["data"]
 
         if resp['code'] == 500:
-            if 'message' in resp.get('error', {}):
-                if self.resource_dne_msg.match(resp['error']['message']):
+            if self._error_field(resp, 'message') is not None:
+                if self.resource_dne_msg.match(self._error_field(resp, 'message', '')):
                     raise jexc.JDSSResourceNotFoundException(
                         "%(vol)s@%(snap)s" % {
                             'vol': dataset_name,
```

#### diff_plugin_jdssc_rest_general_error_names_http_code

Diff of [impl_plugin_jdssc_rest_general_error_names_http_code](#impl_plugin_jdssc_rest_general_error_names_http_code), stage 1.
`_general_error` reads the reply through `_error_field`, and names the HTTP code.
The diff applies after the one above.

```diff
--- a/jdssc/jdssc/jovian_common/rest.py
+++ b/jdssc/jdssc/jovian_common/rest.py
@@ -125,20 +125,15 @@
         return error[key]
 
     def _general_error(self, url, resp):
-        reason = "Request %s failure" % url
         LOG.debug("error resp %s", resp)
-        if 'error' in resp:
 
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
+        reason = (reason % {
+            'url': url,
+            'code': resp.get('code', 'Unknown'),
+            'eclass': self._error_field(resp, 'class', 'Unknown'),
+            'message': self._error_field(resp, 'message', 'Unknown')})
         raise jexc.JDSSException(reason=reason)
 
     def get_active_host(self):
```

#### diff_plugin_jdssc_rest_target_attach_codes_200_and_201_accepted

Diff of [impl_plugin_jdssc_rest_target_attach_codes_200_and_201_accepted](#impl_plugin_jdssc_rest_target_attach_codes_200_and_201_accepted), stage 1.
`attach_target_vol` takes code 200 as a success, as well as 201.
The diff applies after the one above, and to the current code too.

```diff
--- a/jdssc/jdssc/jovian_common/rest.py
+++ b/jdssc/jdssc/jovian_common/rest.py
@@ -993,7 +993,9 @@
 
         resp = self.rproxy.pool_request('POST', req, json_data=jbody)
 
-        if not resp["error"] and resp["code"] == 201:
+        # The appliance answers 201 with the LUN; its documentation says
+        # 200 and no data. Take both as success.
+        if not resp["error"] and resp["code"] in (200, 201):
             return resp["data"]
 
         if resp["error"]:
```

#### diff_plugin_jdssc_rest_proxy_os_error_raised_after_resends_loop_and_hook

Diff of [impl_plugin_jdssc_rest_proxy_os_error_raised_after_resends](#impl_plugin_jdssc_rest_proxy_os_error_raised_after_resends), stage 2.
The loop notes an OS error in each attempt and raises the one of the last attempt after the last round, and the hook keeps its two tests and reads `errno` and `message` with `get`.
The diff applies after stage 1.

```diff
--- a/jdssc/jdssc/jovian_common/rest_proxy.py
+++ b/jdssc/jdssc/jovian_common/rest_proxy.py
@@ -156,9 +156,11 @@
         :param json_data: data
         """
         out = None
+        last_error = None
         for i in range(self.request_send_cycle_attempts):
 
             for i in range(len(self.hosts)):
+                last_error = None
                 try:
                     addr = "%(base)s%(req)s" % {
                         'base': self._get_base_url(apiv),
@@ -194,6 +196,12 @@
                     self._next_host()
                     continue
 
+                except jexc.JDSSOSException as oserr:
+                    LOG.debug("OS error %(oserr)s", {'oserr': oserr.message})
+                    last_error = oserr
+                    self._next_host()
+                    continue
+
                 except Exception as gerr:
                     LOG.debug("Request sending Error %(gerr)s",
                               {'gerr': str(gerr)})
@@ -231,6 +239,8 @@
             # Sleep between retry rounds; 0 retries without sleeping.
             if self.request_send_cycle_delay:
                 time.sleep(self.request_send_cycle_delay)
+        if last_error is not None:
+            raise last_error
         raise jexc.JDSSCommunicationFailure(self.hosts, req)
 
     def pool_request(self, request_method, req, json_data=None, apiv=4):
@@ -307,19 +317,15 @@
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
+        # The two tests stay as they were: an error that is a number raises
+        # TypeError here, and the request loop then moves to the next host.
+        if error and "class" in error and error["class"] in (
+                "opene.tools.scstadmin.ScstAdminError", "exceptions.OSError"):
+            LOG.debug("%(cls)s %(code)s %(msg)s",
+                      {'cls': error["class"], 'code': error.get("errno"),
+                       'msg': error.get("message")})
+            raise jexc.JDSSOSException(
+                _(error.get("message") or error["class"]))
 
     def get_active_host(self):
         """Return address of currently used host."""
```

#### diff_plugin_jdssc_rest_proxy_reply_not_json_raised_after_resends

Diff of [impl_plugin_jdssc_rest_proxy_reply_not_json_raised_after_resends](#impl_plugin_jdssc_rest_proxy_reply_not_json_raised_after_resends), stage 2.
The new exception class, and the branch of the loop that notes the error of a reply that is not JSON as that of the attempt.
The diff applies after the one above.

```diff
--- a/jdssc/jdssc/jovian_common/exception.py
+++ b/jdssc/jdssc/jovian_common/exception.py
@@ -301,6 +301,16 @@
         super().__init__(self.message)
 
 
+class JDSSResponseDecodeException(JDSSException):
+    """Storage answered with a reply that is not JSON"""
+
+    def __init__(self, request, reply):
+        self.message = ("JDSS REST request %(request)s got a reply that is "
+                        "not JSON: %(reply)r." % {'request': request,
+                                                  'reply': reply[:200]})
+        super().__init__(self.message)
+
+
 class JDSSResourceExhausted(JDSSException):
     """No space left on the device"""
 
--- a/jdssc/jdssc/jovian_common/rest_proxy.py
+++ b/jdssc/jdssc/jovian_common/rest_proxy.py
@@ -193,6 +193,8 @@
 
                 except json.JSONDecodeError as decodeerr:
                     LOG.debug("Decode error %(derr)s", {'derr': decodeerr})
+                    last_error = jexc.JDSSResponseDecodeException(
+                        req, decodeerr.doc)
                     self._next_host()
                     continue
 
```

### Evidence
[Evidence](#evidence-7)

**Table 5 — Evidence sources** · `tbl_evidence_sources`

| Source | What it is | Use |
|---|---|---|
| Code reading | `rest.py`, `rest_proxy.py`, the driver, the commands and the plugin at the current code | where each reply is read, and who handles the result |
| Runs through the proxy | every REST call of the current code and of a prototype of stages 1 and 2, sent through the real proxy with a fake connection, with 3,759 replies each | which calls raise a Python error for each reply, and how often a request is sent |
| API recordings | the REST replies of JovianDSS 1 and 2, recorded with hurl, at commit `d10f693` of jdss-rest-api-spec | which error objects the appliance sends, and which fields they lack |
| API specification | the Open-E documentation of the REST API, `v4/` of the same repository at the same commit, whose codes each recording quotes in its `Company spec` line | which success codes and which data a request is documented to answer |
| Share comment fault report | the report of the fault on JovianDSS 2, in the same repository | the replies to share requests once the fault is present |
| Issue on a failed reply without an error object | the first finding, with its effect on a disk delete of ADR 0011 | the effect on a disk delete |

The recordings win over the comments in the code when the two disagree.
Where the specification and the recordings disagree on a success code, jdssc takes both ([decision 2](#2-td_plugin_jdssc_rest_success_code_kept_where_spec_and_appliance_agree)).
The runs show what the code does with a reply, not whether the appliance sends it.

### Evidence gaps
[Evidence_gaps](#evidence-gaps)

#### gap_jdss_rest_failed_reply_without_error_object

| | |
|---|---|
| Kind | a situation never recorded |
| Situation | a reply with a failure code and a JSON body whose `error` is null or missing |
| Why it matters | [bug_plugin_jdssc_rest_failed_reply_without_error_object_raises_python_error](#bug_plugin_jdssc_rest_failed_reply_without_error_object_raises_python_error) rests on code reading and a simulated reply, and so does Testing step 1 |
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

**Table 6 — Names and IDs** · `tbl_id_sources`

| Names and IDs | Meaning | Source |
|---|---|---|
| `bug_`, `kisoofs_`, `gap_`, `rule_`, `impl_`, `aopt_`, `diff_`, `td_`, `tbl_`, question numbers | Findings, known issues out of scope, evidence gaps, requirements, work items, options, code segments, decisions, tables and questions | This document; no name comes from another record ([Imported names](#imported-names)) |
| F-16 | Review finding on the REST retries | [Review of commit 4e6281d](../issues/code-review-4e6281d.md#f-16-rest-failover-retry-window-cut-below-joviandss-vip-failover-time) |
| D1, D10, D11 | Findings of the full code review of v1.0.0 | [Full code review of v1.0.0](../issues/code-review-v1.0.0-full.md) |
| Issue 10 | Entry of the issue list, on the activation retries | [ISSUES.md](../issues/ISSUES.md#issue-10-activation-retry-ladder-retries-non-retryable-errors) |
| E-08 | Review finding on the three probe calls that answer absent for any failed reply | [Code review of the error handling of jdssc](../issues/code-review-jdssc-error-handling-and-adr-0010.md#e-08-three-probe-calls-answer-absent-for-any-failed-reply) |
| E-19 | Review finding on the plain `Exception` that the driver raises | [Code review of the error handling of jdssc](../issues/code-review-jdssc-error-handling-and-adr-0010.md#e-19-the-driver-turns-jdssc-errors-into-plain-exception-at-ten-places) |
| C-06, C-07, C-08, C-11, C-13, C-14, C-24 | Findings of the consistency review of this document and the spec | [Consistency review](../issues/code-review-adr-0010-and-adr-spec-consistency.md) |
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
The graph shows a volume list whose request ends in an error.

```mermaid
flowchart TD
    L["list in volumes.py: catches JDSSCommunicationFailure only"] --> D["list_volumes in driver.py"]
    D --> P["_list_all_pages, then get_volumes_page in rest.py"]
    P -->|"JDSSCommunicationFailure"| F["list_volumes raises it again"]
    F --> H["list: logs its own message, and exits with status 4"]
    P -->|"any other jdssc error"| X["list_volumes logs it, and raises a plain Exception"]
    X -.->|"Exception passes the handler of list"| M["main of jdssc: traceback and status 1"]
```

##### Effect

A volume list that fails with a jdssc error ends in a traceback and status 1, past the handlers of the commands.

##### Evidence

Code reading.

##### Found by

Claude Opus 5.5 (`claude-opus-5-5`), on 2026-12-18, by code reading while it weighed risk 1 of stage 2.

##### Why out of scope

The fault is in the driver, and this document changes only the REST layer (priority 5, [Decision](#decision)).

##### Left to

Nobody yet: no record takes it.
Review finding [E-19](../issues/code-review-jdssc-error-handling-and-adr-0010.md#e-19-the-driver-turns-jdssc-errors-into-plain-exception-at-ten-places) records the fault, with nine more places of the same kind.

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
It is not an error reply that jdssc misreads, so the options leave it out ([Options considered](#options-considered)).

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

A synthetic 200 reply with an empty object in `data` produced `KeyError` when a call read a missing key. [Measurements](#measurements)
Both appliance releases returned another shape for the target list, with an array as the value of `data`. [JovianDSS 1](https://github.com/open-e/jdss-rest-api-spec/blob/d10f693da89b3f0f25790bd275859ecdf69acf2a/empirical/jdss1/v4/d/pools/+poolname+/san/iscsi/targets/GET-doc#L9-L12), [JovianDSS 2](https://github.com/open-e/jdss-rest-api-spec/blob/d10f693da89b3f0f25790bd275859ecdf69acf2a/empirical/jdss2/v4/d/pools/+poolname+/san/iscsi/targets/GET-doc#L7-L9)
On JovianDSS 1 no query key changed that, `page` and `per_page` included.
`get_targets_page` cannot read `entries` of an array, and raises `TypeError` for it.
Its only caller is `_list_targets`, which the driver does not use. [driver.py:1674–1696](../../jdssc/jdssc/jovian_common/driver.py#L1674-L1696), [driver.py:1698–1702](../../jdssc/jdssc/jovian_common/driver.py#L1698-L1702)
For the other six calls, no recording shows such a reply.

##### Found by

Claude Opus 5.5 (`claude-opus-5-5`), on 2026-12-17, in a scan that answered every REST call with code 200 and data without `entries` or `lun`.
The user asked for the scan.

##### Why out of scope

This document treats error replies, and these are success replies ([Options considered](#options-considered)).

##### Left to

[Future work: success replies without the expected data](#future-work-success-replies-without-the-expected-data).

##### Supersedes

`bug_plugin_jdssc_rest_success_reply_without_expected_data_key_raises_key_error`, a bug until 2026-12-18, when this document left success replies out of scope.

#### kisoofs_plugin_jdssc_driver_handlers_go_on_after_jdssc_error

##### Where

`_set_target_credentials`, [driver.py:1903–1910](../../jdssc/jdssc/jovian_common/driver.py#L1903-L1910).
`_delete_snapshot` and `_find_snapshot_parent`, [driver.py:910–922](../../jdssc/jdssc/jovian_common/driver.py#L910-L922), [driver.py:2975–2977](../../jdssc/jdssc/jovian_common/driver.py#L2975-L2977).
`unpublish_nas_snapshot`, [driver.py:2429–2442](../../jdssc/jdssc/jovian_common/driver.py#L2429-L2442).
`create_cloned_volume`, [driver.py:727–740](../../jdssc/jdssc/jovian_common/driver.py#L727-L740).

##### What happens

Each handler catches a jdssc error of a REST call and goes on.
`_set_target_credentials` deletes the target after a failed create of a CHAP user, also where the target existed before and holds another disk.
`_find_snapshot_parent` logs a snapshot list that cannot be read and finds no parent, and `_delete_snapshot` then returns as if the snapshot were gone, and sends no delete.
`unpublish_nas_snapshot` removes the share, and returns normally after ten failed deletes of the clone.
`create_cloned_volume` deletes the new clone after a failed resize, and returns normally.
No jdssc command reaches that resize: the two calls of the clone command pass size 0. [volume.py:173–184](../../jdssc/jdssc/volume.py#L173-L184)

##### Effect

A target that other disks use could be deleted.
A snapshot delete or a NAS unpublish could report success after a failure.
With stage 1, a failed reply without an error object would reach these handlers as well, where it stops jdssc today. [Risk 2](#risks)

##### Evidence

Code reading, and runs of the prototype with code 503 and `"error": null`. [Verification](../issues/adr-0010-rest-exception-handling-review.md#verification-against-914d727)
Each of these four handlers can already take the same path for a failure carrying a complete error object.
The recordings hold failed replies to the requests of three of the handlers: codes 400, 404 and 409 for a create of a CHAP user, and codes 404 and 500 for a snapshot list and for a delete of a NAS clone. [CHAP user create recording](https://github.com/open-e/jdss-rest-api-spec/blob/d10f693da89b3f0f25790bd275859ecdf69acf2a/empirical/jdss1/v4/d/pools/+poolname+/san/iscsi/targets/+targetname+/incoming-users/POST-doc#L3-L5), [Snapshot list recording](https://github.com/open-e/jdss-rest-api-spec/blob/d10f693da89b3f0f25790bd275859ecdf69acf2a/empirical/jdss1/v4/d/pools/+poolname+/volumes/+volumename+/snapshots/GET-doc#L3-L5), [NAS clone delete recording](https://github.com/open-e/jdss-rest-api-spec/blob/d10f693da89b3f0f25790bd275859ecdf69acf2a/empirical/jdss1/v4/d/pools/+poolname+/nas-volumes/+datasetname+/snapshots/+snapshotname+/clones/+clonename+/DELETE-doc#L3-L5)
No run on an appliance has shown these outcomes.

##### Found by

Claude Fable 5.2 (`claude-fable-5-2`), on 2026-12-18, by code reading and runs for the review of the error handling of jdssc. [Handlers that take a jdssc error for success](../issues/code-review-jdssc-error-handling-and-adr-0010.md#1-handlers-that-take-a-jdssc-error-for-success)
Runs of the prototype on 2026-12-22 reproduced the four handlers for a reply without an error object. [Verification](../issues/adr-0010-rest-exception-handling-review.md#verification-against-914d727)

##### Why out of scope

The fault lies in the handlers of the driver and does not depend on how a reply is read, and this document changes only the REST layer (priority 5, [decision 13](#13-td_plugin_jdssc_driver_handlers_after_jdssc_error_left_as_they_are)).

##### Left to

Nobody yet: no record takes it.
The review of the error handling of jdssc records these handlers and three more of the kind: a snapshot list that comes back empty or short, a target delete that reports success with the LUN attached, and the disk delete of risk 2. [Handlers that take a jdssc error for success](../issues/code-review-jdssc-error-handling-and-adr-0010.md#1-handlers-that-take-a-jdssc-error-for-success)

#### kisoofs_plugin_jdssc_targets_delete_reports_success_with_empty_target_remaining

##### Where

- `remove_export` logs a jdssc error of the detach as a warning and returns. [driver.py:845–849](../../jdssc/jdssc/jovian_common/driver.py#L845-L849)
- `_detach_target_volume` detaches the LUN and deletes the target when no LUN is left. [driver.py:1199–1213](../../jdssc/jdssc/jovian_common/driver.py#L1199-L1213)
- `delete_target` reads the reply to the delete of the target. [rest.py:594–619](../../jdssc/jdssc/jovian_common/rest.py#L594-L619)

##### What happens

After a successful LUN detach, the appliance rejects the delete of the empty target.
For a rejection with a complete error object, `delete_target` raises a jdssc error, `remove_export` logs it as a warning, and `targets delete` returns normally.
For a rejection that `delete_target` cannot read, such as a 401 whose error object holds only `message` and `url`, the current code raises `KeyError` on the missing `class`, and the command stops.
With stage 1 that rejection raises `JDSSException` as well, and takes the path of the warning.
The graph shows where the exception becomes a normal return.

```mermaid
flowchart LR
    C["Targets.delete"] --> R["remove_export"]
    R --> D["_detach_target_volume"]
    D --> T["delete_target"]
    T -.->|JDSSException| R
    R -.->|Returns normally| C
```

##### Effect

The command exits 0 with a warning in the log, and the empty target remains.
With stage 1 the exit status changes from 1 to 0 for a rejection that jdssc cannot read today.
The plugin takes the exit status for the result of the command. [Common.pm:1507–1520](../../OpenEJovianDSS/Common.pm#L1507-L1520)

##### Evidence

A CLI run with simulated replies reproduced the change with the 401 error shape recorded on JovianDSS 2.
A second run reproduced it with a synthetic HTTP 500 carrying `{"error":{"message":5}}`. [Verification against c8462ee](../issues/adr-0010-rest-exception-handling-review.md#verification-against-c8462ee)
A run of the detach with the handler of `remove_export` gave the warning for a 500 and a 409 with a complete error object, in the current code and in the prototype alike.
No recording shows a rejected delete of an empty target: the recordings hold codes 204 and 404 for this request.

##### Found by

Codex (GPT-6, `gpt-6`) compared the CLI exit status and remaining target on 2026-12-23. [Verification](../issues/adr-0010-rest-exception-handling-review.md#verification-against-c8462ee)
Claude Fable 5.2 (`claude-fable-5-2`) ran the rejections with a complete error object on the same day.

##### Why out of scope

What a command does and reports when it leaves an empty target is the subject of ADR 0011, and this document changes only how a reply is read (priority 5, [decision 21](#21-td_plugin_jdssc_targets_delete_result_after_rejected_target_delete_left_to_adr_0011)).

##### Left to

ADR 0011, on iSCSI targets left empty after a target prefix change, which follows this document and has to address the case. [Future work: the result of targets delete with an empty target left](#future-work-the-result-of-targets-delete-with-an-empty-target-left)
It does not name `targets delete` yet.
It gives a disk delete whose target delete fails a warning and status 0, and leaves the empty target to the cleanup command of its stage 2.

##### Supersedes

`bug_plugin_jdssc_targets_delete_reports_success_with_empty_target_remaining`, a bug of 2026-12-23, until [decision 21](#21-td_plugin_jdssc_targets_delete_result_after_rejected_target_delete_left_to_adr_0011) left the result of the command to ADR 0011 on the same day.

### Measurements
[Measurements](#measurements)

**Python errors among the 60 REST calls of `rest.py`, for each reply, at the current code and with a prototype of stages 1 and 2.**
Each call was sent through the real proxy with a fake connection, to one host in two rounds.
Earlier runs counted 59 calls.

**Table 7 — Python errors among the REST calls, by reply** · `tbl_python_errors_by_reply`

| Reply | Current code | Prototype |
|---|---|---|
| 500, `"error": null` | 57 | 0 |
| 500, `"error": {}` | 5 | 0 |
| 500, `class` and `message`, no `errno` | 6 | 0 |
| 500, `message` and `url` only | 9 | 0 |
| 401, `message` and `url` only | 3 | 0 |
| 500, `class`, `errno` and `message` null | 24 | 0 |
| 500, class `opene.tools.scstadmin.ScstAdminError` | 0. Each call sent the request in both rounds and raised `JDSSCommunicationFailure` | 0. Each call sent the request in both rounds and raised `JDSSOSException` |
| 502, an HTML page | 0. Each call sent the request five times in each round and raised `JDSSCommunicationFailure` | 0. The same sends, then `JDSSResponseDecodeException` |

A second run sent 3,759 replies to every public method of the REST client.
These are the 60 calls and `get_active_host`, which sends no request and returned its host each time.
They were codes 200, 201 and 204 with five kinds of data, and codes 400, 404, 409 and 500 with error objects.
The error objects combine nine classes, eleven messages and seven `errno` values, with fields left out or null.
Of the 229,299 cases, none that the current code reads without a Python error took another path or raised another type of error.
The text changed in three ways only:
- a general error names the HTTP code;
- a null field reads "Unknown" in place of "None", in 146 cases;
- a 204 reply that `create_lun` or `create_share` does not expect names its code in place of "Request ... failure", in 10 cases.

Of the 2,226 Python errors of the current code, 1,983 became jdssc errors.
The 243 remaining Python errors came from success replies.
220 cases come from code 204, in the 44 calls that do not take it or read the error object first, with five kinds of data each ([decision 10](#10-td_plugin_jdssc_rest_no_content_reply_left_as_it_is)).
23 come from data that lacks what a call reads, or has another shape, which [kisoofs_plugin_jdssc_rest_success_reply_without_expected_data_key_raises_key_error](#kisoofs_plugin_jdssc_rest_success_reply_without_expected_data_key_raises_key_error) describes.
The empty object of that run was made by hand.
The recordings show one such shape, the array that both releases return for the target list, which `get_targets_page` cannot read.
Stage 2 changed no outcome of this run, which held no OS error reply and no reply that is not JSON.
A prototype of [aopt_plugin_jdssc_rest_error_object_completed_in_proxy](#aopt_plugin_jdssc_rest_error_object_completed_in_proxy) raised `JDSSRESTException` in `extend_lun` and `extend_nas_volume` for `"error": {}`, where the current code raises a general error.
A third run gave a 204 reply an `error` field of `None` as well ([decision 10](#10-td_plugin_jdssc_rest_no_content_reply_left_as_it_is)).
On code 204, the Python errors of the 44 calls became returns in 9 calls and jdssc errors in 35, and no other outcome changed.
With the item for a target attach, an attach answered 200 returned its data in all five cases of the run, and no other outcome changed.

**The request loop, with two hosts and two rounds.**
`get_lun` was sent against scripted replies, each request starting at the first host, and the prototype sent each request as often as the current code:
- an OS error on every attempt, also without `errno`, 4 sends: `JDSSOSException` with the appliance's message, where the current code raises `JDSSCommunicationFailure`;
- an HTML page with code 502, or a plain-text 401 other than `401 unauthorized`, on every attempt, 20 sends: `JDSSResponseDecodeException` with the start of the body;
- an OS error from the first host and an HTML page from the second, 12 sends: `JDSSResponseDecodeException`, and in the other order `JDSSOSException`;
- an HTML page from the first host and a refused connection from the second, 12 sends: `JDSSCommunicationFailure`, as in the current code, and in the other order `JDSSResponseDecodeException`;
- an OS error from the first host and a refused connection from the second, 4 sends: `JDSSCommunicationFailure`, as in the current code, and in the other order `JDSSOSException`;
- a refused connection everywhere, 4 sends: `JDSSCommunicationFailure`, as in the current code;
- an HTML page twice and then success, 3 sends: the call returns, as in the current code.

The prototype of these runs is the one of [decision 14](#14-td_plugin_jdssc_rest_proxy_error_of_last_attempt_raised), in which the last attempt of the last round decides, and the last attempt went to the second host.
A request that followed one answered by the second host started there, and its last attempt went to the first host.
The earlier prototype kept an OS error or a reply that is not JSON from any attempt, and put the OS error first.
With it the three mixed sequences ended in `JDSSOSException`, `JDSSResponseDecodeException` and `JDSSOSException`, in either order.

**An OS error that passes on a later attempt.**
The proxy was run alone, with replies of `ScstAdminError` first and 201 after.
The cases were one host with one such reply, and two hosts with one and with five.
In each case the current code and the prototype sent the request as often, and the create succeeded.
A prototype of [aopt_plugin_jdssc_rest_proxy_jdss_errors_passed_through_request_loop](#aopt_plugin_jdssc_rest_proxy_jdss_errors_passed_through_request_loop) raised `JDSSOSException` after the first send in each case.

A later CLI comparison isolated the rejected target DELETE regression to stage 1 and the skipped second-host lookup to stage 2 as first proposed. [Verification against c8462ee](../issues/adr-0010-rest-exception-handling-review.md#verification-against-c8462ee)

**The target cleanup after a failed volume lookup.**
The cleanup was run on one target that holds one LUN of a volume that exists, with the replies to the volume lookup made by hand.
The prototype with the hook of [decision 20](#20-td_plugin_jdssc_zombie_cleanup_failed_volume_check_left_to_adr_0011) gave the result of the current code in each of 14 runs, with as many lookups:

- every lookup answered 200: the LUN stays;
- a 500 whose `error` is the number 5, with one host, and with a second host that answers 200: the lookup is sent again, and the LUN stays;
- a 500 whose `error` is `true`, or a string that holds the word "class": the lookup is sent again, and the LUN stays;
- an OS error reply, with one host and with two, and a refused connection: the lookup is sent again, and the LUN stays;
- a 500 whose `error` is another string, a list or null: one lookup, then the LUN is detached and the target deleted;
- a 503 with `{"error":5}`: one lookup, then the LUN is detached and the target deleted;
- a 500 with an error object of another class, with one host, and with a second host that would answer 200: one lookup, then the LUN is detached and the target deleted.

The last three groups are the fault of the cleanup that ADR 0011 takes.
With the hook as first proposed, the runs of the second and third group ended after one lookup, with the LUN detached and the target deleted.
Run alone with two hosts, of which the first answers a 500 with `{"error":5}` and the second 200, `is_lun` returned `True` after one send to each host, in the current code and with the prototype.
With the hook as first proposed it returned `False` after one send.

### Terms
[Terms](#terms)

**Table 8 — Terms** · `tbl_terms`

| Term | Meaning |
|---|---|
| Error object | the `error` member of the JSON body of a reply. In the recordings it holds `class`, `errno`, `message` and `url`, or some of them |
| Failed reply | a reply with an HTTP code from 300 up |
| jdssc error | `JDSSException` or one of its subclasses |
| Python error | any other exception, such as `AttributeError`, `KeyError` or `TypeError` |
| REST call | a method of the REST client in `rest.py` that sends a request |
| Request loop | the loop of the proxy that sends a request to each host, in rounds, until one answers. [rest_proxy.py:151–234](../../jdssc/jdssc/jovian_common/rest_proxy.py#L151-L234) |
| Round | one pass of the request loop over every host. By default 17 rounds, with 3 seconds after each. [rest_proxy.py:44–45](../../jdssc/jdssc/jovian_common/rest_proxy.py#L44-L45) |
| Attempt | the part of a round that goes to one host: one call of `_send_with_retry`. [rest_proxy.py:252–263](../../jdssc/jdssc/jovian_common/rest_proxy.py#L252-L263) |
| Send | one HTTP request to a host. An attempt holds one send, or up to five where the reply is not JSON |
| OS error reply | a code-500 reply of class `opene.tools.scstadmin.ScstAdminError` or `exceptions.OSError` |
| Share comment fault | the fault of JovianDSS 2 in which a share comment with a newline breaks every later share request |
| Reply that is not JSON | a reply whose body `json.loads` cannot read, such as an HTML error page or plain text |
| Specification | the Open-E documentation of the REST API, kept in jdss-rest-api-spec beside the recordings |

### What "compliant" means
[What_compliant_means](#what-compliant-means)

#### rule_plugin_jdssc_rest_every_error_reply_raises_jdss_exception

| | |
|---|---|
| Requirement | Missing or null error fields alone must not cause a Python error when a REST call reads a failed reply from the proxy. The call returns its recognised result or raises a jdssc error. This preserves normal returns from existence checks and idempotent deletes. [Decision 19](#19-td_plugin_jdssc_rest_error_message_of_wrong_type_left_as_it_is) leaves a message of the wrong type as it is. |
| Checked against | [Measurements](#measurements) and Testing steps 1 to 4, 6 and 13 |

#### rule_plugin_jdssc_rest_recognised_error_reply_keeps_its_exception

| | |
|---|---|
| Requirement | a recognised failure reply delivered to the REST call keeps its normal return value or exception type |
| Checked against | the run with 3,759 replies, in which no reply that the current code reads changed its path or the type of its error ([Measurements](#measurements)), and Testing steps 4 and 11 |

#### rule_plugin_jdssc_rest_proxy_resends_as_today

| | |
|---|---|
| Requirement | Preserve failover and retry counts. Deliver any ordinary HTTP error reply returned by a later host. On retry exhaustion, raise the error of the last attempt of the last round: an OS error, a decode error quoting the start of the body, or a communication failure. [Decision 14](#14-td_plugin_jdssc_rest_proxy_error_of_last_attempt_raised) |
| Checked against | [Measurements](#measurements) and Testing steps 5, 6, 10, 12 and 15. The prototype meets step 15, and the hook as first proposed did not. [Failover finding](#bug_plugin_jdssc_rest_proxy_skips_next_host_on_numeric_error) |
