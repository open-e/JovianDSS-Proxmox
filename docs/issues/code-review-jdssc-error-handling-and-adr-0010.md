# Code review — jdssc error handling, and ADR 0010 on REST error replies

- **Scope:** two things.
  The record [ADR 0010](../adr/0010-rest-error-replies-jdssc-does-not-expect.md), status Proposed, with its two diffs.
  And the handling of errors in `jdssc/` and in the Perl plugin at `63176f2`, the commit that the record takes as the current code.
- **Text reviewed:** the record as changed on 2026-12-18 at 04:07, 1042 lines, SHA-256 starting `786f1f1f2be764db`.
  The file is not committed, so the line numbers given for the record hold for that text only.
- **Review date:** 2026-12-18.
- **Method:** both diffs were applied with `git apply` to a copy of `63176f2`, called "the prototype" below.
  A harness sent each of the 59 REST calls of `rest.py` through the real proxy for 24 reply shapes, on the current code and on the prototype.
  A fake `requests` adapter stood in for the appliance.
  Scenarios ran the jdssc commands and the driver against a fake appliance that keeps volumes, snapshots and targets in memory.
  The recorded replies of jdss-rest-api-spec at `d10f693` were loaded into a database: 135,351 replies, 64,135 of them with a code from 300 up.
  The record was read against [ADR.spec.md](../adr/ADR.spec.md).
- **Not used:** a live appliance.
  The fake appliance answers what the scenario tells it to, so a run shows what jdssc does with a reply, not that an appliance sends it.
- **Fixes:** none written.
  A "Direction" line is a suggestion that was not tested.
- **IDs:** E-nn is a finding in the code, R-nn a finding in the record.
- **Verdict legend:** CONFIRMED means a run showed the trigger and the wrong outcome.
  READ means the code shows it, and no run was made.
  SUSPECTED means the code path is confirmed, and nothing shows that an appliance sends the reply that starts it.
- **Severity:** *widened by stage 1* is a bug of the current code that stage 1 of the record extends to replies which stop jdssc today.
  *Pre-existing* is a bug of the current code that the record does not change.
  *Record* is a statement of the record that does not hold, or two that disagree.
  *Nit* is a minor point.
