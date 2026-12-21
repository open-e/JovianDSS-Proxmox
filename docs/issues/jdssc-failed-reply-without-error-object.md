# A failed reply without an error object ends jdssc outside its error handling

**Status** Open.
Found on 2026-12-17 in a review of [ADR 0011](../adr/0011-iscsi-target-left-empty-after-target-prefix-change.md).
Shown from the code at `e8ef4d4` and by a unit-level run with the REST proxy stubbed, not on an appliance.
[ADR 0010](../adr/0010-rest-error-replies-jdssc-does-not-expect.md) proposes the fix: each REST call reads every field of the error object with a default.

jdssc reads the error object of a failed reply without checking that the reply has one.
If the appliance answers with a failure code and no error object, the REST layer raises a Python `AttributeError` or `TypeError` in place of a `JDSSException`.
The driver's handlers catch only `JDSSException`, so such a reply skips them.
jdssc then exits with status 1, and its message names a Python attribute in place of the appliance's code.
No recorded reply has a failure code without an error object, so how often the appliance sends one is unknown.
The appliance is known to send a successful reply with no payload under heavy load ([F-16](code-review-4e6281d.md)).

## What the code does

Line numbers are those of `e8ef4d4`.

`_send` takes the error object from the reply body, and sets it to `None` when the body has none (`jdssc/jdssc/jovian_common/rest_proxy.py:289`).
A reply with code 204 carries no error field, and a body that is not JSON is retried and ends in `JDSSCommunicationFailure` (`rest_proxy.py:192-195`, `:234`).

Two kinds of reader then use that `None` as an object:

- `_general_error` builds the error of almost every failed request (`jdssc/jdssc/jovian_common/rest.py:115-130`).
  It checks `'error' in resp`, which holds when the value is `None`, and then calls `resp['error'].get(...)`.
  The result is `AttributeError: 'NoneType' object has no attribute 'get'`.
  `rest.py` calls it in 57 places.
- Three "not found" checks read `resp["error"]["class"]` whenever the code is not 404.
  The result is `TypeError: 'NoneType' object is not subscriptable`.
  They are in `delete_target` (`rest.py:614-616`), `delete_nas_volume` (`:1766-1768`) and `get_share` (`:1783-1785`).

Other readers check for the object first, such as `rest.py:243`, `:379` and `:505`.

What catches the exception:

- `_delete_volume` catches `JDSSException` around the detach, logs a warning and goes on to the zvol delete (`jdssc/jdssc/jovian_common/driver.py:427-432`).
- `remove_export` catches `JDSSException` around the target detach and logs it (`driver.py:845-849`).
- Any other exception reaches `main` of `jdssc`, which logs it with its traceback and exits with status 1 (`jdssc/bin/jdssc:443-447`).
- The plugin then dies with jdssc's error output (`OpenEJovianDSS/Common.pm:1511-1520`).
  It retries a jdssc call only on a timeout.

## Demonstration

The REST calls were run with `rproxy` replaced by a stub that answers code 500.

| Call | Reply with an error object | Reply without an error object |
|---|---|---|
| `get_lun` | `JDSSException` | `AttributeError` |
| `get_targets` | `JDSSException` | `AttributeError` |
| `get_target_luns` | `JDSSException` | `AttributeError` |
| `detach_target_vol` | `JDSSException` | `AttributeError` |
| `delete_target` | `JDSSException` | `TypeError` |
| `get_target_by_lun_name` | `JDSSException` | `AttributeError` |

A disk delete with a VM group was then run through the real REST layer.
The disk is the last LUN of its target, and one request gets a code-500 reply without an error object.
The second column is the code at `e8ef4d4`, and the third the same code with stage 1 of ADR 0011 applied.

| Request that fails | Today | With ADR 0011 stage 1 |
|---|---|---|
| Target delete | Three target deletes, no warning, zvol deleted, status 0, empty target left | One target delete, `TypeError`, zvol not deleted, status 1 |
| LUN read of the target | `AttributeError`, zvol not deleted, status 1 | `AttributeError`, zvol not deleted, status 1 |
| Zvol check at the start of `delete_volume` | `AttributeError`, zvol not deleted, status 1 | `AttributeError`, zvol not deleted, status 1 |

`remove_export`, with a target delete that gets the same reply, ends in `TypeError`.

## Effect

- A disk delete stops before the zvol delete when the zvol check, the search for its target, the LUN read or the detach gets such a reply.
  The disk stays, and the plugin reports the failure.
- Today the target delete inside a disk delete is the one exception.
  The three-try loop ignores every error, logs nothing and goes on to the zvol delete (`driver.py:1088-1101`).
- An unpublish whose target delete gets such a reply ends with status 1 after the LUN is detached.
  The target stays, empty.
- The message the operator sees names a Python attribute, not the appliance's code or reason.
- Stage 1 of ADR 0011 sends the disk delete through `_detach_target_volume`, the helper that unpublish uses.
  The target delete of a disk delete then behaves like that of unpublish: the delete stops after the detach, the zvol stays, and jdssc exits with status 1.
  Risk 2 and Testing step 12 of ADR 0011 describe only a jdssc error.

## Since when

The unchecked reads come from commit `092c196` (2021-08-09).
Every tagged release contains it, from v0.8.1 on.

## Ways to resolve

1. Read a missing error object as an empty one in `rest.py`.
   `_general_error` takes `resp.get('error') or {}`, and the three "not found" checks read the class only from an object that exists.
   Every such reply then raises a `JDSSException` that names the request and the code, and the driver's handlers apply.
   The change stays inside `rest.py`.

Setting the error object to `{}` in `_send` is no second way.
The retry of a successful GET without a payload checks `out['error'] is None` (`rest_proxy.py:220-223`), and would stop working.

If stage 1 of ADR 0011 lands first, a disk delete loses the protection of the target delete until this is fixed.

## Resolution criteria

A reply with a failure code and no error object makes every request of `rest.py` raise a `JDSSException`.
Unit tests show it for `_general_error` and for the three "not found" checks.
A disk delete whose target delete gets such a reply logs the warning of `_delete_volume` and deletes the zvol.