- **Other review:** [adr-0010-rest-exception-handling-review.md](adr-0010-rest-exception-handling-review.md) reviews the text of the record before 04:07.
  This review was made apart from it, and [section 9](#9-the-other-review-of-the-record) compares the two.

The measurements of the record hold, and its diffs do what it says.
The record should not be accepted as written, for one reason.
It puts "no regression and no new bug" first, and it assumes that a jdssc error reaches a handler that acts correctly.
Six handlers do not: on a jdssc error they report success, or delete something in use (E-01 to E-06).
Each does so today for a failed reply with a complete error object, so each is a bug of the current code that the record does not list.
Stage 1 adds to them the replies that stop jdssc with a Python error today.

The record looked for replies that raise a Python error.
It did not look for errors that are swallowed, or read as "absent", which is where the other findings of sections 2 to 6 are.

| ID | Finding | Severity | Verdict | Where |
|---|---|---|---|---|
| E-01 | Snapshot delete reports success when the snapshot list cannot be read | widened by stage 1 | CONFIRMED | `driver.py:2975-2977`, `:910-922` |
| E-02 | Snapshot lists come back empty or short with status 0 | widened by stage 1 | CONFIRMED | `driver.py:2761-2763`, `:2822-2824`, `:2916-2917` |
| E-03 | A failed CHAP user create deletes a target that already existed | widened by stage 1 | CONFIRMED | `driver.py:1903-1910`, `:1321-1329` |
| E-04 | NAS snapshot unpublish reports success after ten failed clone deletes | widened by stage 1 | CONFIRMED | `driver.py:2429-2442` |
| E-05 | `targets delete` reports success with the LUN still attached | widened by stage 1 | CONFIRMED | `driver.py:845-849` |
| E-06 | A disk delete deletes the zvol after a failed detach | widened by stage 1 | CONFIRMED | `driver.py:427-432` |
| E-07 | A clone whose resize fails is deleted, and the call returns normally | widened by stage 1 | READ | `driver.py:727-740` |
| E-08 | Three probe calls answer "absent" for any failed reply | pre-existing | CONFIRMED | `rest.py:150-153`, `:297-299`, `:526-537` |
| E-09 | A failed re-activation of a snapshot export deletes the export | pre-existing | CONFIRMED | `driver.py:822-824`, `:2357-2372` |
| E-10 | `volume resize` exits 0 when the new size never shows | pre-existing | CONFIRMED | `volume.py:307-313` |
| E-11 | `volume delete -c` on a busy volume exits 0 and deletes nothing | pre-existing, known as F-08 | CONFIRMED | `driver.py:230-235` |
| E-12 | An error is recognised by `errno` alone, whatever its class | pre-existing | CONFIRMED, trigger SUSPECTED | `rest.py:1064-1071`, `:1879-1886` |
| E-13 | The reply for a missing pool reads as "the volume does not exist" | pre-existing | CONFIRMED for the REST call, trigger SUSPECTED | `driver.py:510-514` |
| E-14 | The request loop sends a write again after a timeout or an odd body | pre-existing, known as D11 | CONFIRMED | `rest_proxy.py:197-201` |
| E-15 | A TLS error ends jdssc with `exit(1)` inside the proxy | pre-existing | READ | `rest_proxy.py:180-185` |
| E-16 | `get_volumes_page` adds ten tries of its own, and can return `None` | pre-existing | CONFIRMED | `rest.py:183-205`, `driver.py:2691-2693` |
| E-17 | A missing snapshot is reported as a missing volume | pre-existing | CONFIRMED | `rest.py:1191-1194` |
| E-18 | The JovianDSS 2 reply for a missing share is not recognised | pre-existing | CONFIRMED | `rest.py:1848-1852` |
| E-19 | The driver turns jdssc errors into plain `Exception` at ten places | pre-existing | READ | `driver.py:1938` and nine more |
| E-20 | The two extend calls drop the code and the reason of every failed reply | pre-existing | CONFIRMED | `rest.py:276-279`, `:2162-2165` |
| E-21 | Handlers name errors that nothing raises | pre-existing | READ | `driver.py:2068`, `:2083`, `:3301`, `targets.py:368` |
| E-22 | Some errors end jdssc without a message, or with a broken one | pre-existing, partly known as D9 | CONFIRMED | `snapshot.py:112-113`, `driver.py:2371` |
| E-23 | Partial work stays behind when a later step fails | pre-existing | CONFIRMED in part | `driver.py:252-262`, `:723`, `:1090-1101`, `:1325-1327` |
| E-24 | The plugin drops what jdssc logs when jdssc exits with 0 | pre-existing | READ | `Common.pm:1511-1513` |
| E-25 | "already exists" after a resent create makes the plugin take another name | pre-existing | READ | `OpenEJovianDSSPlugin.pm:1295-1306`, `:753-759` |
| E-26 | The plugin's resize recovery loop cannot run | pre-existing | READ | `OpenEJovianDSSPlugin.pm:2109-2160` |
| E-27 | Three plugin paths go on after a failure without saying so | pre-existing | READ | `Common.pm:5130-5140`, `:4641-4647`, `OpenEJovianDSSNFSPlugin.pm:764-768` |
| R-01 | The record's premise that the handlers act correctly does not hold | record | CONFIRMED | lines 82, 258, 511-513, 550-552, 614-615 |
| R-02 | The hook names an error class that the appliance cannot send | record | CONFIRMED | lines 149, 613, 944, 1017 |
| R-03 | The counts for a success code hold for code 200 only | record | CONFIRMED | lines 128, 139, 330-333, 989 |
| R-04 | "Every REST call raises" does not hold for five calls | record | CONFIRMED | lines 455, 461, 595-596, 1027 |
| R-05 | "Every error reply" is wider than what the change covers | record | CONFIRMED | lines 205, 310, 504, 511, 514 |
| R-06 | Incomplete error objects are the common case, not the odd one | record | CONFIRMED | lines 186-187, 604-606 |
| R-07 | A success reply without `entries` is recorded | record | CONFIRMED | lines 143, 649, 898 |
| R-08 | Two recorded requests are described wrongly | record | CONFIRMED | lines 167, 599, 858 |
| R-09 | The names of the record are not in the registry it cites | record | CONFIRMED | lines 643, 968 |
| R-10 | Testing step 8 says eight calls, the rest of the record says three | record | CONFIRMED | lines 618, 333, 521, 989 |
| R-11 | The Decision's scope is not final | record | READ | lines 305-306, 439, 909 |
| R-12 | Decision 1 states the wrong exception to the numbering rule | record | CONFIRMED | lines 347-374 |
| R-13 | Two proposed records are open, and one waits on the other | record | READ | lines 634-637 |
| R-14 | The companion issue contradicts the Decision | record | CONFIRMED | lines 640, 848, 922 |
| R-15 | Smaller points of fact and of form | nit | READ | see the entry |

---

## 1. Handlers that take a jdssc error for success

Each finding of this section was run three ways.
A failed reply with a complete error object, on the current code, shows the bug as it exists today.
A failed reply with `"error": null`, on the current code, stops jdssc with a Python error and status 1.
The same reply on the prototype gives the first outcome again.

| ID | Command | Complete error object, today | `"error": null`, today | `"error": null`, prototype |
|---|---|---|---|---|
| E-01 | `volume <v> snapshot <s> delete` | status 0, no DELETE sent | status 1 | status 0, no DELETE sent |
| E-02 | `volume <v> snapshots list` | status 0, empty list | status 1 | status 0, empty list |
| E-03 | `targets create` with a new CHAP user | status 1, target deleted | status 1, target kept | status 1, target deleted |
| E-04 | NAS snapshot unpublish | status 0 after ten DELETEs | status 1 after one DELETE | status 0 after ten DELETEs |
| E-05 | `targets delete -v <v>` | status 0, LUN attached | status 1, LUN attached | status 0, LUN attached |
| E-06 | `volume <v> delete -c` | status 0, zvol deleted, LUN entry left | status 1, zvol kept | status 0, zvol deleted, LUN entry left |

The plugin sees none of the warnings that jdssc logs in these cases, by E-24.

### E-01. Snapshot delete reports success when the snapshot list cannot be read
**`jdssc/jdssc/jovian_common/driver.py:2975-2977`, `:910-922`** — CONFIRMED, widened by stage 1

`_find_snapshot_parent` reads the snapshot list of the volume to find which zvol holds the snapshot.
It logs any jdssc error of that read and goes on with the pages it has.

```python
        except jexc.JDSSException as ex:
            LOG.error("List snapshots error. Because %(err)s",
                      {"err": ex})

        for snap in snapshots:
```

With no page read, it returns `None`.
`_delete_snapshot` takes `None` to mean that the snapshot is gone.

```python
        pname = self._find_snapshot_parent(vname, sname)
        ...
        else:
            LOG.debug('snapshot %s do not exists, it was already '
                      'deleted', sname)
            return
```

**Failure:** the first page of the snapshot list answers 500.
jdssc logs "List snapshots error", sends no DELETE and exits with status 0.
The same happens when no host answers, since `JDSSCommunicationFailure` is a `JDSSException`: status 0 after 17 requests.
The plugin's `volume_snapshot_delete` gets status 0 and reports the snapshot deleted (`OpenEJovianDSSPlugin.pm:1689-1701`).
The snapshot stays on the appliance.

**Direction:** let the error of the list pass, and return `None` only after a list that was read to its end.

### E-02. Snapshot lists come back empty or short with status 0
**`jdssc/jdssc/jovian_common/driver.py:2761-2763`, `:2822-2824`, `:2916-2917`** — CONFIRMED, widened by stage 1

`_list_volume_snapshots` and `_list_nas_volume_snapshots` log a jdssc error of a page read and return the pages read so far.
`list_snapshots` drops a volume from its result on any exception, with `except Exception: continue`.

**Failure:** the first page answers 500.
`volume <v> snapshots list` prints nothing and exits with status 0.
A failure on a later page gives a short list in the same way, which was read from the code and not run.
The caller cannot tell an empty list from a failed read.

### E-03. A failed CHAP user create deletes a target that already existed
**`jdssc/jdssc/jovian_common/driver.py:1903-1910`, called from `:1321-1329`** — CONFIRMED, widened by stage 1

`_set_target_credentials` deletes the target when the user create fails.
That fits a target which the same operation has just created (`driver.py:1670`).
`_ensure_target_volume_lun` calls it as well, for a target that already exists and can carry other disks.

```python
        try:
            self.ra.create_target_user(target_name, cred)

        except jexc.JDSSException as jerr:
            try:
                self.ra.delete_target(target_name)
            except jexc.JDSSException:
                pass
```

**Failure:** a target holds disk 0 of a guest, and `targets create` attaches disk 1 with another CHAP user.
The POST of the user answers 400 or 500.
jdssc sends `DELETE` for the whole target and exits with status 1.
Disk 0 has lost its target.
When the reply is a `CfgParserError`, the retry of `ensure_target_volume` builds the target again with disk 1 only, and jdssc exits with status 0 (`driver.py:1549-1562`).
The users that the target had were deleted before the create (`driver.py:1325-1326`).

**Direction:** delete the target only where this operation created it.

### E-04. NAS snapshot unpublish reports success after ten failed clone deletes
**`jdssc/jdssc/jovian_common/driver.py:2429-2442`** — CONFIRMED, widened by stage 1

The loop tries the clone delete ten times, with 2 seconds between tries.
After the tenth jdssc error it logs a warning and returns.

**Failure:** every clone delete answers 500.
jdssc sends ten DELETEs, logs "could not be deleted after 10 attempts, giving up" and exits with status 0.
The clone can still exist.

### E-05. `targets delete` reports success with the LUN still attached
**`jdssc/jdssc/jovian_common/driver.py:845-849`** — CONFIRMED, widened by stage 1

`remove_export` logs a jdssc error of the detach as a warning and returns.

**Failure:** the detach answers 500.
`targets delete -v vm-100-disk-0` exits with status 0, and the target still holds the LUN.

### E-06. A disk delete deletes the zvol after a failed detach
**`jdssc/jdssc/jovian_common/driver.py:427-432`** — CONFIRMED, widened by stage 1

This is risk 2 of the record, and the only one of the six that the record names.
`_delete_volume` logs a jdssc error of the detach and goes on to delete the zvol.

**Failure:** the detach answers 500.
`volume vm-100-disk-0 delete -c` exits with status 0.
The zvol is gone, and the target keeps a LUN entry for it.
The run used a fake appliance that lets a zvol be deleted while a target refers to it.
What a real appliance answers there was not checked.

### E-07. A clone whose resize fails is deleted, and the call returns normally
**`jdssc/jdssc/jovian_common/driver.py:727-740`** — READ, widened by stage 1

`create_cloned_volume` deletes the clone when its resize raises a jdssc error.
It raises the error again only when that delete fails too.
When the delete succeeds, the function returns normally, and the caller believes it has a clone.
The jdssc commands pass size 0, which skips the resize (`volume.py:173-184`), so no command reaches this today.

---

## 2. Other errors read as success, or as "absent"

### E-08. Three probe calls answer "absent" for any failed reply
**`jdssc/jdssc/jovian_common/rest.py:150-153`, `:297-299`, `:526-537`** — CONFIRMED, pre-existing

`is_pool_exists`, `is_lun` and `is_target` return `False` for every reply that is not a clean 200.
A 500, a 401 and a missing resource give the same answer.

```python
        ret = self.rproxy.pool_request('GET', req)

        if not ret["error"] and ret["code"] == 200:
            return True
        return False
```

The prototype does not change this: for each failed shape of the harness, these three calls return `False`.

**Failure, a live LUN detached:** the zombie cleanup detaches a LUN when `is_lun` says that its zvol is gone (`driver.py:1142-1151`).
With a 500 to that one GET, jdssc detached the LUN of an existing volume and deleted the target.
The cleanup runs in one of a hundred `targets delete` calls (`driver.py:851-852`).
ADR 0011 knows this caller, as `bug_plugin_jdssc_zombie_cleanup_detaches_lun_on_failed_volume_check`, and replaces `is_lun` there.

**Failure, an export left in place:** `remove_export_snapshot` returns when `is_lun` is false (`driver.py:875-880`).
`targets delete -v <v> --snapshot <s>` then exits with status 0 after one GET, and the snapshot's clone stays attached.

**Failure, a wrong message:** `get_volume_target` and `ensure_target_volume` raise `JDSSVolumeNotFoundException` when `is_lun` is false (`driver.py:1019-1020`, `:1523-1524`).
`targets get` then ends with "JDSS resource volume v_vm-100-disk-0 does not exist." for a volume that exists.
The plugin matches that text and takes the volume for missing (`OpenEJovianDSSPlugin.pm:503-505`).

**Direction:** let the three calls return `False` only for the reply that means "not found", and raise for the rest.

### E-09. A failed re-activation of a snapshot export deletes the export
**`jdssc/jdssc/jovian_common/driver.py:822-824`** — CONFIRMED, pre-existing

`create_export_snapshot` deletes the snapshot's clone on any exception, also when the clone and its target existed before the call.

```python
        except Exception as err:
            self._delete_volume(scname, cascade=True)
            raise err
```

**Failure:** a snapshot is exported, and `targets create --snapshot` runs again for it, as an activation does.
The lookup of the pool's VIPs fails.
jdssc deletes the clone, its LUN and its target, and exits with status 1.
A guest that used the export has lost its device.

The NFS twin was read and not run.
`publish_nas_snapshot` accepts a clone and a share that already exist (`driver.py:2319-2320`, `:2351-2352`).
When the share read then fails three times, it deletes both (`driver.py:2369-2370`).

### E-10. `volume resize` exits 0 when the new size never shows
**`jdssc/jdssc/volume.py:307-313`** — CONFIRMED, pre-existing

After the resize, the command reads the volume nine times and returns once the size is large enough.
When the loop ends without that, the function ends too, and jdssc exits with status 0.

**Failure:** the appliance accepts the resize and keeps reporting the old size.
`volume vm-100-disk-0 resize 2147483648` exits with status 0 after ten requests.

### E-11. `volume delete -c` on a busy volume exits 0 and deletes nothing
**`jdssc/jdssc/jovian_common/driver.py:230-235`** — CONFIRMED, pre-existing, known

For a busy volume and a recursive delete, the handler sets `deleted = True` and leaves the loop.
The run ended with status 0 and with the volume and its snapshot in place.
[F-08 of the review of `4e6281d`](code-review-4e6281d.md) describes it, and it is still in the code.

### E-12. An error is recognised by `errno` alone, whatever its class
**`jdssc/jdssc/jovian_common/rest.py:1064-1071`, `:1879-1886`, also `:430`, `:1110-1117`, `:1171`, `:1643`** — CONFIRMED, trigger SUSPECTED, pre-existing

`create_snapshot` and `create_nas_snapshot` raise "snapshot exists" for any code-500 reply with `errno` 5, and "not found" for `errno` 1.
`errno` 5 is also the number of an I/O error.
A reply of class `builtins.OSError` with `errno` 5 made `create_snapshot` raise `JDSSSnapshotExistsException`.

**Failure:** the NFS plugin creates snapshots with `--ignoreexists` (`OpenEJovianDSSNFSPlugin.pm:438-440`).
jdssc then takes "snapshot exists" for success (`nas_snapshots.py:104-106`), and the plugin reports a snapshot that was not made.
No recording shows an appliance answering a snapshot create with an I/O error.
`builtins.OSError` itself is recorded, with `errno` 36, for a share create (R-02).

### E-13. The reply for a missing pool reads as "the volume does not exist"
**`jdssc/jdssc/jovian_common/driver.py:510-514`** — CONFIRMED for the REST call, trigger SUSPECTED, pre-existing

The recordings hold the reply to `GET /pools/<missing pool>/volumes/<v>`.
It is code 500, class `ZfsResourceError`, `errno` 1, "Zfs resource: <pool>/<v> not found in this collection."
That is the reply for a missing volume, and in a run `get_lun` raised `JDSSResourceNotFoundException` for it.
The rest was read: `delete_volume` takes that error for "already deleted" and returns, so `volume delete` sends no DELETE and exits with status 0.
The plugin's `free_image` then reports the disk freed (`OpenEJovianDSSPlugin.pm:1402-1415`).
Nothing here shows when an appliance gives this answer for a pool that exists.
A pool that is moving between the nodes of a cluster is the case to check.

---

## 3. The request loop

### E-14. The request loop sends a write again after a timeout or an odd body
**`jdssc/jdssc/jovian_common/rest_proxy.py:197-201`** — CONFIRMED, pre-existing, known

The catch-all of the loop takes every exception as a failed send, moves to the next host and sends the request again.
That covers a read timeout, a body that is not JSON, and a JSON body that is not an object.
For the last one, `data.get` raises `AttributeError` (`rest_proxy.py:289`).

**Failure:** a volume create times out on the first send, after the appliance made the volume.
The second send answers 409, and jdssc exits with status 1 and "Volume vm-100-disk-3 already exists".
The volume exists.
[D11 of the review of v1.0.0](code-review-v1.0.0-full.md) describes the resend in general.
The record keeps it: its stage 2 changes only what the loop raises after an OS error reply, and `rule_plugin_jdssc_rest_proxy_resends_as_today` asks for the same resends as today.

### E-15. A TLS error ends jdssc with `exit(1)` inside the proxy
**`jdssc/jdssc/jovian_common/rest_proxy.py:180-185`** — READ, pre-existing

On `SSLError` the loop logs a message and calls `exit(1)`.
The exit passes every handler of the driver, so no cleanup of a half-done operation runs.
The record files the same exit for a plain-text 401 under Future work (lines 653-660), and does not name this one.

### E-16. `get_volumes_page` adds ten tries of its own, and can return `None`
**`jdssc/jdssc/jovian_common/rest.py:183-205`, `jdssc/jdssc/jovian_common/driver.py:2691-2693`** — CONFIRMED, pre-existing

The call sends its GET up to ten times, with a random wait of 1 to 5 seconds, for any failed reply.
A 401 is tried ten times like a 500, on top of the rounds of the proxy.
After ten success replies without `entries`, the loop ends and the call returns `None`.
`_list_all_pages` then raises `TypeError` on `len(None)`.
The record counts seven calls that read a key of `data` without a check, and this is an eighth of another kind.

---

## 4. Errors that reach the user wrong or unreadable

### E-17. A missing snapshot is reported as a missing volume
**`jdssc/jdssc/jovian_common/rest.py:1191-1194`, also `:1242`, `:1281`, `:1349`, `:1388`** — CONFIRMED, pre-existing

`get_snapshot` and four more calls raise `JDSSResourceNotFoundException(volume_name)` when the snapshot is missing.
The message reads "JDSS resource v_vm-100-disk-0 does not exist.", and names the volume.

**Failure:** `snapshots list` has read a page, and a snapshot of it is deleted before its clones are read.
jdssc exits with status 1 and that message.
The plugin matches the text and returns an empty snapshot list for a volume that exists (`Common.pm:1664-1667`).

### E-18. The JovianDSS 2 reply for a missing share is not recognised
**`jdssc/jdssc/jovian_common/rest.py:1848-1852`** — CONFIRMED, pre-existing

`delete_share` recognises a missing share by the class `werkzeug.exceptions.NotFound`, which JovianDSS 1 sends.
JovianDSS 2 answers 404 with `errno` 1 and "Share <name> not exists.", and no class.
For that reply the call raises a general error, on the current code and on the prototype.
`unpublish_nas_snapshot` then stops before it deletes the clone.
jdssc has not been run against JovianDSS 2, as the record says under `gap_lab_jdssc_against_jovian_dss_2`.

### E-19. The driver turns jdssc errors into plain `Exception` at ten places
**`jdssc/jdssc/jovian_common/driver.py:1938`, `:2495`, `:2553`, `:2605`, `:2616`, `:2637`, `:2654`, `:2663`, `:2875`, `:3332`** — READ, pre-existing

Listing volumes, listing shares, renaming and provisioning catch a jdssc error and raise `Exception` with their own text.
A plain `Exception` passes the handlers of the commands and reaches `main`, which prints a traceback.
So the traceback stays for these commands after the change of the record (R-05).

### E-20. The two extend calls drop the code and the reason of every failed reply
**`jdssc/jdssc/jovian_common/rest.py:276-279`, `:2162-2165`** — CONFIRMED, pre-existing

`extend_lun` and `extend_nas_volume` raise `JDSSRESTException` with a fixed text whenever the reply has an error object.
A 500 with class `ZfsCmdError` and the message "out of space" gave "JDSS REST request /volumes/v_x faild: Failed to extend volume v_x."
The appliance's reason is lost, for every failed reply and not only for an odd one.

### E-21. Handlers name errors that nothing raises
**`jdssc/jdssc/jovian_common/driver.py:960`, `:968`, `:2068`, `:2083`, `:3301`, `jdssc/jdssc/rollback.py:113`, `:132`, `jdssc/jdssc/targets.py:368`, `:396`** — READ, pre-existing

`JDSSSnapshotNotFoundException` is raised in one place, `driver.py:706`, and by no REST call.
The handlers for it wrap the REST calls that delete a snapshot, and the rollback, and none of these raises it.
A missing snapshot arrives there as `JDSSResourceNotFoundException`, which they do not catch.
`JDSSTargetNotFoundException` is raised nowhere.
`JDSSDatasetExistsException` is raised by `create_lun` only, so the handler around `create_nas_volume` at `driver.py:3301` never runs.

### E-22. Some errors end jdssc without a message, or with a broken one
**`jdssc/jdssc/snapshot.py:112-113`, `jdssc/jdssc/nas_snapshot.py:134-135`, `jdssc/jdssc/jovian_common/driver.py:2371`** — CONFIRMED for the first, pre-existing, partly known

A busy snapshot ends `snapshot delete` with `exit(1)` and nothing on stderr.
The plugin then reports "jdssc exited with code 1".
`publish_nas_snapshot` builds its error with two arguments, which raises `TypeError` in place of the error.
[D9 of the review of v1.0.0](code-review-v1.0.0-full.md) lists the broken messages of the exception classes.

---

## 5. Work left behind after an error

### E-23. Partial work stays behind when a later step fails
**`jdssc/jdssc/jovian_common/driver.py`** — CONFIRMED for the first, READ for the rest, pre-existing

- `:252-262`: the volume is deleted, then the delete of its origin snapshot fails.
  jdssc exits with status 1, the volume is gone, and the snapshot stays on the parent.
- `:723`: `_set_provisioning_thin` runs outside the `try` of `create_cloned_volume`, so a clone stays when it fails.
- `:1090-1101`: `_detach_volume` tries the target delete three times and passes over any exception, so an empty target can stay.
  ADR 0011 knows this one.
- `:1325-1327` and `:1752-1754`: the users of a target are deleted before the new user is created.
  At `:1754` a failed create leaves the target without any CHAP user.
  At `:1327` it deletes the target (E-03).

---

## 6. The plugin

### E-24. The plugin drops what jdssc logs when jdssc exits with 0
**`OpenEJovianDSS/Common.pm:1511-1513`** — READ, pre-existing

`joviandss_cmd` returns the standard output of jdssc when the exit status is 0.
It uses the collected standard error only for a failure.
Every warning of section 1 goes to standard error, so the plugin's log shows nothing of it.

### E-25. "already exists" after a resent create makes the plugin take another name
**`OpenEJovianDSSPlugin.pm:1295-1306`, `:753-759`** — READ, pre-existing

`alloc_image` retries with the next free name when the create fails with "already exists" and the plugin chose the name itself.
The comment gives a stale volume list as the reason.
A create that jdssc sent twice gives the same text (E-14), for a volume that this command made.
The plugin then makes a second volume, and the first stays without an owner.
`volume_import` does the same when a rename is allowed.

### E-26. The plugin's resize recovery loop cannot run
**`OpenEJovianDSSPlugin.pm:2109-2160`, `OpenEJovianDSS/Common.pm:1499-1523`** — READ, pre-existing

`volume_resize` dies at once on any error that does not match `got timeout`, and keeps the loop for the errors that do.
`joviandss_cmd` never dies with that text.
It retries a timeout itself, and then dies with "JovianDSS command timed out after N retries".
So the loop that reads the size again after a timeout is never entered.

### E-27. Three plugin paths go on after a failure without saying so
**`OpenEJovianDSS/Common.pm:5130-5140`, `:4641-4647`, `OpenEJovianDSSNFSPlugin.pm:764-768`** — READ, pre-existing

- `volume_deactivate` returns 1 with a warning when it finds several LUN records and cannot pick one, and deactivates nothing.
- A failed unpublish of a snapshot is turned into a warning, and the local LUN record is deleted after it.
- The NFS `volume_rollback_is_possible` returns 0 for any failure of the snapshot read, so "cannot roll back" and "could not ask" look alike.

---

## 7. The record: statements that do not hold

### R-01. The record's premise that the handlers act correctly does not hold
**Lines 82, 258, 511-513, 550-552, 614-615** — CONFIRMED

The problem statement ends with "so that its handlers apply", and the first consequence says that the handlers "would act on" every jdssc error.
Priority 1 says that "the change brings no failure of its own".
Section 1 shows six handlers whose action is wrong, and stage 1 sends them replies that stop jdssc today.
The record names one of them in risk 2, and calls the warning of `_delete_volume` "how the handler is meant to work".
Testing step 7 then requires status 0 with the zvol deleted.
For E-03 the new outcome is a deleted target, where jdssc stops with the target in place today.

The record uses this very argument against the option it rejects.
`aopt_plugin_jdssc_rest_python_errors_converted_at_call_boundary` lists as a disadvantage that "a handler that goes on after a jdssc error would then go on after such a fault too (priority 1)".
The chosen option has the same disadvantage for a reply without an error object, and its list of disadvantages does not have it.

**Direction:** fix the handlers of E-01 to E-06 before stage 1, or as its first stage, and list them as findings.
Only a reply that means "not found" should end in "absent".

### R-02. The hook names an error class that the appliance cannot send
**Lines 149, 613, 944, 1017** — CONFIRMED

The hook, stage 2, Testing step 6 and the term "OS error reply" name the class `exceptions.OSError`.
That is the Python 2 name of the class.
No recorded class starts with `exceptions.`, and every built-in class in the recordings starts with `builtins.`.
`builtins.OSError` is recorded: 33 replies to `POST /shares` on JovianDSS 1, code 500, `errno` 36, "File name too long".
`gap_jdss_rest_os_error_reply_classes` says "not seen in the recordings", which is true of the two names and hides the third.
The record has to decide whether the hook should name `builtins.OSError`.
If it does, the 33 recorded replies would be sent again in every round.
If it does not, the hook keeps one name that cannot come, and the E-12 reading by `errno` applies to the class that does come.

### R-03. The counts for a success code hold for code 200 only
**Lines 128, 139, 330-333, 989** — CONFIRMED

"Eight calls" today and "three" after stage 1 are the counts for code 200.
The harness gave these counts of Python errors, with a body of `{"data": null, "error": null}`, and no body for 204:

| Code | Current code | Prototype | Calls that still raise a Python error |
|---|---|---|---|
| 200 | 8 | 3 | `attach_target_vol`, `create_target`, `delete_share` |
| 201 | 33 | 4 | `delete_share`, `get_pool_stats`, `get_share`, `is_target` |
| 204 | 44 | 4 | `attach_target_vol`, `create_target`, `get_pool_stats`, `get_share` |

Six calls in all still raise a Python error for some success code.

Stage 1 also changes how a 204 is read, and the record has no finding for it.
Today `_send` returns a 204 without the `error` field, and 43 calls raise `KeyError` on it.
Seven of them name 204 as a success code: `create_snapshot`, `create_volume_from_snapshot`, `create_nas_snapshot`, `create_nas_clone`, `create_target_user`, `set_target_assigned_vips` and `set_target_incoming_users_active`.
With the prototype these seven return normally for a 204.
That is a fix, and it should be a finding with a test.
In the recordings each of these requests answers with one success code, which its call accepts, so the bug is latent.

### R-04. "Every REST call raises" does not hold for five calls
**Lines 455, 461, 595-596, 1027** — CONFIRMED

Stage 1, Testing step 1 and `rule_plugin_jdssc_rest_every_error_reply_raises_jdss_exception` say that every REST call raises a jdssc error for a failed reply.
`is_pool_exists`, `is_lun` and `is_target` return `False` instead, for every failed shape, on the prototype as today (E-08).
A test written from step 1 fails on them.

Line 455 says that a completed reply "goes to `_general_error`".
For `extend_lun` and `extend_nas_volume` it does not: the completed object is true, so they raise their fixed `JDSSRESTException`.
Risk 5 says so for `"error": {}`.
The harness shows the same for `"error": null`, which risk 5 does not cover.
So for these two calls the message names neither the code nor what the appliance said, against Testing step 1 and priority 2 (E-20).

### R-05. "Every error reply" is wider than what the change covers
**Lines 205, 310, 504, 511, 514** — CONFIRMED

Priority 2, the rationale, the changelog text and two consequences speak of every error reply.
These replies do not end in a jdssc error that carries the appliance's message, after both stages:

- any failed reply to the three probe calls (E-08);
- any failed reply to the two extend calls, which lose the reason (E-20);
- a 401 in plain text and a TLS error, which call `exit(1)` (E-15);
- a failed reply whose body is not JSON, or is JSON and not an object, which ends as a communication failure after the resends (E-14);
- any failed reply in the ten places of E-19, where the command still ends in a traceback, against line 514.

The changelog text of stage 3 should not promise more than the first two stages give.

### R-06. Incomplete error objects are the common case, not the odd one
**Lines 186-187, 604-606** — CONFIRMED

Key observation 2 says that the incomplete error objects "come from inputs that jdssc does not send, or from JovianDSS 2".
On JovianDSS 1, 26,729 of the 44,669 failed replies with an error object have no `errno`.
Among them is the reply to an ordinary read of a missing target: 404, class `opene.exceptions.ItemNotFoundError`, no `errno`, 430 times.
No recorded reply with code 404, 405 or 409 has both `class` and `errno`.

Testing step 4 lists "a 404 `ItemNotFoundError` and a 409 conflict" among the complete error objects "of the kinds that the recordings show".
As recorded, neither is complete.
The step should use the recorded shapes, and say for which of them stage 1 adds `errno: None`.
Table 1 itself holds: none of its five calls gets such a reply for an ordinary input.

### R-07. A success reply without `entries` is recorded
**Lines 143, 649, 898** — CONFIRMED

The record says of a success reply without the expected data that "no recording shows one".
Every recorded list of targets is a plain JSON array: 312 replies on JovianDSS 1 and 173 on JovianDSS 2.
`get_targets_page` reads `resp['data']['entries']` (`rest.py:2138-2140`), which raises `TypeError` on an array.
Nothing calls `get_targets_page` today, since its only user, `_list_targets`, has no caller (`driver.py:1674`).

### R-08. Two recorded requests are described wrongly
**Lines 167, 599, 858** — CONFIRMED

"A snapshot delete under the path of a dataset" is the other way round.
The recorded request is `DELETE /pools/<pool>/volumes/<name>/snapshots/<snapshot>` with the name of a dataset, case `wrong-kind-dataset-snapshot-as-volume-snapshot`.
It is the path of a volume with a dataset's name in it.

"Names that are not valid UTF-8" is wrong.
The recorded names hold `ą`, `日本` and `😀`, which are valid UTF-8 and not ASCII.

### R-09. The names of the record are not in the registry it cites
**Lines 643, 968** — CONFIRMED

The record gives pve-testing at `f259362` as the source of its `bug_`, `gap_`, `rule_` and `impl_` names.
None of the seven `bug_plugin_jdssc_rest_` names is in the registry at `f259362`, or at its head `ed95445`.
They are in uncommitted changes of `issues/bugs.md` there.
The head commit of the registry files the names of the target cleanup record under "ADR 0010".

### R-10. Testing step 8 says eight calls, the rest of the record says three
**Lines 618, 333, 521, 989** — CONFIRMED

Step 8 expects "the list of the eight calls that still raise a Python error for code 200".
Question 2, the consequences and Table 6 say that three still do after stage 1.
The harness gives three.

---

## 8. The record: coherence and the spec

### R-11. The Decision's scope is not final
**Lines 305-306, 439, 909** — READ

The Decision says that "every REST call keeps its code".
Line 439 says that the answer to question 2 "adds a stage", and one of its two choices changes eight calls.
The spec asks the Decision to state "the limits of its scope as finalized" (`ADR.spec.md:1433-1435`).
The finding on an unexpected success code is "not assigned", while stage 1 changes the outcome of five of its eight calls, as question 2 itself says.

### R-12. Decision 1 states the wrong exception to the numbering rule
**Lines 347-374** — CONFIRMED

Decision 1 calls it an exception that the record shares 0010 with the JWT design.
The rule it links, `rule_adr_record_number_never_reused`, is about the numbers of `docs/adr/`, and the JWT design is in `docs/design/` (`ADR.spec.md:343-351`).
What the rule forbids is another thing: 0010 was the target cleanup record from commit `e8ef4d4` until `1d85974` renamed it to 0011.
That reuse is the exception to state.
The registry of pve-testing still cites that record as ADR 0010 (R-09).
The words of the user that the decision quotes ask for the rename, and do not mention the JWT design.

### R-13. Two proposed records are open, and one waits on the other
**Lines 634-637** — READ

The record says that ADR 0011 relies on it, and "implement this document first".
ADR 0011 in turn changes code that this review ties to the record: the `is_lun` check of E-08.
The spec names "several proposed records waiting on each other" as a sign that the problem was cut in the wrong place (`ADR.spec.md:251-261`).
ADR 0011 is cited without a link, since its file is on another branch, and it has no row in the ID sources.
In "the warning of its risk 2" the reader cannot tell whose risk 2 is meant.

### R-14. The companion issue contradicts the Decision
**Lines 640, 848, 922** — CONFIRMED

The record cites [jdssc-failed-reply-without-error-object.md](jdssc-failed-reply-without-error-object.md) as evidence.
That issue says that the fix belongs in `rest.py`, and that setting the error object in `_send` "is no second way" (its line 92).
The Decision completes the error object in `_send`.
The issue also links the file of ADR 0011, which is not on this branch.

### R-15. Smaller points of fact and of form
**Nit** — READ

- Line 898 gives "a run with `"data": {}`" as evidence, and Measurements holds no such run.
- Line 936 says that the first finding "rests on code reading alone", and line 848 gives "code reading, and a run".
- Line 538: a reply without an error object raises a Python error today.
  The text "Request ... failure" comes today only from a 204 that a call sends down the error path.
- Line 59: the Date reads "decision pending", for which the spec has no form (`ADR.spec.md:1273-1274`).
- Lines 218 and 306 use "later work", which the spec lists as a term to avoid (`ADR.spec.md:131-133`).
- Lines 526 and 996 give a count of unit tests, which the spec lists as wrong (`ADR.spec.md:1592-1594`).
- Line 838 opens the catalogue with "each finding is a reply … that a REST call or the proxy does not turn into the jdssc error it should".
  Two entries are success replies, which lines 143 and 192 call "not an error reply" (`ADR.spec.md:1757-1763`).
- `impl_plugin_jdssc_rest_general_error_names_http_code` does not name the first finding, which line 849 assigns to it (`ADR.spec.md:612-617`).
- "Error reply" is in the title and throughout, and Terms defines "failed reply" only.
- `_error_fields` replaces a `class` or `message` that is not a string.
  In the recordings `message` is always a string and `errno`, when present, always an integer, so no finding or test stands behind that branch.

---

## 9. The other review of the record

[adr-0010-rest-exception-handling-review.md](adr-0010-rest-exception-handling-review.md) was written by another session against the earlier text.
The record answered two of its points at 04:07: it put "no regression" first, and it settled the question on the resends.

Its four "regressions" are E-01 to E-04 and E-07 here, and the runs of this review agree with it on what the prototype does.
One correction: they are not new with the diffs.
E-01 to E-04 happen today for a failed reply with a complete error object, as the table of section 1 shows, and E-07 reads the same way in the code.
The diffs widen them.

Its "existing cases" match E-08, E-14, E-18, E-09, E-20, E-19 and E-16.
Its count for 204 is the four of R-03, and its count for 201 is three where R-03 has four, which may come from the reply body used.
E-05, E-10 to E-13, E-17 and E-21 to E-27, and R-02, R-06 to R-09 and R-12 to R-14, are not in it.

---

## 10. What holds in the record

- Both diffs apply to `63176f2`, the second after the first.
- The 184 unit tests of jdssc pass with them.
- Table 6 reproduces row by row: 56, 4, 5, 8, 3 and 8 Python errors today, and 0, 0, 0, 0, 0 and 3 with the prototype.
- An OS error reply on every attempt ends in `JDSSCommunicationFailure` today and in `JDSSOSException` with the prototype, after the same 17 sends.
- A create answered with an OS error first and 201 after succeeds as today, with the same number of sends, for one host and for two.
- One OS error reply followed by sixteen attempts without an answer also ends in the OS error, as the new rule says.
- For five complete error objects, with codes 404, 409, 500 and 200, each of the 59 calls raises the same error class with the prototype as today.
- The code references of the earlier text were checked one by one and are right, and those added at 04:07 were checked in part.
- The 2487 share reads without `class` or `errno`, and the two shapes of a 401, are in the recordings as described.

---

## 11. Not checked

- No live appliance was used, of either release.
- What an appliance answers to the delete of a zvol that a target still refers to, and to the delete of a target with LUNs or sessions.
- When an appliance answers "not found" for a pool that exists (E-13), and whether it ever answers a snapshot create with an I/O error (E-12).
- The raw recordings are local files that jdss-rest-api-spec ignores.
  They were tied to `d10f693` by counts that match its generated documents exactly, such as the 2487 share reads.
- The plugin findings E-24 to E-27 were read and not run.
