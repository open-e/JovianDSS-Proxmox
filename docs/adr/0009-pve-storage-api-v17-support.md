# 0009 — Support of storage API version 17 by the JovianDSS plugins

## Table of Contents
[Table_of_Contents](#table-of-contents)

- [List_of_Tables](#list-of-tables)
- [Metadata](#metadata)
- [Status](#status)
- [Problem_statement](#problem-statement)
- [Context](#context)
  - [How_pve_storage_loads_the_plugins](#how-pve-storage-loads-the-plugins)
  - [What_version_17_asks_of_a_plugin](#what-version-17-asks-of-a-plugin)
  - [How_the_plugins_get_the_type_of_a_volume](#how-the-plugins-get-the-type-of-a-volume)
  - [How_the_plugins_declare_their_properties](#how-the-plugins-declare-their-properties)
  - [One_package_for_every_pve_storage](#one-package-for-every-pve-storage)
  - [What_the_current_pve_storage_does_besides_the_API](#what-the-current-pve-storage-does-besides-the-api)
  - [What_we_do_not_know](#what-we-do-not-know)
  - [Key_observations](#key-observations)
- [Priorities](#priorities)
- [Options_considered](#options-considered)
- [Decision](#decision)
- [Tactical_concerns](#tactical-concerns)
  - [Open_questions](#open-questions)
  - [Tactical_decisions](#tactical-decisions)
- [What_changes](#what-changes)
  - [Stage_1_guest_volume_types_handled](#stage-1-guest-volume-types-handled)
  - [Stage_2_version_17_and_its_content_types](#stage-2-version-17-and-its-content-types)
  - [Stage_3_properties_described_for_the_web_UI](#stage-3-properties-described-for-the-web-ui)
  - [Stage_4_documentation](#stage-4-documentation)
- [Consequences](#consequences)
- [Risks](#risks)
- [Affected_systems_and_files](#affected-systems-and-files)
- [Testing](#testing)
- [Relationship_to_other_designs](#relationship-to-other-designs)
  - [Future_work_property_isolation](#future-work-property-isolation)
  - [Future_work_SAN_LUN_inventory](#future-work-san-lun-inventory)
  - [Future_work_cluster_wide_multipath_configuration](#future-work-cluster-wide-multipath-configuration)
- [Advice](#advice)
- [Appendix](#appendix)
  - [Coexistence_with_the_current_pve_storage](#coexistence-with-the-current-pve-storage)
  - [Compliance_matrix](#compliance-matrix)
  - [Evidence](#evidence)
  - [Evidence_gaps](#evidence-gaps)
  - [ID_sources](#id-sources)
  - [Measurements](#measurements)
  - [Terms](#terms)
  - [UI_Options](#ui-options)
  - [Version_17_in_the_current_code](#version-17-in-the-current-code)
  - [What_compliant_means](#what-compliant-means)

## List of Tables
[List_of_Tables](#list-of-tables)

1. `tbl_api_versions` — **Storage API versions since 12 and where the plugins stand**
2. `tbl_v17_items` — **What version 17 asks of a plugin**
3. `tbl_volume_type_sites` — **Where the current code reads a volume type**
4. `tbl_option_costs` — **What each option costs**
5. `tbl_systems_affected` — **Affected systems**
6. `tbl_files_affected` — **Affected files**
7. `tbl_compliance_by_rule` — **The rules, by plugin**
8. `tbl_evidence_sources` — **Evidence sources**
9. `tbl_id_sources` — **Where the names and IDs come from**
10. `tbl_change_surface` — **Size of the change surface**
11. `tbl_terms` — **Terms**
12. `tbl_ui_options` — **Options in the storage dialog**

## Metadata
[Metadata](#metadata)

Date: decision taken 2026-11-25
([question 4](#4-td_plugin_option_volume_types_adopted)); written down
2026-11-25 to 2026-12-01
Driver: Andrei Perepiolkin
Approver: andrei.perepiolkin
Code: commit `29c3e9c` of this repository (`main`), called "the current code".
Line numbers refer to it. pve-storage at commit `1b20a75`
(libpve-storage-perl 9.1.25), called "the current pve-storage". Its line
numbers refer to that commit.
Implementation: the [What changes](#what-changes) section, delivered as one
series of commits on a branch from `main`, merged directly into `main`, not
into a release branch ([question 16](#16-td_plugin_series_merged_to_main_released_later))
Accepted: 2026-12-01

## Status
[Status](#status)

Accepted

## Problem statement
[Problem_statement](#problem-statement)

The JovianDSS iSCSI and NFS storage plugins implement version 15 of the Proxmox VE storage plugin API.
The current pve-storage implements version 17.
The plugins have to be compatible with version 17.
The plugins should report the current version as 17 to the Proxmox storage system, comply with version 17, and support every capability it expects of a plugin.

## Context
[Context](#context)

### How pve-storage loads the plugins
[How_pve_storage_loads_the_plugins](#how-pve-storage-loads-the-plugins)

**pve-storage loads a third-party plugin whose version is between 9 and 17.
When the version is below 17, it prints a warning on every load.**
pve-storage reads the version from the plugin's `api()` (pve-storage `src/PVE/Storage.pm:152`).
It refuses a plugin above `APIVER`, which is 17, or below `APIVER - APIAGE`, which is 9.
For any version but 17 it prints "Plugin ... is implementing an older storage API, an upgrade is recommended" (`:168`).
Every process that loads the plugins prints it: the daemons, and each `pvesm`, `qm` and `pct` call.
Both plugins answer the pve-storage `APIVER` when it is between 9 and 15, and 15 otherwise ([`OpenEJovianDSSPlugin.pm:111-121`](../../OpenEJovianDSSPlugin.pm#L111-L121), [`OpenEJovianDSSNFSPlugin.pm:55-65`](../../OpenEJovianDSSNFSPlugin.pm#L55-L65)).
So on the current pve-storage they answer 15
([bug_plugin_api_reports_15_on_api_v17_host](#bug_plugin_api_reports_15_on_api_v17_host)).

**Table 1 — Storage API versions since 12 and where the plugins stand** · `tbl_api_versions`

| Version | First libpve-storage-perl | What it asks of a plugin | Current code |
|---|---|---|---|
| 12 | 9.0.2 | `qemu_blockdev_options`, `volume_qemu_snapshot_method`, optional `rename_snapshot` and `get_formats` | implemented ([`:2249-2267`](../../OpenEJovianDSSPlugin.pm#L2249-L2267)). The snapshots are `storage` snapshots, so there is no `rename_snapshot`. `get_formats` is the default one |
| 13 | 9.0.16 | `$hints` on `activate_volume`, and `on_update_hook_full` | the hints are ignored. Both plugins have `on_update_hook_full` ([`:2570`](../../OpenEJovianDSSPlugin.pm#L2570), [`OpenEJovianDSSNFSPlugin.pm:1145`](../../OpenEJovianDSSNFSPlugin.pm#L1145)) |
| 14 | 9.1.3 | optional `get_identity` | in both plugins |
| 15 | 9.1.6 | `$snapname` of `volume_resize`, and `virtual-size` of `volume_snapshot_info` | `$snapname` in both plugins. Only the iSCSI plugin reports `virtual-size` ([`OpenEJovianDSS/Common.pm:1653`](../../OpenEJovianDSS/Common.pm#L1653)). The NFS plugin reports none |
| 16 | 9.1.12 | name checks through `volname_for_format` in the base `alloc_image` and `rename_volume` | the iSCSI plugin overrides both. The NFS plugin calls the base `alloc_image` from its own, and inherits `rename_volume` ([rule_pve_api_v16_format_names_checked_in_base_alloc_and_rename](#rule_pve_api_v16_format_names_checked_in_base_alloc_and_rename)) |
| 17 | 9.1.17 | Table 2. Some of its items came in later releases | the subject of this document |

For each version, the first release is the first version bump of pve-storage that contains the commit that raised `APIVER`.

### What version 17 asks of a plugin
[What_version_17_asks_of_a_plugin](#what-version-17-asks-of-a-plugin)

**Of the eight items of version 17 in Table 2, only the volume types reach the plugins' code whatever the plugins choose.**
Three items are offers the plugins may take: the content types, the metadata for the web UI and property isolation.
The other four ask nothing that the current code does not already do.
The `ApiChangeLog` has seven items for version 17.
Table 2 follows its order.
It lists the rule on sensitive properties as a row of its own, after isolation.
The `ApiChangeLog` has it inside the metadata item.
Version 17 came with libpve-storage-perl 9.1.17, and some of its items came later.
The column First gives the first release of each item, found as for Table 1.

**Table 2 — What version 17 asks of a plugin** · `tbl_v17_items`

| Item | First | What it asks of a plugin | Current code |
|---|---|---|---|
| volume types `vm-vol`, `vm-state`, `ct-vol` | 9.1.17 | `parse_volname` may answer them instead of `images`. If the plugin's parser answers them, the plugin compares types through the helpers of `PVE::Storage::Common`, and checks a storage's content for a type with `content_allows()`. This holds for an inherited parser too | [How the plugins get the type of a volume](#how-the-plugins-get-the-type-of-a-volume) |
| the same three as content types | 9.1.17 | optional: list them in `plugindata` | not listed |
| plugin metadata for the web UI | 9.1.17 | optional: a `title` per property, `advanced-properties`, `hidden-properties` and `meta => { 'display-name' }`. pve-manager builds the dialog whatever the version | none. See [What the current pve-storage does besides the API](#what-the-current-pve-storage-does-besides-the-api) |
| `isolate-properties` | 9.1.18 | optional, and needs version 17 and libpve-storage-perl 9.1.18. From 9.1.23, which brings the isolating `nvmeof` type, the API checks the parameters of each storage type against that type's `options()` alone, whatever version the type reports. It still accepts a sensitive property that a plugin does not list | not set. See [How the plugins declare their properties](#how-the-plugins-declare-their-properties) |
| a sensitive property is optional where `options()` lists it | 9.1.17; "where `options()` lists it" from 9.1.23 | each property of `sensitive-properties` is optional in `options()` | met: `user_password` and `chap_user_password` are optional ([`:367`](../../OpenEJovianDSSPlugin.pm#L367), [`:376`](../../OpenEJovianDSSPlugin.pm#L376), [`OpenEJovianDSSNFSPlugin.pm:120`](../../OpenEJovianDSSNFSPlugin.pm#L120)) |
| guest identity for backup providers | 9.1.19; `guest-rtime` from 9.1.20 | nothing, unless the plugin is a backup provider | the plugins are not backup providers |
| cleanup workers of `free_image` run without the caller's locks | 9.1.20 | a worker takes its own locks | the iSCSI plugin returns no worker ([`:1353`](../../OpenEJovianDSSPlugin.pm#L1353)). The NFS plugin returns what the base `free_image` returns ([`OpenEJovianDSSNFSPlugin.pm:1270-1275`](../../OpenEJovianDSSNFSPlugin.pm#L1270-L1275)) |
| pve-storage activates a new storage after it releases the configuration lock, retries once, and removes the storage if it still fails, unless the storage changed or became the base of another meanwhile | 9.1.23 | nothing. It applies at any version | the hooks fit it. When pve-storage removes the storage, `on_delete_hook` deletes the password file ([`:2352-2362`](../../OpenEJovianDSSPlugin.pm#L2352-L2362), [`OpenEJovianDSSNFSPlugin.pm:1054-1057`](../../OpenEJovianDSSNFSPlugin.pm#L1054-L1057)) |

### How the plugins get the type of a volume
[How_the_plugins_get_the_type_of_a_volume](#how-the-plugins-get-the-type-of-a-volume)

**The iSCSI plugin parses its volume names itself and answers `images` for
every guest volume. The NFS plugin inherits the parser of pve-storage, so the
version it reports decides the types it gets.** The iSCSI parser answers
`images` for any `vm-` or `base-` name
([`:2151-2153`](../../OpenEJovianDSSPlugin.pm#L2151-L2153)). It answers
`rootdir` for `rootdir/<vmid>`
([`:2160-2161`](../../OpenEJovianDSSPlugin.pm#L2160-L2161)), and the types of
the other content. The NFS plugin defines no `parse_volname`. The base parser
asks `guest_volume_vtype` (pve-storage `src/PVE/Storage/Plugin.pm:905-913`).
For a plugin whose `api()` is below 17, that method answers `images`.
Otherwise it answers `ct-vol` for a subvolume, `vm-state` for a
`vm-<VMID>-state-<NAME>` name and `vm-vol` for any other guest volume. A raw
container volume has a name like a VM disk, so it parses as `vm-vol`.

**pve-storage handles every type through its helpers. It types a listed volume
by its owner and its name.** `check_volume_access` accepts a `vm-vol` where a
container volume is asked for (pve-storage `src/PVE/Storage.pm:693-697`).
`qemu_blockdev_options` takes any VM type (`:883`). `get_subdir` maps every
guest type to the `images` directory (`src/PVE/Storage/Plugin.pm:1073`).
`volume_list` types a volume listed under `images` as `vm-state` only when
`parse_volname` says so, and as `vm-vol` otherwise
(`src/PVE/Storage.pm:1418-1430`). So the VM states of a plugin that answers
`images` are listed as VM disks
([bug_plugin_iscsi_vm_state_volumes_listed_as_vm_disks](#bug_plugin_iscsi_vm_state_volumes_listed_as_vm_disks)).

**Eight places in the current code read the type that `parse_volname` answers,
and each knows only `images` among the guest types.** Table 3 lists them with
the iSCSI parser. In the iSCSI plugin this is safe while its own parser
answers `images`. If the iSCSI parser answered the new types, its six places
would get them. So the parser and these places change together. In the NFS
plugin, two places look the type up in pve-storage's table of directories by
content type (pve-storage `src/PVE/Storage/Plugin.pm:1052-1060`). The table
holds `images` but none of the three new types. The first of the two places
dies on any other type
([bug_plugin_nfs_volume_snapshot_mount_private_path_dies_on_guest_volume_type](#bug_plugin_nfs_volume_snapshot_mount_private_path_dies_on_guest_volume_type)).

**Table 3 — Where the current code reads a volume type** · `tbl_volume_type_sites`

| Where | Today | If the place gets a new type and is not changed |
|---|---|---|
| [`OpenEJovianDSSPlugin.pm:420`](../../OpenEJovianDSSPlugin.pm#L420), `_path` | `images` gets the device of the LUN record, or the device the appliance names. Any other type gets `filesystem_path` | a VM disk resolves to a file path under the storage's `path` |
| [`:677`](../../OpenEJovianDSSPlugin.pm#L677), `volume_import` | refuses any type but `images` | the plugin refuses every offline migration into the storage |
| [`:1302`](../../OpenEJovianDSSPlugin.pm#L1302), `_free_image` | sends any type but `images` to the base `free_image` | a delete goes to the directory code, and the zvol stays |
| [`:1670`](../../OpenEJovianDSSPlugin.pm#L1670), `volume_size_info` | sends any type but `images` to the base method | the plugin reads the size from a file that does not exist |
| [`:1863`](../../OpenEJovianDSSPlugin.pm#L1863), `_activate_volume` | returns 0 for any type but `images` | nothing is activated, and the call succeeds |
| [`:1963`](../../OpenEJovianDSSPlugin.pm#L1963), `_deactivate_volume` | returns 0 for any type but `images` | nothing is deactivated, and the call succeeds |
| [`:2152`](../../OpenEJovianDSSPlugin.pm#L2152), `parse_volname` | answers `images` | this is where the type comes from |
| [`OpenEJovianDSSNFSPlugin.pm:203`](../../OpenEJovianDSSNFSPlugin.pm#L203), `volume_snapshot_mount_private_path` | finds the snapshot's directory by type, and dies on a type it does not know | dies on `vm-vol`, `vm-state` and `ct-vol` |
| [`OpenEJovianDSSNFSPlugin.pm:591-593`](../../OpenEJovianDSSNFSPlugin.pm#L591-L593), rollback diagnostic | finds the directory by type, or uses the type's name | walks `vm-vol/` instead of `images/` |

### How the plugins declare their properties
[How_the_plugins_declare_their_properties](#how-the-plugins-declare-their-properties)

**The iSCSI plugin declares all 40 JovianDSS properties. The NFS plugin
declares none: it uses those of the iSCSI plugin and those of the in-tree NFS
plugin.** The iSCSI plugin declares 28 in `properties()`
([`:145-331`](../../OpenEJovianDSSPlugin.pm#L145-L331)). At
[`:240`](../../OpenEJovianDSSPlugin.pm#L240) it adds the 12 lock properties of
`lock_properties()`
([`OpenEJovianDSS/Common.pm:1206-1272`](../../OpenEJovianDSS/Common.pm#L1206-L1272)).
The NFS plugin's `properties()` returns an empty hash
([`OpenEJovianDSSNFSPlugin.pm:92-98`](../../OpenEJovianDSSNFSPlugin.pm#L92-L98)).
It has to: a second declaration of a name is a duplicate, and the plugins then
fail to initialise. The NFS plugin's `options()` lists `user_name` and the
other JovianDSS properties
([`:100-140`](../../OpenEJovianDSSNFSPlugin.pm#L100-L140)). It also lists
`server`, `export` and `options`, which the in-tree NFS plugin declares.

**Without isolation, a property name that pve-storage takes later leaves a
plugin out on every node. With isolation, each plugin owns its names and
shares only the common properties of the base plugin.** When a third-party
plugin's property clashes with another's, pve-storage leaves that plugin out,
so that the rest keep working (pve-storage `src/PVE/Storage.pm:94-130`). None
of the 40 names clashes with the current pve-storage. With
`'isolate-properties' => 1`, a plugin's names belong to it alone. The plugin
then has to declare every other property it uses itself, including `server`,
`export` and `options`. pve-storage does not load a plugin that sets
`isolate-properties` at a version below 17 (`:73-90`). So the two plugins
isolate together or not at all. An isolating plugin works only from
libpve-storage-perl 9.1.18. On 9.1.17 an isolating plugin loads, but then
every storage update, of any type, needs the storage type, which neither the
web UI nor `pvesm set` sends (`4f90625`, first in 9.1.18). One isolating
plugin puts the whole configuration on the isolated schema (pve-common
`src/PVE/SectionConfig.pm:432-434`). So on an older pve-storage they need
today's layout.

### One package for every pve-storage
[One_package_for_every_pve_storage](#one-package-for-every-pve-storage)

**One package serves every pve-storage the plugins load on, from
libpve-storage-perl 8.0.0~1
([question 18](#18-td_docs_proxmox_ve_8_named_lowest_release)). So every
function the plugins call has to exist on all of them.** `guest_volume_vtype`
and `PVE::Storage::Common::is_guest_vtype` exist from libpve-storage-perl
9.1.17. The plugins need no `content_allows`: they look up no storage's
content for a type. The unit tests stub `PVE::Storage::APIVER` at 15
([`tests/api_compat_test.pl:112`](../../tests/api_compat_test.pl#L112),
[`tests/nfs_api_compat_test.pl:107`](../../tests/nfs_api_compat_test.pl#L107),
[`tests/nfs_volume_resize_test.pl:103`](../../tests/nfs_volume_resize_test.pl#L103),
[`tests/volume_resize_test.pl:72`](../../tests/volume_resize_test.pl#L72),
[`tests/jdssc_rest_config_test.pl:119`](../../tests/jdssc_rest_config_test.pl#L119)),
and at 12
([`tests/volume_export_import_test.pl:96`](../../tests/volume_export_import_test.pl#L96)).
One test asserts that `api()` answers 15
([`tests/api_compat_test.pl:312`](../../tests/api_compat_test.pl#L312)).
`title` is a key of a property schema in pve-common
(`src/PVE/JSONSchema.pm:1890`), and has been since before storage API version
9. Older releases of pve-storage read `plugindata` by the keys they know and
ignore the others.

### What the current pve-storage does besides the API
[What_the_current_pve_storage_does_besides_the_API](#what-the-current-pve-storage-does-besides-the-api)

**The current Proxmox VE offers the JovianDSS storage types in its web UI,
with a dialog built from their options.** From pve-manager 9.2.29 the types
are entries of the Add menu (`www/manager6/dc/StorageView.js:113`). From
9.2.36 they are grouped under "Custom Plugins" (`:282-288`). The dialog is
built from the metadata that pve-storage returns for each plugin
(`src/PVE/API2/Plugins/Storage/Plugin.pm:78-162`). The iSCSI dialog lists 47
options and the NFS dialog 38. The NFS dialog puts its two backup retention
options on a tab of their own. Both dialogs show the fields that pve-manager
draws for every storage type: Enable, and Nodes for the NFS plugin, which
lists it. Every other option is in one main section. The options that
pve-storage declares carry its titles. Each of the 40 JovianDSS properties,
and `mkdir`, is labelled with a name made from its property name
([Measurements](#measurements), [UI-Options](#ui-options),
[gap_lab_custom_plugin_storage_dialog](#gap_lab_custom_plugin_storage_dialog)).

**Two changes in the current pve-storage are not part of the API, but they
touch the devices the iSCSI plugin creates.** The first is a SAN inventory. It
assigns each LUN to the storage that uses it, and the node's SAN view lists
the LUNs with that assignment. The SAN view offers to wipe a LUN that no
storage uses, and Node > Disks > LVM can make a volume group on one that holds
no data. A third-party plugin's LUN counts as used only while a process on the
node holds it open for writing (pve-storage `src/PVE/Storage/SAN.pm:56-68`,
`:198-224`,
[dataloss_pve_storage_san_wipe_takes_attached_joviandss_lun_as_unused](#dataloss_pve_storage_san_wipe_takes_attached_joviandss_lun_as_unused)).
The second is a cluster-wide multipath configuration. It writes drop-ins under
`/etc/multipath/conf.d/` (`src/PVE/Multipath/Generator.pm:15-17`). Once it has
something to apply, it sets `auto_resize grow_only` for every map of the node
(`src/PVE/Multipath/Config.pm:163`). It adds the WWIDs of the LUNs it manages
to multipath's allow list. The plugin's own drop-in blacklists every vendor
but `SCST_`
([bug_plugin_multipath_conf_blacklists_luns_of_every_other_array](#bug_plugin_multipath_conf_blacklists_luns_of_every_other_array)).

**pve-storage now has an in-tree storage type `nvmeof`. It uses existing NVMe
over Fabrics namespaces and creates no volume.** It isolates its properties
(`src/PVE/Storage/NVMeOFPlugin.pm:22-34`) and comes with host helpers in
`PVE::NVMeOF`. It is not a JovianDSS plugin type, and it changes nothing here
([Relationship to other designs](#relationship-to-other-designs)).

### What we do not know
[What_we_do_not_know](#what-we-do-not-know)

**No source shows three things.** No one has run the plugins on a node with
libpve-storage-perl 9.1.17 or later. No one has seen the generated dialog for
them. No one has run them on a node whose storage API is below 15. The
releases from libpve-storage-perl 8.0.0~1 on stay supported
([question 8](#8-td_plugin_api_lowest_version_9_kept),
[question 18](#18-td_docs_proxmox_ve_8_named_lowest_release)). Each of the
three is an [evidence gap](#evidence-gaps). When last read, the lab ran none
of these releases ([Measurements](#measurements)). The user upgrades it for
the first two ([question 9](#9-td_lab_pve_91_cluster_upgraded_for_testing)).

### Key observations
[Key_observations](#key-observations)

1. **Raising the version alone breaks the NFS plugin.** The version it reports
   decides the types its inherited parser answers. Its snapshot path knows
   only `images`
   ([bug_plugin_nfs_volume_snapshot_mount_private_path_dies_on_guest_volume_type](#bug_plugin_nfs_volume_snapshot_mount_private_path_dies_on_guest_volume_type)).
2. **The iSCSI plugin meets what version 17 requires, but not what it
   offers.** Answering `images` is allowed, and its code paths work with it.
   But its VM states are then listed as VM disks, and its storages cannot be
   restricted to one guest type.
3. **In the iSCSI plugin, the parser and the six places that read its type
   have to change together.** If the parser answers the new types and one
   place is left unchanged, that place skips an activation, a deactivation
   or a delete without an error, refuses an import, or reads a path that does
   not exist (Table 3).
4. **None of the functions the new code would call exists below 9.1.17.** So
   each call needs a fallback that keeps an older node working as it does
   today.
5. **Isolation is a choice about who owns the properties, not about the
   version.** It binds both plugins at once and needs a second property layout
   for older nodes. Nothing in version 17 requires it.

## Priorities
[Priorities](#priorities)

These are the project values that weigh on this document, most important
first. The author proposed the order, and the user confirmed it
([question 3](#3-td_adr_priorities_order_confirmed)).

1. **Existing storages keep working.** The storage configuration, the names on
   the appliance and the password files do not change. A node on an older
   pve-storage runs the same package and behaves as it does today.
2. **No path fails on a volume type.** Every code path of both plugins works
   for every guest volume type the API can hand it. A failure is loud, never a
   skipped activation.
3. **The plugins answer as version 17 defines.** They report the guest types
   they can tell apart, and offer the content types they can hold.
4. **The change is as small as it can be, in commits that can each be reverted
   alone.**
5. **The plugins keep loading on later releases of pve-storage.** A property
   name that pve-storage takes later does not leave them out.
6. **Evidence over reading.** Each change is shown to work on a node with
   version 17, not only by reading the code.

## Options considered
[Options_considered](#options-considered)

**The options differ in how much of version 17 the plugins take.** The first
takes the version number alone. The second takes the number and the volume
types, with what comes with them. The third also gives each plugin its own
properties. They exclude one another by how far the plugins move from today's
answers and today's property layout.

**What every option shares.** Each raises the highest version the plugins
answer to 17 and keeps the lowest at 9. Each makes the NFS plugin's two
lookups accept every guest type, because no option works without that
([key observation 1](#key-observations)). Each keeps the storage
configuration, the names on the appliance, jdssc and the lock code as they
are, and changes the activation code at most in its type checks and in the
content types that `activate_storage` accepts. Each needs a node with version
17 to show that it works
([gap_lab_node_with_storage_api_v17](#gap_lab_node_with_storage_api_v17)).

**Not weighed.** Staying at version 15 leaves the Problem statement
unanswered. The `ApiChangeLog` suggests that isolating plugins prefix their
property names. Renaming the properties would break every existing storage
configuration (priority 1). The SAN wipe
([dataloss_pve_storage_san_wipe_takes_attached_joviandss_lun_as_unused](#dataloss_pve_storage_san_wipe_takes_attached_joviandss_lun_as_unused))
and the multipath blacklist
([bug_plugin_multipath_conf_blacklists_luns_of_every_other_array](#bug_plugin_multipath_conf_blacklists_luns_of_every_other_array))
are not part of the API
([Coexistence with the current pve-storage](#coexistence-with-the-current-pve-storage)).
This document only warns of the wipe in the iSCSI guide
([question 5](#5-td_docs_san_wipe_warned_in_operator_guides)). A later record
takes the blacklist
([question 10](#10-td_plugin_multipath_blacklist_left_to_later_record)).

The costs below are rough estimates from the size of the code
([Measurements](#measurements)). They count commits, lines written or changed
outside the tests and the documentation, and working days of one implementer.
They leave out review and the [Testing](#testing) on a live node, which every
option needs.

**Table 4 — What each option costs** · `tbl_option_costs`

| | Version raised only | Volume types adopted | Volume types adopted, properties isolated |
|---|---|---|---|
| commits | 3 | 7 | 10 |
| lines | about 30 | about 180 | about 550 |
| places of Table 3 changed | the two of the NFS plugin | the parser and all eight | the parser and all eight |
| property layouts kept | one | one | two, chosen by whether pve-storage supports an isolating plugin (9.1.18) |
| working days | half a day | one and a half | four |

#### aopt_plugin_api_v17_version_raised_only

**Raise the version, and fix only what that breaks.** Both plugins report 17.
The iSCSI plugin keeps answering `images`. The NFS plugin's snapshot path and
rollback diagnostic accept the types its inherited parser now answers. The
option changes the two `api()` functions, these two places in the NFS plugin
and a small helper. It leaves the iSCSI plugin's code paths, `plugindata`, the
properties and the dialog as they are.

Advantages: it is the smallest change, in three small commits (priority 4).
Nothing changes on the iSCSI plugin's code paths, so its storages behave as
today (priorities 1, 2).
Disadvantages: the iSCSI plugin's VM states stay listed as VM disks. No
storage can be restricted to a guest type. The two plugins report types
differently (priority 3). The dialog lists every option in one section
(priority 3). A property name that pve-storage takes later still leaves both
plugins out (priority 5).

#### aopt_plugin_api_v17_volume_types_adopted

**Take the volume types in both plugins, with the content types and a
description of the properties for the web UI. Keep the properties shared.**
Where pve-storage is at version 17, the iSCSI plugin answers the specific
types, and its six other places compare types through one helper. Both plugins
offer `vm-vol`, `vm-state` and `ct-vol` as content types and describe their
properties for the dialog. The option changes both plugin modules and
`OpenEJovianDSS/Common.pm`. It leaves the property layout, jdssc and the
storage configuration as they are.

Advantages: both plugins answer as version 17 defines, and VM states are
listed as VM states (priority 3). Every place goes through a helper with a
fallback. So no code path meets a type it does not know, and an older node
takes the same branches as today (priorities 1, 2). There is one property
layout (priority 4). Disadvantages: the parser and six other places in the
iSCSI plugin change, and a missed one would skip an activation without an
error (priorities 2, 4). The plugins stay as exposed as today to a property
name that a later pve-storage takes (priority 5).

#### aopt_plugin_api_v17_volume_types_adopted_properties_isolated

**Take the volume types as above, and let each plugin own its properties.**
From libpve-storage-perl 9.1.18, which supports an isolating plugin, both
plugins set `isolate-properties`. The NFS plugin declares its own copies of
the JovianDSS properties and of `server`, `export` and `options`. Below
9.1.18, both keep today's declarations. The version does not tell the two
apart: 9.1.17 reports 17, but there no storage can be updated from the web UI
or with `pvesm set` once a plugin isolates. The option changes what the option
above changes, plus the property layout of both plugins.

Advantages: no property name that pve-storage takes later can leave the
plugins out (priority 5). The one exception is a new common property, which
comes only with a new API version and is announced. The NFS plugin stops
depending on the declarations of two other plugins (priority 5). The plugins
answer as in the option above (priority 3). Disadvantages: there are two
property layouts, chosen by the pve-storage release. They have to stay equal
in names and formats. Otherwise a cluster that mixes versions would read one
storage configuration in two ways (priorities 1, 4). About 40 property schemas
are written twice (priority 4). It is the largest change, with the most to
show on the lab (priority 6).

## Decision
[Decision](#decision)

**The plugins support storage API version 17 by taking its volume types
([aopt_plugin_api_v17_volume_types_adopted](#aopt_plugin_api_v17_volume_types_adopted),
[question 4](#4-td_plugin_option_volume_types_adopted)).**

**On a pve-storage that implements version 17, both plugins report 17. They
tell VM disks from VM states, offer `vm-vol`, `vm-state` and `ct-vol` as
content types, and describe their properties for the web UI. On an older
pve-storage they behave as they do today, except that from libpve-storage-perl
9.1.12 to 9.1.16 they report 16 instead of 15, which ends the warning about an
older API there. On every release, a stored value of `delete_timeout`,
`luns_per_target`, `control_port` or `data_port` that is not a whole number is
dropped with a warning
([question 22](#22-td_plugin_delete_timeout_declared_integer),
[question 25](#25-td_plugin_port_and_lun_options_integer_and_advanced)).**

**The change touches both plugin modules, `OpenEJovianDSS/Common.pm`, the unit
tests and the operator documentation. It leaves jdssc, the lock code, the
storage configuration, the names on the appliance and the password files as
they are. The one exception is a stored value of an option that becomes
`integer`: it is dropped if it is not a whole number. In the activation code
it changes only the type checks of `_activate_volume` and
`_deactivate_volume`, and the content types that `activate_storage` accepts.
Each property stays declared by the plugin that declares it today, so the
properties stay shared.**

**The SAN wipe
([dataloss_pve_storage_san_wipe_takes_attached_joviandss_lun_as_unused](#dataloss_pve_storage_san_wipe_takes_attached_joviandss_lun_as_unused))
stays possible. The iSCSI guide warns of it, and the plugin code stays as it
is ([question 5](#5-td_docs_san_wipe_warned_in_operator_guides)).
The multipath blacklist
([bug_plugin_multipath_conf_blacklists_luns_of_every_other_array](#bug_plugin_multipath_conf_blacklists_luns_of_every_other_array))
stays outside this document. A later record takes it
([question 10](#10-td_plugin_multipath_blacklist_left_to_later_record)).**

Rationale: the volume types are what version 17 changes, and the iSCSI plugin
can tell them apart by name. Taking them lets both plugins answer as version
17 defines, and lists VM states as VM states (priority 3). Every place of
Table 3 that compares types does so through one helper, `guest_vtype_is`. The
version goes up only after every place is changed. So no code path meets a
type it does not know (priority 2), and a node below 9.1.17 takes the same
branches as today (priority 1).

This document accepts the size of the change as its price. The parser and six
other places in the iSCSI plugin change, where raising the version alone
changes none. A missed one would skip an activation without an error
([risk 1](#risks), priorities 2, 4). Three things guard against that. Every
place compares types through one helper. No place compares a type with an
`images` literal outside the helpers. The [Testing](#testing) steps run on a
live node. The second price is priority 5. The properties stay shared, so a
property name that a later in-tree plugin declares would leave both plugins
out. Nothing guards against that
([Future work: property isolation](#future-work-property-isolation)). The
third price is priority 6. The upgraded lab has no node below
libpve-storage-perl 9.1.17 or pve-manager 9.2.29, so the older nodes rest on
reading the code and on unit tests with a stubbed version, and
[risk 3](#risks) on reading the code alone
([question 9](#9-td_lab_pve_91_cluster_upgraded_for_testing)). The fourth
price is part of priority 4: a commit of stages 1 and 2 cannot be reverted
alone, and stage 3 only together with the parts of stage 4 that describe stage
3: the dialog, the types and the default of `delete_timeout`. A revert follows
the reverse order that [What changes](#what-changes) gives.

A reader who puts the smallest change first would choose
[aopt_plugin_api_v17_version_raised_only](#aopt_plugin_api_v17_version_raised_only).
A reader who puts loading on later releases above the size of the change would
choose
[aopt_plugin_api_v17_volume_types_adopted_properties_isolated](#aopt_plugin_api_v17_volume_types_adopted_properties_isolated).

The decided questions shape the delivery:

- [question 1](#1-td_adr_record_number_0009_shared_with_nvmeof_design): this
  document takes the number 0009, which the NVMe-oF plugin design also has.
- [question 2](#2-td_plugin_api_v17_support_before_nvmeof_plugin): this work
  comes before the NVMe-oF plugin.
- [question 3](#3-td_adr_priorities_order_confirmed): the options are weighed
  against the priorities in the order given.
- [question 4](#4-td_plugin_option_volume_types_adopted): the plugins take the
  volume types, the content types and the description for the web UI. The
  properties stay shared.
- [question 5](#5-td_docs_san_wipe_warned_in_operator_guides): the iSCSI guide
  warns of the SAN wipe. The plugin code does not change for it.
- [question 6](#6-td_plugin_web_ui_options_placed_per_ui_options_table):
  the dialog shows each option where Table 12 puts it.
- [question 7](#7-td_adr_names_registry_in_pve_testing_issues):
  pve-testing's `issues/` folder registers the names of this document.
- [question 8](#8-td_plugin_api_lowest_version_9_kept): the lowest version
  stays 9. The package runs from Proxmox VE 8, whose pve-storage is the first
  to declare every option the plugins list
  ([question 18](#18-td_docs_proxmox_ve_8_named_lowest_release)).
- [question 9](#9-td_lab_pve_91_cluster_upgraded_for_testing): the Testing
  steps run on the lab cluster, which the user upgrades.
- [question 10](#10-td_plugin_multipath_blacklist_left_to_later_record):
  the multipath blacklist is left to a later record.
- [question 11](#11-td_plugin_create_subdirs_hidden_for_iscsi): the iSCSI
  dialog leaves out `create-subdirs`, which has no effect there.
- [question 12](#12-td_docs_plugin_on_every_node_before_content_type_restriction):
  the documentation and the release notes say to install the new plugin on
  every node before a storage is restricted to a new content type.
- [question 13](#13-td_docs_delete_timeout_default_and_limit_corrected): the
  schema and the iSCSI guide give the default and the limit of
  `delete_timeout` that the code applies.
- [question 14](#14-td_plugin_property_titles_listed_in_ui_options): the
  column Title of Table 12 gives the 40 titles, which the user reviews.
- [question 15](#15-td_docs_series_released_as_1_2_0): the series goes into
  release 1.2.0, whose release commit bumps the version.
- [question 16](#16-td_plugin_series_merged_to_main_released_later): the
  series goes directly into `main`, and is released later with other changes.
- [question 17](#17-td_docs_upgrade_order_in_plugin_installation_and_updating):
  the note on the upgrade order goes into
  `docs/Plugin-installation-and-updating.md`.
- [question 18](#18-td_docs_proxmox_ve_8_named_lowest_release): the
  documentation names Proxmox VE 8 as the lowest release. Nothing stops an
  install on Proxmox VE 7.
- [question 19](#19-td_plugin_release_waits_for_lab_testing_steps): release
  1.2.0 waits for the Testing steps on the upgraded lab.
- [question 20](#20-td_plugin_content_types_offered_at_any_version): both
  plugins list the three content types at any version.
- [question 21](#21-td_docs_mixed_plugin_versions_not_supported): mixed plugin
  releases in a cluster are not supported, and no lab step tests an old node.
- [question 22](#22-td_plugin_delete_timeout_declared_integer):
  `delete_timeout` is declared as `integer`.
- [question 23](#23-td_docs_jdssc_call_limit_named_on_engineering_page): the
  engineering page names the 117-second limit of every jdssc call.
- [question 24](#24-td_docs_root_readme_left_unchanged): `README.md` in the
  root of the project stays unchanged.
- [question 25](#25-td_plugin_port_and_lun_options_integer_and_advanced):
  `luns_per_target`, `control_port` and `data_port` are declared as `integer`,
  and all three sit under Advanced.
- [question 26](#26-td_plugin_ssl_cert_verify_default_1): `ssl_cert_verify`
  gets the default `1`.
- [question 27](#27-td_docs_same_plugin_release_on_every_node): the rule
  allows any plugin release from 1.2.0 on, the same on every node.
- [question 28](#28-td_docs_engineering_page_types_integer): the engineering
  page gives its five properties the type `integer`.
- [question 29](#29-td_adr_names_registry_committed_with_series): the registry
  of names in pve-testing is committed with the series.
- [question 30](#30-td_lab_nfs_rollback_step_running_vm_state_and_container):
  Testing step 4 rolls back a running VM with its state, and a container, on
  the NFS storage.
- [question 31](#31-td_docs_same_plugin_version_recommended_on_every_install_page): every current installation page recommends the same plugin version on every node.
- [question 32](#32-td_adr_record_committed_before_series): this document is committed before the series.

## Tactical concerns
[Tactical_concerns](#tactical-concerns)

### Open questions
[Open_questions](#open-questions)

Open: none. The questions keep their numbers in
[Tactical decisions](#tactical-decisions).

### Tactical decisions
[Tactical_decisions](#tactical-decisions)

#### 1 `td_adr_record_number_0009_shared_with_nvmeof_design`

**Question**
Which number does this document take?

**Decision**
0009. The NVMe-oF plugin design has the same number
(`docs/design/0009-nvmeof-plugin-design.md`, on branch `nvmeof-plugin`).

**Original decision**
> it will have it 0009
> I know that it will intersect with nvme one, but for now nvme is delayed because updating to latest version have higher priority

**Decided by**
the user

**References**
[Relationship to other designs](#relationship-to-other-designs)

#### 2 `td_plugin_api_v17_support_before_nvmeof_plugin`

**Question**
Which work comes first?

**Choices**

- the NVMe-oF plugin;
- the support of storage API version 17.

**Decision**
The support of version 17 comes first. The NVMe-oF plugin waits.

**Original decision**
> for now nvme is delayed because updating to latest version have higher priority

**Decided by**
the user

**References**
[Relationship to other designs](#relationship-to-other-designs)

#### 3 `td_adr_priorities_order_confirmed`

**Question**
Is the order of the priorities right? The author proposed it, and the options
are weighed against it.

**Decision**
The order stands as [Priorities](#priorities) gives it.

**Original decision**
> regarding question 3 --- priorities look fine to me

**Decided by**
the user

**References**
[Priorities](#priorities); [Options considered](#options-considered)

#### 4 `td_plugin_option_volume_types_adopted`

**Question**
Which option does the Decision take?

**Choices**

- [aopt_plugin_api_v17_version_raised_only](#aopt_plugin_api_v17_version_raised_only);
- [aopt_plugin_api_v17_volume_types_adopted](#aopt_plugin_api_v17_volume_types_adopted);
- [aopt_plugin_api_v17_volume_types_adopted_properties_isolated](#aopt_plugin_api_v17_volume_types_adopted_properties_isolated).

**Decision**
[aopt_plugin_api_v17_volume_types_adopted](#aopt_plugin_api_v17_volume_types_adopted).
Both plugins take the volume types, the content types and the description of
their properties for the web UI. The properties stay shared. The user's
"option 2" is the second of the three options, in the order of
[Options considered](#options-considered).

**Original decision**
> go with option 2

**Decided by**
the user, after an explanation of what the volume types do

**References**
[Options considered](#options-considered); [Decision](#decision)

#### 5 `td_docs_san_wipe_warned_in_operator_guides`

**Question**
Should this work keep pve-storage from offering JovianDSS LUNs for a wipe?

**Choices**

- stop attaching the disks a guest does not use, in a stage of its own: the
  plugin's sessions stop scanning the whole target, and the plugin adds
  only the LUN it activates. This changes the activation code of
  [Volume activation with reactivation](../design/0007-volume-activation-with-reactivation.md),
  with its own risks and Testing steps;
- ask pve-storage for a method by which a plugin claims its LUNs, and
  implement it here: pve-storage has no such method today. This project
  does not control that change, and the series waits for it;
- warn in the operator guides: the guides name the vendor `SCST_` and the
  target prefix of JovianDSS LUNs, and say not to wipe them. The data loss
  stays possible;
- leave it to a later record: this series stays as it is. The data loss
  stays possible until that record is implemented.

**Decision**
The iSCSI guide warns of the wipe, and the plugin code stays as it is
([impl_docs_api_v17_support](#impl_docs_api_v17_support),
[dataloss_pve_storage_san_wipe_takes_attached_joviandss_lun_as_unused](#dataloss_pve_storage_san_wipe_takes_attached_joviandss_lun_as_unused)).
The data loss stays possible ([risk 7](#risks)).

**Original decision**
> on the question 5
>
> warn in the operator guides: the guides name the vendor  SCST_  and the
> target prefix of JovianDSS LUNs, and say not to wipe them. The data loss
> stays possible;

**Decided by**
the user

**References**
[impl_docs_api_v17_support](#impl_docs_api_v17_support);
[dataloss_pve_storage_san_wipe_takes_attached_joviandss_lun_as_unused](#dataloss_pve_storage_san_wipe_takes_attached_joviandss_lun_as_unused);
[Future work: SAN LUN inventory](#future-work-san-lun-inventory);
[risk 7](#risks); Testing step 13; pve-storage commits `2e5f0af` and
`c5529ca`; pve-manager commit `c5fc7599`

#### 6 `td_plugin_web_ui_options_placed_per_ui_options_table`

**Question**
Which settings should the storage dialog show only under Advanced, and which
should it leave out?

**Choices**

- move every property the operator guides do not describe: the main section
  shows only what the guides describe. An operator who tunes a timeout or
  the copy block size has to tick Advanced first;
- move only the five properties of the engineering page and the 12 lock
  properties: `config`, `jdssc_timeout` and `data_copy_bs` stay in the main
  section and make it longer;
- hide some properties and move others, as the column Shown of Table 12 gives
  them: `config`, `delete_timeout`, `server` and every option whose name
  starts with `jdssc_` or `multipath_` leave the dialog. Besides `config`,
  `delete_timeout` and `server`, those are the 12 lock properties, the five
  properties of the engineering page and `jdssc_timeout`. `server` is
  required, so the dialog still shows it when a storage is added, and leaves
  it out on edit. `block_size`, `bwlimit`, `cluster_prefix`, `data_copy_bs`,
  `data_port`, `debug`, `log_file` and `luns_per_target` move to the advanced
  section, and so do `content-dirs` and `create-subdirs` for the iSCSI plugin.
  An operator who tunes a lock, a REST retry, the jdssc timeout or the delete
  timeout sets it with `pvesm set` or in `/etc/pve/storage.cfg`. The dialog
  then does not show that the value differs from its default. `cluster_prefix`
  is fixed, so an operator who shares a pool between clusters ticks Advanced
  when adding the storage. The flag comes with the same libpve-storage-perl
  9.1.17 as the dialog's metadata, so no node shows the dialog without it;
- move none: every option stays in one long section, as pve-manager shows it
  today.

**Decision**
The dialog shows each option where the column Shown of Table 12 puts it
([UI-Options](#ui-options)). `config`, `delete_timeout`, `server` and every
option whose name starts with `jdssc_` or `multipath_` leave the dialog, 21
options in all. `block_size`, `bwlimit`, `cluster_prefix`, `data_copy_bs`,
`data_port`, `debug`, `log_file` and `luns_per_target` go under Advanced, and
so do `content-dirs` and `create-subdirs` for the iSCSI plugin. The other 26
options stay in the main section. Each plugin lists in `hidden-properties` and
`advanced-properties` only the options of its own `options()`
([impl_plugin_web_ui_metadata_display_name_titles_advanced](#impl_plugin_web_ui_metadata_display_name_titles_advanced)).
[Question 11](#11-td_plugin_create_subdirs_hidden_for_iscsi) later hides
`create-subdirs` for the iSCSI plugin instead, and
[question 25](#25-td_plugin_port_and_lun_options_integer_and_advanced) moves
`control_port` under Advanced.

**Original decision**
> yes, add hiding as a choice to question 6

> hidden
> config
>
> clauster_prefix --advanced

> hidden
>
> all jdssc_ options
> all multipath_ options
>
> advanced
> debug log_file

> advanced
> block_size, bwlimit, data_port, luns_per_target
>
> hidden
> delete_timeout

> move 'server' into hidden

> 6 please reference table provided in UI options

**Decided by**
the user: the rows of `block_size`, `bwlimit`, `cluster_prefix`, `config`,
`data_port`, `debug`, `delete_timeout`, `log_file`, `luns_per_target` and
`server`, and of every option whose name starts with `jdssc_` or `multipath_`
one by one, and the other rows as the author proposed them

**References**
[UI-Options](#ui-options), Table 12;
[impl_plugin_web_ui_metadata_display_name_titles_advanced](#impl_plugin_web_ui_metadata_display_name_titles_advanced);
[risk 5](#risks); Testing step 11;
[gap_lab_custom_plugin_storage_dialog](#gap_lab_custom_plugin_storage_dialog);
pve-storage commits `0fe12a4` and `2d2a703`

#### 7 `td_adr_names_registry_in_pve_testing_issues`

**Question**
Where should this project keep the list of names its records use?

**Choices**

- create an `issues/` directory in pve-testing, as kub-testing has for the
  CSI plugin: each record then also changes pve-testing, and the names sit
  beside the lab's tests;
- keep a file under `docs/adr/`: the list lives with the records, and each
  record updates it in the same commit;
- keep no list: each record holds its own names, and nothing checks that two
  records do not use the same name.

**Decision**
The registry of names is the folder `issues/` of pve-testing, as
`kub-testing/issues/` is for the CSI plugin. It holds one file per kind, in
the five columns of kub-testing's registry, so that
`joviandss-kubernetescsi/docs/adr/tools/check_names.py` reads both. It
registers the 24 `bug_`, `dataloss_`, `gap_`, `rule_` and `impl_` names of
this document. A later record registers its names there in the same change
that brings them. The `td_`, `aopt_` and `tbl_` names stay with their record,
as in kub-testing.
[Question 29](#29-td_adr_names_registry_committed_with_series) later has the
registry committed together with the series.

**Original decision**
> 7 please add apropriate folder in pve-testing

**Decided by**
the user

**References**
Table 9; pve-testing `issues/README.md`; `kub-testing/issues/README.md`

#### 8 `td_plugin_api_lowest_version_9_kept`

**Question**
What is the oldest pve-storage the package must keep working on?

**Choices**

- keep version 9, as today: every node whose pve-storage loads the plugins
  keeps loading them;
- raise the lowest version to 12, Proxmox VE 9: older nodes stop loading the
  plugins after the package upgrade;
- keep version 9 in the code, and name Proxmox VE 9 as the only supported
  release in the documentation.

**Decision**
Version 9 stays the lowest version both plugins answer. It came with
libpve-storage-perl 7.0-4, early in Proxmox VE 7.0. The libpve-storage-perl
releases 7.0-1 to 7.0-3 had version 8. The package itself runs only from
libpve-storage-perl 8.0.0~1, the first release of Proxmox VE 8. A node at
storage API 10 need not run Proxmox VE 8: libpve-storage-perl 7.0-14 to 7.4-4
report 10 too. The plugins list `create-base-path` and `create-subdirs`, which
pve-storage declares from 8.0.0~1
([question 18](#18-td_docs_proxmox_ve_8_named_lowest_release)). The fallbacks
of the type helpers have to work on every release from there.

**Original decision**
> 8 keep 9 as the oldest

**Decided by**
the user

**References**
[impl_plugin_api_version_17_reported](#impl_plugin_api_version_17_reported);
[rule_plugin_one_package_runs_on_api_9_to_17](#rule_plugin_one_package_runs_on_api_9_to_17);
[gap_lab_node_with_storage_api_below_15](#gap_lab_node_with_storage_api_below_15);
pve-storage commits `3cc29a0`, `a799f75`, `e2dc01a` and `280bb6b`

#### 9 `td_lab_pve_91_cluster_upgraded_for_testing`

**Question**
Which lab nodes should run the Testing steps?

**Choices**

- upgrade two lab nodes, and keep the third on libpve-storage-perl 9.1.16
  until steps 10 and 12 have run;
- build a second cluster for this series;
- upgrade the whole lab cluster, and leave out step 12 and the check of
  step 10 on an older node.

**Decision**
The Testing steps run on the lab cluster. The user upgrades the whole cluster
to the releases its package source offers ([Measurements](#measurements)).
Once every node is upgraded, no node of the cluster is below
libpve-storage-perl 9.1.17 or pve-manager 9.2.29. Step 12 and the check of
step 10 on an older node then have no node to run on.

**Original decision**
> I will upgrade 91 clusters

> I will upgrade it

The second answer came when the author asked whether one node should stay on
9.1.16 for steps 10 and 12.

**Decided by**
the user, who also does the upgrade

**References**
[Testing](#testing); [risk 3](#risks);
[gap_lab_node_with_storage_api_v17](#gap_lab_node_with_storage_api_v17);
[gap_lab_custom_plugin_storage_dialog](#gap_lab_custom_plugin_storage_dialog);
[Measurements](#measurements)

#### 10 `td_plugin_multipath_blacklist_left_to_later_record`

**Question**
Should this work let multipath take the LUNs of other arrays on a node with
the plugin?

**Choices**

- fix it here, in a stage of its own: the series gets one more stage, with
  its own risks and Testing steps. The fix changes the plugin's drop-in,
  whose blacklist is 11 lines
  ([`configs/multipath/open-e-joviandss.conf:25-35`](../../configs/multipath/open-e-joviandss.conf#L25-L35)).
  Showing it needs a lab node that sees a LUN of another array;
- leave it to a later record: this series stays as it is. On a node with
  the plugin, the LUNs of other arrays get no multipath map until that
  record is implemented.

**Decision**
A later record takes the blacklist, and this series leaves the plugin's
multipath drop-in as it is
([bug_plugin_multipath_conf_blacklists_luns_of_every_other_array](#bug_plugin_multipath_conf_blacklists_luns_of_every_other_array)).
Until that record is implemented, multipath gives the LUNs of other arrays no
map on a node with the plugin. pve-storage reports each such LUN that it adds
to multipath as refused.

**Original decision**
> on question 10 leave it to a later record

**Decided by**
the user

**References**
[bug_plugin_multipath_conf_blacklists_luns_of_every_other_array](#bug_plugin_multipath_conf_blacklists_luns_of_every_other_array);
[Future work: cluster-wide multipath configuration](#future-work-cluster-wide-multipath-configuration);
[`configs/multipath/open-e-joviandss.conf:25-35`](../../configs/multipath/open-e-joviandss.conf#L25-L35);
pve-storage commit `51b8a5c`

#### 11 `td_plugin_create_subdirs_hidden_for_iscsi`

**Question**
Should the dialog hide `create-subdirs` for the iSCSI plugin, where it has no
effect?

**Choices**

- hide it for the iSCSI plugin: the iSCSI dialog loses a field that does
  nothing. `pvesm` still accepts it, so a storage that sets it is unchanged;
- keep it under Advanced, as question 6 decided: the dialog keeps a field
  that does nothing, as `pvesm` does today;
- take it out of the iSCSI plugin's `options()`: neither the dialog nor
  `pvesm` offers it. A storage that sets it loads with a warning about an
  unexpected property on every read of the configuration, and the value is
  dropped (pve-common `src/PVE/SectionConfig.pm:1211`, `:1524-1545`).

**Decision**
The iSCSI plugin lists `create-subdirs` in `hidden-properties`, so its dialog
leaves the option out. The NFS plugin keeps it in the main section. The iSCSI
plugin's `options()` keeps it, so `pvesm` accepts it and a storage that sets
it is unchanged. It changes the `create-subdirs` row of Table 12, which
[question 6](#6-td_plugin_web_ui_options_placed_per_ui_options_table) set to
`advanced` for the iSCSI plugin
([impl_plugin_web_ui_metadata_display_name_titles_advanced](#impl_plugin_web_ui_metadata_display_name_titles_advanced)).

**Original decision**
> 11 hide it for iscsi

**Decided by**
the user

**References**
Table 12, row `create-subdirs`;
[`OpenEJovianDSSPlugin.pm:379`](../../OpenEJovianDSSPlugin.pm#L379) and
[`:1780-1814`](../../OpenEJovianDSSPlugin.pm#L1780-L1814);
[question 6](#6-td_plugin_web_ui_options_placed_per_ui_options_table)

#### 12 `td_docs_plugin_on_every_node_before_content_type_restriction`

**Question**
Should an operator upgrade the plugin on every node before restricting a
storage to one of the new content types?

**Choices**

- say it in the guides and the changelog entry: the plugin goes on every
  node before a storage is restricted. Two sentences in stage 4. Nothing
  enforces the order;
- leave it as an unguarded part of risk 4: the guides name only pve-manager
  9.2.29, and a node with the old plugin can still leave a restricted NFS
  storage out, or empty an iSCSI one.

**Decision**
Yes, and the documentation says so.
[Question 21](#21-td_docs_mixed_plugin_versions_not_supported) later makes it
a rule, which [question 27](#27-td_docs_same_plugin_release_on_every_node)
words: every node of a cluster runs the same plugin release, 1.2.0 or later.
The release notes in `debian/changelog`, the page
`docs/Plugin-installation-and-updating.md`
([question 17](#17-td_docs_upgrade_order_in_plugin_installation_and_updating))
and the `content` sections of both guides say to install the new plugin on
every node before a storage is restricted to `vm-vol`, `vm-state` or `ct-vol`.
Consequences names it too. Nothing in the code enforces the order
([risk 4](#risks), [impl_docs_api_v17_support](#impl_docs_api_v17_support)).

**Original decision**
> yes, please add this note, also it will have to go to release notes so please and it to consequences as well

**Decided by**
the user

**References**
[risk 4](#risks); [impl_docs_api_v17_support](#impl_docs_api_v17_support);
pve-storage `src/PVE/Storage/Plugin.pm:564-578` and `:690-691`, and
`src/PVE/API2/Storage/Config.pm:31-41`

#### 13 `td_docs_delete_timeout_default_and_limit_corrected`

**Question**
Should this work correct the documented default of `delete_timeout`?

**Choices**

- correct the schema and the guide: the default reads 118, and the guide
  says that a value above 117 has no effect instead of advising a higher
  one. One schema line in stage 3 and one guide section in stage 4;
- let a delete run longer than 117 seconds: this changes the limit of
  `Common.pm:1424`, which the lock design sets so that a call ends within
  the cluster lock. It needs a design of its own;
- leave it to a later record: the documentation keeps a default that the
  code does not use.

**Decision**
The schema of `delete_timeout` and the iSCSI guide are corrected to what the
code does. The default reads 118 seconds, and both say that the code cuts the
timeout of every jdssc call to 117 seconds and stops jdssc a second later, so
a larger value has no effect. The guide drops its advice to raise the value.
The code stays as it is
([impl_plugin_web_ui_metadata_display_name_titles_advanced](#impl_plugin_web_ui_metadata_display_name_titles_advanced),
[impl_docs_api_v17_support](#impl_docs_api_v17_support)).

**Original decision**
> 13 correct the documentation

**Decided by**
the user

**References**
Table 12, row `delete_timeout`;
[`OpenEJovianDSSPlugin.pm:246-253`](../../OpenEJovianDSSPlugin.pm#L246-L253);
[`docs/Plugin-configuration.md:244-252`](../Plugin-configuration.md#L244-L252);
[`OpenEJovianDSS/Common.pm:485`](../../OpenEJovianDSS/Common.pm#L485) and
[`:1424-1425`](../../OpenEJovianDSS/Common.pm#L1424-L1425)

#### 14 `td_plugin_property_titles_listed_in_ui_options`

**Question**
Who writes the titles of the 40 properties?

**Choices**

- write them here: Table 12 gets a column Title, which the author drafts and
  the user reviews. Stage 3 copies it, and Testing step 11 checks it;
- leave them to the implementer: the pull request carries them, and its
  review checks the words. Stage 3 checks only that each of the 40 has a
  title;
- title only the 25 described properties: the 15 others keep labels made
  from their names, and only `data_copy_bs` of them shows such a label.

**Decision**
Table 12 gets a column Title, and stage 3 gives each of the 40 JovianDSS
properties the title it lists. The author drafted the titles from the names
and descriptions of the operator guides and the engineering page, and from the
code for the 15 properties they do not describe. The user reviews them before
stage 3 is implemented. Testing step 11 checks the labels of the dialog
against the column
([impl_plugin_web_ui_metadata_display_name_titles_advanced](#impl_plugin_web_ui_metadata_display_name_titles_advanced)).

**Original decision**
> 14 you can check @../Plugin-configuration.md and @../Plugin-configuration-NFS.md  for option name and description
> your idea with additn column title is a good one, please do

**Decided by**
the user; the titles are the author's draft, which the user reviews

**References**
Table 12, column Title; `docs/Plugin-configuration.md`;
`docs/Plugin-configuration-NFS.md`; `docs/Plugin-configuration-engineering.md`

#### 15 `td_docs_series_released_as_1_2_0`

**Question**
Which package version carries this series, and does the series bump it?

**Choices**

- bump it in the series, to a version the user names: stage 4 changes the
  six files and the changelog, and Table 6 lists them;
- leave the bump to a release commit after the series, outside this
  document: stage 4 writes the text of the changelog entry, and the release
  commit gives it its version.

**Decision**
The series goes into release 1.2.0, with other changes. It does not bump the
version: the release commit sets 1.2.0-0 in `VERSION`, `debian/control`, both
plugin modules, `jdssc/setup.py` and `jdssc/jdssc/jovian_common/driver.py`,
the six files that carry the version. Stage 4 writes the series' part of the
`debian/changelog` entry for 1.2.0
([impl_docs_api_v17_support](#impl_docs_api_v17_support),
[question 16](#16-td_plugin_series_merged_to_main_released_later)).

**Original decision**
> 15 this change will go into 1.2.0

**Decided by**
the user; that the release commit, not the series, bumps the version is the
author's reading of the answers to questions 15 and 16

**References**
`debian/changelog`; commit `29c3e9c`

#### 16 `td_plugin_series_merged_to_main_released_later`

**Question**
May the series be merged before the Testing steps have run on the lab?

**Choices**

- implement and unit-test now, merge, and hold the release until steps 2 to
  11 and 13 pass: the branch moves on, and no package ships untested on
  version 17;
- hold the merge until those steps pass: the series waits on the lab
  upgrade;
- merge and release, and run the steps afterwards: a fault on version 17
  reaches operators first (priority 6).

**Decision**
The series goes directly into `main` once it is implemented and passes its
unit tests. It is not released at the merge: other changes join it, and they
are released together as 1.2.0
([question 15](#15-td_docs_series_released_as_1_2_0)). The Testing steps run
on the lab once the lab is upgraded
([question 9](#9-td_lab_pve_91_cluster_upgraded_for_testing)). The release
waits for them
([question 19](#19-td_plugin_release_waits_for_lab_testing_steps)).

**Original decision**
> 16 series will go directly into the main
>    it will not be released after merge, as other changes will be added as well

**Decided by**
the user

**References**
[What changes](#what-changes); [Testing](#testing);
[gap_lab_node_with_storage_api_v17](#gap_lab_node_with_storage_api_v17)

#### 17 `td_docs_upgrade_order_in_plugin_installation_and_updating`

**Question**
Which page should carry the note on the upgrade order?

**Choices**

- put the note in `docs/Plugin-installation-and-updating.md`: operators find
  it where the other pages send them;
- keep `docs/updating.md`, and link it from
  `docs/Plugin-installation-and-updating.md`: one more link, and the old
  page stays the place for upgrade notes;
- put it in both: the note appears twice, and the two copies can drift
  apart.

**Decision**
The note on the upgrade order goes into
[`docs/Plugin-installation-and-updating.md`](../Plugin-installation-and-updating.md),
in a section of its own on updating a cluster. `docs/Home.md` and
`docs/Quick-Start-iSCSI.md` link that page for installing and updating.
`docs/updating.md` stays as it is
([impl_docs_api_v17_support](#impl_docs_api_v17_support),
[question 12](#12-td_docs_plugin_on_every_node_before_content_type_restriction)).

**Original decision**
> 17 docs/Plugin-installation-and-updating.md

**Decided by**
the user

**References**
[`docs/Home.md:11`](../Home.md#L11);
[`docs/Quick-Start-iSCSI.md:62`](../Quick-Start-iSCSI.md#L62)

#### 18 `td_docs_proxmox_ve_8_named_lowest_release`

**Question**
Should the package refuse to install where it cannot load?

**Choices**

- correct the text only: this document and the operator documentation name
  Proxmox VE 8 as the lowest release. Nothing stops an install on Proxmox VE
  7;
- also add `libpve-storage-perl (>= 8.0.0~1)` to `Depends` in
  `debian/control`: apt refuses the package on Proxmox VE 7. One line in
  stage 4, and one row in Table 6;
- make the package load on Proxmox VE 7: the plugins list the options only
  where pve-storage declares them. This is beyond this document, and no lab
  node can show it.

**Decision**
This document and the operator documentation name Proxmox VE 8, with
libpve-storage-perl 8.0.0~1, as the lowest release the package runs on. The
feature table of `docs/Home.md` gets a row for it, and
[`docs/Plugin-installation-and-updating.md`](../Plugin-installation-and-updating.md)
says it next to its note that the plugin must be installed on every node. The
package gets no new dependency, so nothing stops an install on Proxmox VE 7
([risk 8](#risks), [impl_docs_api_v17_support](#impl_docs_api_v17_support)).
The plan first gave the root `README.md` a row too.
[Question 24](#24-td_docs_root_readme_left_unchanged) leaves that file
unchanged.

**Original decision**
> on the question 18
> correct the text only: this document and the operator documentation name
> Proxmox VE 8 as the lowest release. Nothing stops an install on Proxmox VE
> 7;

**Decided by**
the user

**References**
[question 8](#8-td_plugin_api_lowest_version_9_kept); pve-storage commit `7c24229`; pve-common
`src/PVE/SectionConfig.pm:789-791`; libpve-storage-perl 7.1-2,
`PVE/Storage.pm:102`; [`debian/control:6`](../../debian/control#L6)

#### 19 `td_plugin_release_waits_for_lab_testing_steps`

**Question**
Must the Testing steps pass before release 1.2.0?

**Choices**

- hold release 1.2.0 until steps 2 to 11 and 13 pass on the upgraded lab:
  the release waits on the lab upgrade;
- release when the other changes are ready, whether the steps have run or
  not: a fault on version 17 can reach operators first, and a risk of its
  own names it.

**Decision**
Release 1.2.0 waits until [Testing](#testing) steps 2 to 11 and 13 pass on the
upgraded lab, apart from the check of step 10 on an older node, which no node
of the upgraded lab can run
([question 9](#9-td_lab_pve_91_cluster_upgraded_for_testing)). The series can
be merged into `main` before that
([question 16](#16-td_plugin_series_merged_to_main_released_later)).

**Original decision**
> 19 yes, tests must pass

**Decided by**
the user

**References**
[Testing](#testing); [question 16](#16-td_plugin_series_merged_to_main_released_later);
[gap_lab_node_with_storage_api_v17](#gap_lab_node_with_storage_api_v17)

#### 20 `td_plugin_content_types_offered_at_any_version`

**Question**
Should the plugins offer the new content types only where pve-storage is at
version 17?

**Choices**

- keep the gate: `plugindata` below 17 lists the content types of today, as
  stage 2's What must hold says;
- drop it: both plugins always list the three, about five lines fewer in
  each, and stage 2's What must hold no longer speaks of versions below 17.

**Decision**
Both plugins list `vm-vol`, `vm-state` and `ct-vol` in `plugindata` whatever
the version, with no gate. An older pve-storage uses a plugin's content list
only to filter a storage's `content` and `content-dirs`, and refuses the three
as content anywhere else, so it ignores them without a message
([impl_plugin_content_types_vm_vol_vm_state_ct_vol_offered](#impl_plugin_content_types_vm_vol_vm_state_ct_vol_offered)).

**Original decision**
> is that the case please remove conditional addition of this options and make them part of the code

**Decided by**
the user

**References**
libpve-storage-perl 9.1.11 and 9.1.16, `src/PVE/Storage/Plugin.pm`
(`verify_content` and `decode_value`); libpve-storage-perl 8.0.0~1

#### 21 `td_docs_mixed_plugin_versions_not_supported`

**Question**
Should the lab test what a node with the old plugin does with a storage limited
to a new content type?

**Choices**

- test it, and hold release 1.2.0 until it passes: the warning is checked
  before operators read it, and the release waits for one more test;
- test it, but do not hold the release for it: the warning may ship before
  it is checked;
- do not test it: Testing lists it among what the steps cannot reach, and
  the warning rests on reading the code.

**Decision**
No step tests it. The documentation instead says that every node of a cluster
has to run plugin 1.2.0, and that a cluster with mixed plugin versions is not
supported: the new section of `docs/Plugin-installation-and-updating.md` and
the changelog entry say so. What a node with the old plugin does stays
described from reading the code, as the reason for the rule.
[Question 27](#27-td_docs_same_plugin_release_on_every_node) states the rule
as the same plugin release, 1.2.0 or later, on every node. Testing lists the
case among what the steps cannot reach
([impl_docs_api_v17_support](#impl_docs_api_v17_support), [risk 4](#risks)).

**Original decision**
> 21 no, the guide have to instruct user that all nodes in a cluster have to be update to the version 1.2.0
>    mixed slusters are not supported

**Decided by**
the user

**References**
[question 12](#12-td_docs_plugin_on_every_node_before_content_type_restriction); [risk 4](#risks); [Testing](#testing)

#### 22 `td_plugin_delete_timeout_declared_integer`

**Question**
Should `delete_timeout` be declared as an integer?

**Choices**

- make it `integer` in stage 3, and the guide's type with it: a storage that
  sets a value that is not a whole number then loads with a warning, and the
  value is dropped;
- leave `int`: any value is accepted, as today.

**Decision**
Stage 3 declares `delete_timeout` as `integer`, and stage 4 gives its type as
`integer` in the iSCSI guide. A storage that sets a value that is not a whole
number then loads with a warning, and the value is dropped
([impl_plugin_web_ui_metadata_display_name_titles_advanced](#impl_plugin_web_ui_metadata_display_name_titles_advanced),
[impl_docs_api_v17_support](#impl_docs_api_v17_support)).

**Original decision**
> 22 make int

> 22 make integer

**Decided by**
the user

**References**
[`OpenEJovianDSSPlugin.pm:246-253`](../../OpenEJovianDSSPlugin.pm#L246-L253);
pve-common `src/PVE/JSONSchema.pm:1278`;
[question 13](#13-td_docs_delete_timeout_default_and_limit_corrected)

#### 23 `td_docs_jdssc_call_limit_named_on_engineering_page`

**Question**
Should the engineering page stop advising a higher `jdssc_timeout`?

**Choices**

- correct the page in stage 4, as for `delete_timeout`: one paragraph;
- leave it to a later record: the page keeps advice that has no effect above
  117 seconds.

**Decision**
Stage 4 names the hard limit on the engineering page: every jdssc call is cut
to 117 seconds, whatever `jdssc_timeout` or `delete_timeout` says. The page's
advice to raise `jdssc_timeout` stays, and holds only up to that limit
([impl_docs_api_v17_support](#impl_docs_api_v17_support)).

**Original decision**
> 23 please mention hard limit for delete timeout on engineering page

**Decided by**
the user; that the note also bounds the advice on `jdssc_timeout`, which the
question was about, is the author's reading of the answer

**References**
`docs/Plugin-configuration-engineering.md:62-65` and `:239-241`;
[`OpenEJovianDSS/Common.pm:1424-1425`](../../OpenEJovianDSS/Common.pm#L1424-L1425);
[question 13](#13-td_docs_delete_timeout_default_and_limit_corrected)

#### 24 `td_docs_root_readme_left_unchanged`

**Question**
Should the README say from which release the new content types come?

**Choices**

- add "from 1.2.0" to the three types in both tables;
- list them plainly: `main` describes the next release.

**Decision**
`README.md` in the root of the project stays as it is. It gets neither the
three content types nor the row of the lowest Proxmox VE release.
`docs/Home.md` gets both, as stage 4 says
([impl_docs_api_v17_support](#impl_docs_api_v17_support)).

**Original decision**
> 24 please do not change README in root of the project

**Decided by**
the user; that `docs/Home.md` still gets both changes is the author's reading of
the answer

**References**
[`README.md:35`](../../README.md#L35); [`docs/Home.md:41`](../Home.md#L41);
[question 18](#18-td_docs_proxmox_ve_8_named_lowest_release)

#### 25 `td_plugin_port_and_lun_options_integer_and_advanced`

**Question**
Should `luns_per_target`, `control_port` and `data_port` be declared as integers
too?

**Choices**

- declare the three as `integer` in stage 3, and the types in the guides
  with them: a storage that sets a value that is not a whole number then
  loads with a warning, and the value is dropped;
- leave them `int`: any value is accepted, as today.

**Decision**
Stage 3 declares `luns_per_target`, `control_port` and `data_port` as
`integer`, and stage 4 gives their types as `integer` in the guides. The three
go under Advanced in the dialog: `control_port` moves there in both plugins,
where `luns_per_target` and `data_port` already were (Table 12,
[impl_plugin_web_ui_metadata_display_name_titles_advanced](#impl_plugin_web_ui_metadata_display_name_titles_advanced)).

**Original decision**
> 25 yes, also please make luns_per_target ,  control_port  and  data_port as advanced

**Decided by**
the user

**References**
[`OpenEJovianDSSPlugin.pm:179`](../../OpenEJovianDSSPlugin.pm#L179),
[`:270`](../../OpenEJovianDSSPlugin.pm#L270) and
[`:281`](../../OpenEJovianDSSPlugin.pm#L281);
[question 22](#22-td_plugin_delete_timeout_declared_integer)

#### 26 `td_plugin_ssl_cert_verify_default_1`

**Question**
Should `ssl_cert_verify` get the default 1, so that a box left unticked when a
storage is added is saved?

**Choices**

- give `ssl_cert_verify` the default `1` in stage 3: an unticked box in the
  add dialog is stored as `ssl_cert_verify 0`, and a storage without the
  option behaves as today;
- leave it without a default: the add dialog drops an unticked box, and an
  operator cannot choose there not to verify a certificate.

**Decision**
Stage 3 gives `ssl_cert_verify` the default `1`, the value the code applies
when the option is unset (`OpenEJovianDSS/Common.pm:474-479`, `:1308-1311`;
jdssc `jdssc/jdssc/jovian_common/rest_proxy.py:95`). The add dialog then
stores an unticked box as `ssl_cert_verify 0`, where it dropped it before
(pve-manager `www/manager6/storage/CustomEdit.js:139-156`). Testing step 11
checks it.

**Original decision**
> 1 yes

**Decided by**
the user

**References**
[impl_plugin_web_ui_metadata_display_name_titles_advanced](#impl_plugin_web_ui_metadata_display_name_titles_advanced); Testing step 11

#### 27 `td_docs_same_plugin_release_on_every_node`

**Question**
May a cluster run a plugin release later than 1.2.0?

**Choices**

- state it as the same release, 1.2.0 or later, on every node: a cluster of
  1.2.0 and 1.2.1 nodes is mixed, and a cluster of 1.2.1 nodes only is
  supported;
- keep "every node runs plugin 1.2.0": read literally, it forbids every later
  release.

**Decision**
The rule reads: every node of a cluster runs the same plugin release, 1.2.0 or later.
A cluster with mixed plugin releases is not supported.
Both guides, the new section of `docs/Plugin-installation-and-updating.md` and the changelog entry say so.
[Question 31](#31-td_docs_same_plugin_version_recommended_on_every_install_page) later adds a recommendation of the same plugin version to every installation page.

**Original decision**
> 2 yes

**Decided by**
the user

**References**
[question 21](#21-td_docs_mixed_plugin_versions_not_supported); [impl_docs_api_v17_support](#impl_docs_api_v17_support)

#### 28 `td_docs_engineering_page_types_integer`

**Question**
Should the engineering page give the type `integer` for its five properties?

**Choices**

- change them to `integer` in stage 4, as their schemas say: one line each;
- leave `int`: the engineering page and the guides then name the same type in
  two ways.

**Decision**
Stage 4 gives the five `jdssc_rest_` properties the type `integer` on the
engineering page, as their schemas already say, and as the guides do for the
options of [question 22](#22-td_plugin_delete_timeout_declared_integer) and
[question 25](#25-td_plugin_port_and_lun_options_integer_and_advanced).

**Original decision**
> 3 yes

**Decided by**
the user

**References**
`docs/Plugin-configuration-engineering.md`; [impl_docs_api_v17_support](#impl_docs_api_v17_support)

#### 29 `td_adr_names_registry_committed_with_series`

**Question**
When is the registry of names in pve-testing committed?

**Choices**

- together with the series: the names of this document are registered when the
  series goes into `main`;
- apart from the series, at any time: the registry and the series can disagree
  for a while.

**Decision**
The folder `issues/` of pve-testing is committed together with the series, so
the names of this document are registered when the series goes into `main`
([question 7](#7-td_adr_names_registry_in_pve_testing_issues),
[question 16](#16-td_plugin_series_merged_to_main_released_later)). The folder
already holds every name of this document.

**Original decision**
> 4 yes

**Decided by**
the user

**References**
[question 7](#7-td_adr_names_registry_in_pve_testing_issues); Table 6

#### 30 `td_lab_nfs_rollback_step_running_vm_state_and_container`

**Question**
What should Testing step 4 check, now that no `qm` or `pct` command rolls back
a VM state through the NFS plugin's snapshot path?

**Choices**

- the guest flow: a running VM on the NFS storage is snapshotted with its RAM
  and rolled back, so that its state volume is used and its state restored,
  and a container is snapshotted and rolled back. The snapshot path of a state
  volume is left to the unit tests;
- the container only, and the VM state left to the unit tests;
- a direct call of the storage API on a state volume in the lab.

**Decision**
Step 4 checks the guest flow on the NFS storage. A running VM is snapshotted
with its RAM, and a rollback starts it from the state volume, with its state
restored. A container is snapshotted and rolled back, with its data restored.
The NFS snapshot path of a state volume stays with the unit tests, and Testing
lists it among what the steps cannot reach. Step 4 still holds back release
1.2.0 ([question 19](#19-td_plugin_release_waits_for_lab_testing_steps)).

**Original decision**
> 2 may be idea was to do rollback of container and vm with state? in sence that vm have to be running, snapshot of it have to be done with state disk and later rollback have to be conducted to make sure that state disk is used and vm state being restored

**Decided by**
the user; that the snapshot path of a state volume is left to the unit tests
is the author's reading of the answer

**References**
[Testing](#testing), step 4; qemu-server `src/PVE/QemuConfig.pm:561-568` and
`:577-590`; [question 19](#19-td_plugin_release_waits_for_lab_testing_steps)

#### 31 `td_docs_same_plugin_version_recommended_on_every_install_page`

**Question**
Should every installation page recommend the same plugin version on every node?

**Choices**

- recommend it on every current page that says where to install the plugin, next to its install instruction;
- recommend it only in `docs/Plugin-installation-and-configuration.md`, next to its note that the plugin must be installed on every node;
- leave the installation pages as they are.
  Only the guides, the new section of `docs/Plugin-installation-and-updating.md` and the changelog entry then state the rule.

**Decision**
Every current page that says where to install the plugin recommends the same plugin version on every node of a cluster.
The recommendation stands next to the page's install instruction.
The pages are the two installation pages, the page of the installation script, the three Quick-Start pages and `docs/Home.md` ([impl_docs_api_v17_support](#impl_docs_api_v17_support)).
The pages that describe an older plugin, and the root `README.md`, stay as they are ([question 24](#24-td_docs_root_readme_left_unchanged)).

**Original decision**
> 3 yes, please add that all them all should get recommend installing same version of plugin across entire cluster

**Decided by**
the user.
Which pages count as "all of them" is the author's reading of the answer: the current pages that say where to install the plugin.

**References**
[impl_docs_api_v17_support](#impl_docs_api_v17_support); [question 27](#27-td_docs_same_plugin_release_on_every_node); [question 24](#24-td_docs_root_readme_left_unchanged)

#### 32 `td_adr_record_committed_before_series`

**Question**
When is this document committed?

**Choices**

- before the series;
- together with the series, as the names registry is ([question 29](#29-td_adr_names_registry_committed_with_series)).

**Decision**
This document is committed before the series.
The series is implemented after this document is accepted, as [What changes](#what-changes) says.

**Original decision**
> 4 I will commit it before series

**Decided by**
the user

**References**
[What changes](#what-changes); [question 29](#29-td_adr_names_registry_committed_with_series); Table 6

## What changes
[What_changes](#what-changes)

Deliver the stages as one series of commits, in order.
Each commit builds and passes the unit tests on its own.
Each implementation item is one commit, so the two diffs of [impl_plugin_nfs_snapshot_paths_guest_volume_type_normalised](#impl_plugin_nfs_snapshot_paths_guest_volume_type_normalised) go into one commit.
Stage 1 comes first because it changes nothing at run time.
While the plugins report 15, `guest_volume_vtype` answers `images`, and the helpers take today's branches.
Stage 2 raises the version only once every place of Table 3 accepts the new types.
So no commit of the series reports 17 while some place still refuses them.
Within stage 2, the version comes before the content types.
The commits depend on each other, so a revert goes in the reverse order.
Stage 4 is reverted before stages 2 and 3.
Within stage 2, the content types are reverted before the version.
Stage 2 is reverted before stage 1.
Within stage 1, the items that call the helpers are reverted before the helpers.
Stage 3 does not depend on stages 1 and 2.
It is reverted together with the parts of stage 4 that describe stage 3: the dialog, the types and the default of `delete_timeout`.
The series is implemented after this document is accepted.
This document is committed before the series ([question 32](#32-td_adr_record_committed_before_series)).
The registry of names in pve-testing, `issues/`, is committed together with the series ([question 29](#29-td_adr_names_registry_committed_with_series)).
The series is merged directly into `main`, and is released later as part of 1.2.0, with other changes ([question 16](#16-td_plugin_series_merged_to_main_released_later)).
Release 1.2.0 waits for the Testing steps on the upgraded lab ([question 19](#19-td_plugin_release_waits_for_lab_testing_steps)).

Each item that changes code ends with its diff, and
[impl_plugin_nfs_snapshot_paths_guest_volume_type_normalised](#impl_plugin_nfs_snapshot_paths_guest_volume_type_normalised)
with one diff per finding it closes. Together the diffs are every code change
of the series. Each applies to the code that the diffs before it leave, in the
order of the items, starting from the current code, `29c3e9c`. The header of
each hunk names the last `sub` or `package` line before the hunk, cut at 40
characters, as GNU `diff -F` does. The diffs were made on a copy of that
commit. With all of them applied, the 351 unit tests of `tests/` pass as
before, and a check with the storage API stubbed at 17 showed that the parser,
the content types, the NFS snapshot paths and the metadata behave as the items
describe ([Evidence](#evidence)). The unit tests of each item are the
implementer's. [impl_docs_api_v17_support](#impl_docs_api_v17_support) changes
only documentation and the changelog, and gives those changes in words.

### Stage 1: guest volume types handled
[Stage_1_guest_volume_types_handled](#stage-1-guest-volume-types-handled)

#### impl_plugin_common_guest_volume_type_helpers

**Add two helpers to `OpenEJovianDSS/Common.pm`. One says whether a type is a
guest type. The other gives a guest volume its type.** The iSCSI parser uses
`guest_vtype_for`, and every other place of Table 3 uses `guest_vtype_is`, so
that one place in the code knows the types and the pve-storage version.
`guest_vtype_is($vtype)` asks `PVE::Storage::Common::is_guest_vtype` where
that function exists. Otherwise it answers true for `images` alone. It does
not count `rootdir`, just as pve-storage does not.
`guest_vtype_for($class, $format, $name)` asks
`$class->guest_volume_vtype($format, $name)` where the class has that method.
The method answers `images` itself to a plugin below 17. Where the class does
not have it, the helper answers `images`. Neither helper loads
`PVE::Storage::Common` itself, because a pve-storage that has the functions
has already loaded it. Export both under `:all`. Meets
[rule_plugin_one_package_runs_on_api_9_to_17](#rule_plugin_one_package_runs_on_api_9_to_17).
What must hold: on a pve-storage below 9.1.17, neither helper calls a function
that does not exist. There, `guest_vtype_is` is true for `images` only, and
`guest_vtype_for` answers `images`. On 9.1.17 and later, both follow
pve-storage. The diff follows.

**The type helpers.** The first hunk exports both helpers under `:all`, and
the second adds them.

```diff
--- a/OpenEJovianDSS/Common.pm
+++ b/OpenEJovianDSS/Common.pm
@@ -45,4 +45,7 @@ package OpenEJovianDSS::Common;
   new_ctx
 
+  guest_vtype_is
+  guest_vtype_for
+
   block_device_path_from_lun_rec
   block_device_path_from_rest
@@ -343,4 +346,27 @@ sub get_default_jdssc_rest_send_retry_on
 }
 
+# guest_vtype_is($vtype)
+#   True for a type of a guest volume: 'images', and from storage API 17 on
+#   'vm-vol', 'vm-state' and 'ct-vol'. False for 'rootdir', as in pve-storage.
+#   A pve-storage below 9.1.17 has no is_guest_vtype; there only 'images' is.
+sub guest_vtype_is {
+    my ($vtype) = @_;
+    return 0 if !defined($vtype);
+    return PVE::Storage::Common::is_guest_vtype($vtype) ? 1 : 0
+      if defined(&PVE::Storage::Common::is_guest_vtype);
+    return $vtype eq 'images' ? 1 : 0;
+}
+
+# guest_vtype_for($class, $format, $name)
+#   The type of the guest volume $name, as pve-storage gives it. The base
+#   method answers 'images' itself while the plugin reports a version below
+#   17; a pve-storage below 9.1.17 has no such method.
+sub guest_vtype_for {
+    my ( $class, $format, $name ) = @_;
+    return $class->guest_volume_vtype( $format, $name )
+      if $class->can('guest_volume_vtype');
+    return 'images';
+}
+
 sub get_path {
     my ($ctx) = @_;
```

#### impl_plugin_nfs_snapshot_paths_guest_volume_type_normalised

**Make the NFS plugin find a snapshot's files for every guest volume type.**
Once the NFS plugin reports version 17, the parser it inherits from pve-storage answers `vm-vol`, `vm-state` or `ct-vol` for a guest volume, where it answered `images` before.
Two places in the plugin turn the volume type into a directory, through pve-storage's table of directories by content type (pve-storage `src/PVE/Storage/Plugin.pm:1052-1060`).
The table has `images`, but none of the three new types.
The two places are:

- `volume_snapshot_mount_private_path`
  ([`OpenEJovianDSSNFSPlugin.pm:198-212`](../../OpenEJovianDSSNFSPlugin.pm#L198-L212))
  gives the path of a volume inside its mounted snapshot, which a rollback needs.
  It dies on a type that the table does not have ([bug_plugin_nfs_volume_snapshot_mount_private_path_dies_on_guest_volume_type](#bug_plugin_nfs_volume_snapshot_mount_private_path_dies_on_guest_volume_type)).
- The diagnostic of a rollback that finds no snapshot file ([`:591-593`](../../OpenEJovianDSSNFSPlugin.pm#L591-L593)) writes each directory on the way to the file to the debug log.
  For a type that the table does not have, it takes the type's name as the directory ([bug_plugin_nfs_rollback_missing_snapshot_diagnostic_uses_volume_type_as_subdir](#bug_plugin_nfs_rollback_missing_snapshot_diagnostic_uses_volume_type_as_subdir)).

In both places, turn a guest type into `images` before the directory is looked up, as pve-storage's own `get_subdir` does (pve-storage `src/PVE/Storage/Plugin.pm:1073`).
Check the type with `guest_vtype_is`, so that nothing changes below version 17, where the parser answers `images`.
Every guest volume stays in the `images` directory, so no path changes.
A type that is neither a guest type nor in the table keeps today's answer: the path lookup dies with `unknown vtype`, and the diagnostic uses the type's name.
This closes both findings, and meets [rule_pve_api_v17_every_guest_volume_type_handled](#rule_pve_api_v17_every_guest_volume_type_handled).
What must hold: the path of an NFS snapshot is the same for a VM disk, a VM
state and a container volume, and the same as today. An `images` entry of
`content-dirs` applies to each of them. In the path lookup, a type that is
neither a guest type nor in the table still dies with `unknown vtype`. The
rollback diagnostic, which writes only to the debug log, still falls back to
the type's name. The code follows, one listing per finding, each with an
example.

**The snapshot path of an NFS volume.** It closes
[bug_plugin_nfs_volume_snapshot_mount_private_path_dies_on_guest_volume_type](#bug_plugin_nfs_volume_snapshot_mount_private_path_dies_on_guest_volume_type).
On version 17 the parser answers `vm-vol` for the VM disk
`100/vm-100-disk-0.raw`, where it answered `images` before. The added line
turns the type back into `images`, so the `die` is not reached. The path of
the disk in its snapshot `before_upgrade` stays
`private/mounts/100/vm-100-disk-0.raw/before_upgrade/images/100/vm-100-disk-0.raw`,
as today. Below version 17 the type is already `images`, and the line changes
nothing.

```diff
--- a/OpenEJovianDSSNFSPlugin.pm
+++ b/OpenEJovianDSSNFSPlugin.pm
@@ -199,14 +199,16 @@ sub volume_snapshot_mount_private_path {
     my ( $class, $scfg, $vtype, $vmid, $name, $snapname ) = @_;
 
+    # every guest type lives under 'images', as in pve-storage's get_subdir
+    $vtype = 'images' if guest_vtype_is($vtype);
     my $vtype_subdirs = $class->get_vtype_subdirs();
 
     die "unknown vtype '$vtype'\n" if !exists($vtype_subdirs->{$vtype});
 
     my $subdir = $scfg->{"content-dirs"}->{$vtype} // $vtype_subdirs->{$vtype};
 
     my $pmvs = OpenEJovianDSS::NFSCommon::nas_private_mounts_volname_snapname($vmid, $name, $snapname);
 
     my $path = "${pmvs}/${subdir}/${vmid}/${name}";
 
     return $path;
 }
```

**The rollback diagnostic of an NFS volume.** It closes
[bug_plugin_nfs_rollback_missing_snapshot_diagnostic_uses_volume_type_as_subdir](#bug_plugin_nfs_rollback_missing_snapshot_diagnostic_uses_volume_type_as_subdir).
The added line turns a guest type into `images` before `$subdir` is chosen.
For the same disk, the log then lists `<snapshot mount>/images` and
`<snapshot mount>/images/100`, where the files are, in place of
`<snapshot mount>/vm-vol` and `<snapshot mount>/vm-vol/100`, which never
exist. A type that is neither a guest type nor in the table still gives its
own name as the directory.

```diff
--- a/OpenEJovianDSSNFSPlugin.pm
+++ b/OpenEJovianDSSNFSPlugin.pm
@@ -592,12 +592,13 @@ sub _volume_snapshot_rollback {
             # --- walk the expected path one level at a time --------------
+            $vtype = 'images' if guest_vtype_is($vtype);
             my $vtype_subdirs = $class->get_vtype_subdirs();
             my $subdir = ( $scfg->{"content-dirs"} // {} )->{$vtype}
                          // $vtype_subdirs->{$vtype} // $vtype;
             my @levels = (
                 [ $snapmntpath,
                   "snapshot mount root" ],
                 [ "${snapmntpath}/${subdir}",
                   "subdir '${subdir}'" ],
                 [ "${snapmntpath}/${subdir}/${vmid}",
                   "vmid dir '${subdir}/${vmid}'" ],
             );
```

#### impl_plugin_iscsi_guest_volume_type_reported

**Make the iSCSI plugin answer the guest type of each volume.
  Make its six other places compare types through `guest_vtype_is`.**

In `parse_volname` ([`:2151-2153`](../../OpenEJovianDSSPlugin.pm#L2151-L2153)), answer `guest_vtype_for($class, 'raw', $4)` in place of `images`. Pass `$4`, the volume's name, so that `vm-<VMID>-state-<NAME>` is a VM state.
Leave the `rootdir`, `iso`, `vztmpl` and `backup` branches as they are.
At the other six rows of Table 3, replace each comparison with `images` by `guest_vtype_is`.
Keep the branch each place takes today for `images` and for every other type.
The format check of `_alloc_image`
([`:1142`](../../OpenEJovianDSSPlugin.pm#L1142)) compares a format, not a
type, and stays as it is. Closes
[bug_plugin_iscsi_vm_state_volumes_listed_as_vm_disks](#bug_plugin_iscsi_vm_state_volumes_listed_as_vm_disks)
once stage 2 raises the version. Meets
[rule_pve_api_v17_volume_type_reported_where_known](#rule_pve_api_v17_volume_type_reported_where_known)
and
[rule_pve_api_v17_every_guest_volume_type_handled](#rule_pve_api_v17_every_guest_volume_type_handled).
What must hold: neither plugin module compares a volume type with an `images`
literal outside the helpers. Each of the six places takes the same branch for
`vm-vol`, `vm-state`, `ct-vol` and `images`. `rootdir/<vmid>` takes the
branches it takes today. The diff follows.

**The iSCSI plugin's volume types.** The six places come first, in the order
of the file, and the parser last. On version 17 the parser answers `vm-state`
for `vm-100-state-before_upgrade` and `vm-vol` for `vm-100-disk-0`, so
pve-storage lists the state as a VM state. Each of the six places takes the
branch it takes today for `images`, whichever guest type it gets.

```diff
--- a/OpenEJovianDSSPlugin.pm
+++ b/OpenEJovianDSSPlugin.pm
@@ -418,5 +418,5 @@ sub _path {
     my $path = undef;
 
-    if ( $vtype eq "images" ) {
+    if ( guest_vtype_is($vtype) ) {
         my $til = lun_record_local_get_info_list( $ctx, $volname_clustered, $snapname );
 
@@ -675,5 +675,5 @@ sub volume_import {
     my ( $vtype, $name, $vmid ) = $class->parse_volname($volname);
 
-    if ( $vtype ne 'images' ) {
+    if ( !guest_vtype_is($vtype) ) {
         die "cannot import volume type '${vtype}'\n";
     }
@@ -1300,5 +1300,5 @@ sub _free_image {
         "Deleting volume ${volname} format ${format} start" );
 
-    if ( 'images' cmp "$vtype" ) {
+    if ( !guest_vtype_is($vtype) ) {
         return $class->SUPER::free_image( $storeid, $scfg, $volname, $isBase,
             $format );
@@ -1668,5 +1668,5 @@ sub volume_size_info {
 
 
-    if ( 'images' cmp "$vtype" ) {
+    if ( !guest_vtype_is($vtype) ) {
         return $class->SUPER::volume_size_info( $scfg, $storeid, $volname,
             $timeout );
@@ -1861,5 +1861,5 @@ sub _activate_volume {
     my $volname_clustered = OpenEJovianDSS::Common::volume_name_clustered( $ctx, $volname );
 
-    return 0 if ( 'images' ne "$vtype" );
+    return 0 if !guest_vtype_is($vtype);
 
     my $til =
@@ -1961,5 +1961,5 @@ sub _deactivate_volume {
       get_vm_target_group_name( $ctx, $vmid );
 
-    return 0 if ( 'images' ne "$vtype" );
+    return 0 if !guest_vtype_is($vtype);
 
     my $had_lun_record = undef;
@@ -2150,5 +2150,5 @@ sub parse_volname {
 
     if ( $volname =~ m/^((base-(\d+)-\S+)\/)?((base)?(vm)?-(\d+)-\S+)$/ ) {
-        return ( 'images', $4, $7, $2, $3, $5, 'raw' );
+        return ( guest_vtype_for( $class, 'raw', $4 ), $4, $7, $2, $3, $5, 'raw' );
     }
     elsif ( $volname =~ m!^iso/([^/]+$iso_re)$! ) {
```

### Stage 2: version 17 and its content types
[Stage_2_version_17_and_its_content_types](#stage-2-version-17-and-its-content-types)

#### impl_plugin_api_version_17_reported

**Raise the highest version both plugins answer to 17.** Set
`$supported_apiver_max` to 17 in both `api()` functions
([`:113`](../../OpenEJovianDSSPlugin.pm#L113),
[`OpenEJovianDSSNFSPlugin.pm:57`](../../OpenEJovianDSSNFSPlugin.pm#L57)). Keep
the lowest at 9 ([question 8](#8-td_plugin_api_lowest_version_9_kept)). Keep
the rule as well: answer the pve-storage version where it is in range, and the
highest version otherwise. This item comes after stage 1, which makes every
place accept the types that version 17 brings. `PVE::Storage::APIVER` is fixed
when the plugin compiles, so a unit test sees one version per process
([`tests/api_compat_test.pl:110-126`](../../tests/api_compat_test.pl#L110-L126)).
Closes
[bug_plugin_api_reports_15_on_api_v17_host](#bug_plugin_api_reports_15_on_api_v17_host).
Meets
[rule_pve_api_version_reported_is_host_version_within_supported_range](#rule_pve_api_version_reported_is_host_version_within_supported_range).
What must hold: both plugins answer 17 on pve-storage 9.1.17 and later, and 16
on 9.1.12 to 9.1.16. Below that they answer the pve-storage version. On a
later version they answer 17, as long as pve-storage still accepts it. The
diff follows.

**The version.** The same line changes in the `api()` of both plugins.

```diff
--- a/OpenEJovianDSSPlugin.pm
+++ b/OpenEJovianDSSPlugin.pm
@@ -111,5 +111,5 @@ package PVE::Storage::Custom::OpenEJovia
 sub api {
     my $supported_apiver_min = 9;
-    my $supported_apiver_max = 15;
+    my $supported_apiver_max = 17;
 
     my $api_ver = PVE::Storage::APIVER;
--- a/OpenEJovianDSSNFSPlugin.pm
+++ b/OpenEJovianDSSNFSPlugin.pm
@@ -55,5 +55,5 @@ package PVE::Storage::Custom::OpenEJovia
 sub api {
     my $supported_apiver_min = 9;
-    my $supported_apiver_max = 15;
+    my $supported_apiver_max = 17;
 
     my $api_ver = PVE::Storage::APIVER;
```

#### impl_plugin_content_types_vm_vol_vm_state_ct_vol_offered

**Make both plugins offer `vm-vol`, `vm-state` and `ct-vol` as content types.**
Add the three to the first hash of `content` in both `plugindata` functions ([`:127-143`](../../OpenEJovianDSSPlugin.pm#L127-L143), [`OpenEJovianDSSNFSPlugin.pm:71-90`](../../OpenEJovianDSSNFSPlugin.pm#L71-L90)).
Add them whatever the version: an older pve-storage uses the list only to filter a storage's `content` and `content-dirs`, and its check of content types refuses the three wherever they are given ([question 20](#20-td_plugin_content_types_offered_at_any_version)).
Keep the defaults: `images` and `rootdir` for the iSCSI plugin, and `images` for the NFS plugin.
Add the three to the content types that the iSCSI plugin's `activate_storage` accepts ([`:1790-1803`](../../OpenEJovianDSSPlugin.pm#L1790-L1803)), whatever the version.
Both plugins can hold all three.
The iSCSI plugin holds them as zvols.
The NFS plugin holds them as files, as the in-tree NFS plugin does.
This item comes after [impl_plugin_api_version_17_reported](#impl_plugin_api_version_17_reported): offered while the plugins report 15, a storage restricted to `vm-state` would list none of its VM states, because the parser still answers `images`.
Meets [rule_pve_api_v17_content_types_offered_where_held](#rule_pve_api_v17_content_types_offered_where_held).
What must hold: on version 17, an iSCSI storage and an NFS storage can each be restricted to any of the three, and each activates.
`plugindata` lists the three, and the iSCSI plugin's `activate_storage` accepts them, at any version.
The diff follows.

**The content types.** The hunks change the content types of both `plugindata` lists, and the list that the iSCSI plugin's `activate_storage` accepts.

```diff
--- a/OpenEJovianDSSPlugin.pm
+++ b/OpenEJovianDSSPlugin.pm
@@ -129,7 +129,10 @@ sub plugindata {
         content => [
             {
-                images  => 1,
-                rootdir => 1,
-                none    => 1
+                images     => 1,
+                rootdir    => 1,
+                none       => 1,
+                'vm-vol'   => 1,
+                'vm-state' => 1,
+                'ct-vol'   => 1,
             },
             { images => 1, rootdir => 1 }
@@ -1789,6 +1792,9 @@ sub activate_storage {
 
     my %supported_content = (
-                images  => 1,
-                rootdir => 1
+                images     => 1,
+                rootdir    => 1,
+                'vm-vol'   => 1,
+                'vm-state' => 1,
+                'ct-vol'   => 1,
             );
 
--- a/OpenEJovianDSSNFSPlugin.pm
+++ b/OpenEJovianDSSNFSPlugin.pm
@@ -80,4 +80,7 @@ sub plugindata {
                 snippets => 1,
                 import => 1,
+                'vm-vol' => 1,
+                'vm-state' => 1,
+                'ct-vol' => 1,
             },
             { images => 1 },
```

### Stage 3: properties described for the web UI
[Stage_3_properties_described_for_the_web_UI](#stage-3-properties-described-for-the-web-ui)

#### impl_plugin_web_ui_metadata_display_name_titles_advanced

**Give both plugins a display name, give each declared property a title, place each option in the dialog as Table 12 gives it, and correct the schema of `delete_timeout`.**

Add `meta => { 'display-name' => ... }` to both `plugindata` functions: "Open-E JovianDSS iSCSI" and "Open-E JovianDSS NFS".
Add a `title` to each of the 40 property schemas, in `properties()` and in `lock_properties()`.
The titles are those of the column Title of Table 12 ([question 14](#14-td_plugin_property_titles_listed_in_ui_options)).
The NFS plugin uses the same declarations, so its dialog gets the same titles.

Add `advanced-properties` and `hidden-properties` to both `plugindata` functions, as hashes of `{ name => 1 }`, like `sensitive-properties`.
A list in place of a hash makes pve-storage skip the plugin's metadata, and the type drops out of the Add menu (pve-storage `src/PVE/API2/Plugins/Storage/Plugin.pm:202-206`).
The keys hold the options that the column Shown of Table 12 puts under Advanced and out of the dialog ([question 6](#6-td_plugin_web_ui_options_placed_per_ui_options_table),
[question 11](#11-td_plugin_create_subdirs_hidden_for_iscsi)):

- iSCSI, hidden: `config`, `create-subdirs`, `delete_timeout`,
  `jdssc_timeout`, the 12 lock properties and the five `jdssc_rest_`
  properties;
- iSCSI, advanced: `block_size`, `cluster_prefix`, `content-dirs`,
  `control_port`, `data_copy_bs`, `data_port`, `debug`, `log_file` and
  `luns_per_target`;
- NFS, hidden: `server`, the eight `jdssc_general_lock_` and
  `jdssc_info_lock_` properties and the five `jdssc_rest_` properties;
- NFS, advanced: `bwlimit`, `control_port`, `debug` and `log_file`.

Keep `sensitive-properties` as it is. These keys are not tied to a version.
They apply wherever pve-manager builds the dialog, and older nodes ignore them
([One package for every pve-storage](#one-package-for-every-pve-storage)).

Correct the schema of `delete_timeout` ([`:246-253`](../../OpenEJovianDSSPlugin.pm#L246-L253), [question 13](#13-td_docs_delete_timeout_default_and_limit_corrected)): its default reads 118, and its description says that the code cuts the timeout of every jdssc call to 117 seconds, so a larger value has no effect.
Declare its type as `integer` in place of `int`, which pve-common does not check ([question 22](#22-td_plugin_delete_timeout_declared_integer)).
Declare `luns_per_target`, `control_port` and `data_port` as `integer` too ([question 25](#25-td_plugin_port_and_lun_options_integer_and_advanced)).
Give `ssl_cert_verify` the default `1`, the value the code applies when the option is unset: without a default the add dialog drops an unticked box, and an operator could not choose there not to verify (pve-manager `www/manager6/storage/CustomEdit.js:139-156`, [question 26](#26-td_plugin_ssl_cert_verify_default_1)).
Add no `maximum`: it would refuse the `delete_timeout 600` that a storage may carry today (priority 1).

What must hold:
the plugin metadata of both types carries the display name,
the title that Table 12 gives each of the 40 properties,
and the advanced and hidden flags of Table 12.

The schema of `delete_timeout` gives the default and the limit that the code applies.
`delete_timeout`, `luns_per_target`, `control_port` and `data_port` have the type `integer`, and `ssl_cert_verify` has the default `1`.
`user_password` and `chap_user_password` are reported as sensitive.
A storage added or edited in the dialog gets the same configuration as one added with `pvesm`.
The diff follows.

**The metadata for the web UI.** The hunks change the iSCSI plugin first, then
the NFS plugin, then `OpenEJovianDSS/Common.pm`. In the plugins they add the
display name, the advanced and hidden properties and the titles, and change
the schemas of `delete_timeout`, `luns_per_target`, `control_port`, `data_port` and `ssl_cert_verify`.
In `OpenEJovianDSS/Common.pm` they add the titles of the 12 lock properties.

```diff
--- a/OpenEJovianDSSPlugin.pm
+++ b/OpenEJovianDSSPlugin.pm
@@ -143,4 +143,28 @@ sub plugindata {
             'chap_user_password' => 1,
         },
+        # hashes like 'sensitive-properties': a list makes pve-storage skip
+        # the plugin's metadata, and the type drops out of the web UI's Add menu
+        'advanced-properties' => {
+            map { $_ => 1 } qw(
+              block_size cluster_prefix content-dirs control_port data_copy_bs
+              data_port debug log_file luns_per_target
+            )
+        },
+        'hidden-properties' => {
+            map { $_ => 1 } qw(
+              config create-subdirs delete_timeout jdssc_timeout
+              jdssc_general_lock_type jdssc_general_lock_path
+              jdssc_general_lock_acquire_timeout jdssc_general_lock_hold_timeout
+              jdssc_info_lock_type jdssc_info_lock_path
+              jdssc_info_lock_acquire_timeout jdssc_info_lock_hold_timeout
+              multipath_lock_type multipath_lock_path
+              multipath_lock_acquire_timeout multipath_lock_hold_timeout
+              jdssc_rest_connect_timeout jdssc_rest_read_timeout
+              jdssc_rest_request_send_cycle_attempts
+              jdssc_rest_request_send_cycle_delay
+              jdssc_rest_send_retry_on_decode_error_attempts
+            )
+        },
+        meta => { 'display-name' => 'Open-E JovianDSS iSCSI' },
     };
 }
@@ -149,4 +173,5 @@ sub properties {
     return {
         pool_name => {
+            title       => "Pool",
             description => "Pool name",
             type        => 'string',
@@ -154,8 +179,10 @@ sub properties {
         },
         config => {
+            title       => "jdssc Config File",
             description => "JovianDSS config address",
             type        => 'string',
         },
         multipath => {
+            title       => "Multipath",
             description => "Enable multipath support",
             type        => 'boolean',
@@ -163,4 +190,5 @@ sub properties {
         },
         user_name => {
+            title       => "REST User",
             description => "User name that will be used in REST communication",
             type        => 'string',
@@ -168,4 +196,5 @@ sub properties {
         },
         user_password => {
+            title       => "REST Password",
             description =>
               "User password that will be used in REST communication",
@@ -173,4 +202,5 @@ sub properties {
         },
         target_prefix => {
+            title       => "Target Prefix",
             description => "Prefix of iSCSI target 'iqn.2025-04.iscsi:'",
             type        => 'string',
@@ -178,10 +208,12 @@ sub properties {
         },
         luns_per_target => {
+            title       => "LUNs per Target",
             description =>
               'Maximum number of luns assigned to single iSCSI target',
-            type    => 'int',
+            type    => 'integer',
             default => OpenEJovianDSS::Common::get_default_luns_per_target(),
         },
         jdssc_timeout => {
+            title       => "jdssc Timeout",
             description =>
               'Default execution timeout in seconds for jdssc calls; the plugin '
@@ -192,4 +224,5 @@ sub properties {
         },
         jdssc_rest_connect_timeout => {
+            title       => "REST Connect Timeout",
             description =>
               'Seconds jdssc waits for a TCP connection to a control address '
@@ -202,4 +235,5 @@ sub properties {
         },
         jdssc_rest_read_timeout => {
+            title       => "REST Read Timeout",
             description =>
               'Seconds jdssc waits between bytes of a REST response before '
@@ -214,4 +248,5 @@ sub properties {
         },
         jdssc_rest_request_send_cycle_attempts => {
+            title       => "REST Retry Rounds",
             description =>
               'How many times jdssc cycles the control addresses before a REST '
@@ -224,4 +259,5 @@ sub properties {
         },
         jdssc_rest_request_send_cycle_delay => {
+            title       => "REST Retry Delay",
             description =>
               'Seconds jdssc sleeps between REST request retry rounds; 0 retries '
@@ -233,4 +269,5 @@ sub properties {
         },
         jdssc_rest_send_retry_on_decode_error_attempts => {
+            title       => "REST Resends on Bad Reply",
             description =>
               'How many times jdssc re-sends a single REST request when the '
@@ -243,17 +280,21 @@ sub properties {
         %{ OpenEJovianDSS::Common::lock_properties() },
         ssl_cert_verify => {
+            title       => "Verify TLS Certificate",
             description =>
               "Enforce certificate verification for REST over SSL/TLS",
-            type => 'boolean',
+            type    => 'boolean',
+            default => 1,
         },
         delete_timeout => {
+            title       => "Delete Timeout",
             description =>
-              "Timeout in seconds for volume delete operations (default 600). "
-              . "Increase this if the JovianDSS pool has many snapshots and "
-              . "volume deletion takes longer than the default.",
-            type    => 'int',
-            default => 600,
+              "Timeout in seconds of one attempt to delete a volume (default 118). "
+              . "The plugin cuts the timeout of every jdssc call to 117 seconds "
+              . "and stops jdssc a second later, so a larger value has no effect.",
+            type    => 'integer',
+            default => 118,
         },
         data_copy_bs => {
+            title       => "Copy Block Size",
             description =>
               "dd block size for offline volume export/import streams "
@@ -264,4 +305,5 @@ sub properties {
         },
         control_addresses => {
+            title       => "Control Addresses",
             description =>
 "Coma separated list of ip addresses, that will be used to send control REST requests to JovianDSS storage",
@@ -269,10 +311,12 @@ sub properties {
         },
         control_port => {
+            title       => "Control Port",
             description =>
 "Port number that will be used to send REST request, single for all addresses",
-            type    => 'int',
+            type    => 'integer',
             default => OpenEJovianDSS::Common::get_default_control_port(),
         },
         data_addresses => {
+            title       => "Data Addresses",
             description =>
 "Coma separated list of ip addresses, that will be used to transfer storage data(iSCSI data)",
@@ -280,10 +324,12 @@ sub properties {
         },
         data_port => {
+            title       => "Data Port",
             description =>
 "Port number that will be used to transfer storage data(iSCSI data)",
-            type    => 'int',
+            type    => 'integer',
             default => OpenEJovianDSS::Common::get_default_data_port(),
         },
         block_size => {
+            title       => "Block Size",
             description =>
               'Block size for newly created volumes, allowed values are: '
@@ -293,4 +339,5 @@ sub properties {
         },
         thin_provisioning => {
+            title       => "Thin Provisioning",
             description => 'Create new volumes as thin',
             type        => 'boolean',
@@ -298,4 +345,5 @@ sub properties {
         },
         chap_enabled => {
+            title       => "CHAP Authentication",
             description => 'Enable CHAP authentication for iSCSI targets',
             type        => 'boolean',
@@ -303,12 +351,15 @@ sub properties {
         },
         chap_user_name => {
+            title       => "CHAP User",
             description => 'CHAP initiator username presented to iSCSI targets',
             type        => 'string',
         },
         chap_user_password => {
+            title       => "CHAP Password",
             description => 'CHAP initiator password for iSCSI authentication',
             type        => 'string',
         },
         cluster_prefix => {
+            title       => "Cluster Prefix",
             description =>
               "Volume name prefix for cluster isolation. "
@@ -322,4 +373,5 @@ sub properties {
         },
         debug => {
+            title       => "Debug Logging",
             description => "Allow debug prints",
             type        => 'boolean',
@@ -327,4 +379,5 @@ sub properties {
         },
         log_file => {
+            title       => "Log File",
             description => "Log file path",
             type        => 'string',
--- a/OpenEJovianDSSNFSPlugin.pm
+++ b/OpenEJovianDSSNFSPlugin.pm
@@ -90,4 +90,23 @@ sub plugindata {
             'user_password' => 1,
         },
+        # hashes like 'sensitive-properties': a list makes pve-storage skip
+        # the plugin's metadata, and the type drops out of the web UI's Add menu
+        'advanced-properties' => {
+            map { $_ => 1 } qw(bwlimit control_port debug log_file)
+        },
+        'hidden-properties' => {
+            map { $_ => 1 } qw(
+              server
+              jdssc_general_lock_type jdssc_general_lock_path
+              jdssc_general_lock_acquire_timeout jdssc_general_lock_hold_timeout
+              jdssc_info_lock_type jdssc_info_lock_path
+              jdssc_info_lock_acquire_timeout jdssc_info_lock_hold_timeout
+              jdssc_rest_connect_timeout jdssc_rest_read_timeout
+              jdssc_rest_request_send_cycle_attempts
+              jdssc_rest_request_send_cycle_delay
+              jdssc_rest_send_retry_on_decode_error_attempts
+            )
+        },
+        meta => { 'display-name' => 'Open-E JovianDSS NFS' },
     };
 }
--- a/OpenEJovianDSS/Common.pm
+++ b/OpenEJovianDSS/Common.pm
@@ -1233,4 +1233,5 @@ sub lock_properties {
     return {
         jdssc_general_lock_type => {
+            title       => "General Lock Scope",
             description => "Scope of the general-tier jdssc lock",
             type        => 'string',
@@ -1238,4 +1239,5 @@ sub lock_properties {
         },
         jdssc_general_lock_path => {
+            title       => "General Lock Directory",
             description => "Directory override for the general-tier jdssc lock"
                          . " (must suit the chosen type's backend)",
@@ -1243,4 +1245,5 @@ sub lock_properties {
         },
         jdssc_general_lock_acquire_timeout => {
+            title       => "General Lock Wait",
             description => "Seconds to wait to acquire the general-tier jdssc lock",
             type        => 'integer',
@@ -1248,4 +1251,5 @@ sub lock_properties {
         },
         jdssc_general_lock_hold_timeout => {
+            title       => "General Lock Hold Limit",
             description => "Hold cap in seconds for the general-tier jdssc lock"
                          . " (0 disables the wall-clock deadline)",
@@ -1254,4 +1258,5 @@ sub lock_properties {
         },
         jdssc_info_lock_type => {
+            title       => "Info Lock Scope",
             description => "Scope of the info-tier jdssc lock",
             type        => 'string',
@@ -1259,4 +1264,5 @@ sub lock_properties {
         },
         jdssc_info_lock_path => {
+            title       => "Info Lock Directory",
             description => "Directory override for the info-tier jdssc lock"
                          . " (must suit the chosen type's backend)",
@@ -1264,4 +1270,5 @@ sub lock_properties {
         },
         jdssc_info_lock_acquire_timeout => {
+            title       => "Info Lock Wait",
             description => "Seconds to wait to acquire the info-tier jdssc lock",
             type        => 'integer',
@@ -1269,4 +1276,5 @@ sub lock_properties {
         },
         jdssc_info_lock_hold_timeout => {
+            title       => "Info Lock Hold Limit",
             description => "Hold cap in seconds for the info-tier jdssc lock"
                          . " (0 disables the wall-clock deadline)",
@@ -1275,4 +1283,5 @@ sub lock_properties {
         },
         multipath_lock_type => {
+            title       => "Multipath Lock Scope",
             description => "Scope of the multipath host-device-command lock",
             type        => 'string',
@@ -1280,4 +1289,5 @@ sub lock_properties {
         },
         multipath_lock_path => {
+            title       => "Multipath Lock Directory",
             description => "Directory override for the multipath lock"
                          . " (must suit the chosen type's backend)",
@@ -1285,4 +1295,5 @@ sub lock_properties {
         },
         multipath_lock_acquire_timeout => {
+            title       => "Multipath Lock Wait",
             description => "Seconds to wait to acquire the multipath lock",
             type        => 'integer',
@@ -1290,4 +1301,5 @@ sub lock_properties {
         },
         multipath_lock_hold_timeout => {
+            title       => "Multipath Lock Hold Limit",
             description => "Hold cap in seconds for the multipath lock"
                          . " (0 disables the wall-clock deadline)",
```

### Stage 4: documentation
[Stage_4_documentation](#stage-4-documentation)

#### impl_docs_api_v17_support

**Tell the operators what version 17 brings them.** Add the three content
types to the content row of the feature table in `docs/Home.md`
([`:41`](../Home.md#L41)), to the `content` sections of
[`docs/Plugin-configuration.md`](../Plugin-configuration.md#content) and
[`docs/Plugin-configuration-NFS.md`](../Plugin-configuration-NFS.md#content),
to the list of content types at the top of the NFS guide
([`:23-24`](../Plugin-configuration-NFS.md#L23-L24)), and to the `content`
bullets of the Quick-Start pages
([`docs/Quick-Start.md:127`](../Quick-Start.md#L127),
[`docs/Quick-Start-iSCSI.md:100`](../Quick-Start-iSCSI.md#L100),
[`docs/Quick-Start-NFS.md:115`](../Quick-Start-NFS.md#L115)). Leave
`docs/plugin-installation-and-configuration.md` and `docs/quick-start.md`,
which describe an older plugin, as they are. Leave `README.md` in the root of
the project as it is too
([question 24](#24-td_docs_root_readme_left_unchanged)).

Give the versions the three content types need, in the `content` sections of both guides.
Every node needs libpve-storage-perl 9.1.17.
Before a storage is restricted to one of the three, every node also needs pve-manager 9.2.29 and this plugin, 1.2.0 or later.
Both sections also state the rule on plugin releases ([question 21](#21-td_docs_mixed_plugin_versions_not_supported), [question 27](#27-td_docs_same_plugin_release_on_every_node)).
Every node of a cluster runs the same plugin release, 1.2.0 or later.
A cluster with mixed plugin releases is not supported.
Say the same in a new section `## Updating a cluster`, before `## Configuration`, in [`docs/Plugin-installation-and-updating.md`](../Plugin-installation-and-updating.md) ([question 17](#17-td_docs_upgrade_order_in_plugin_installation_and_updating)).
That section also says what a node with the old plugin does ([question 12](#12-td_docs_plugin_on_every_node_before_content_type_restriction)).
It leaves a restricted NFS storage out of its configuration.
It gives a restricted iSCSI storage no content type.

Recommend the same plugin version on every node of a cluster, on each current page that says where to install the plugin ([question 31](#31-td_docs_same_plugin_version_recommended_on_every_install_page)).
Put the recommendation next to the page's install instruction:

- the note on every node in [`docs/Plugin-installation-and-configuration.md`](../Plugin-installation-and-configuration.md) ([`:5-6`](../Plugin-installation-and-configuration.md#L5-L6)) and in [`docs/Plugin-installation-and-updating.md`](../Plugin-installation-and-updating.md) ([`:5-6`](../Plugin-installation-and-updating.md#L5-L6));
- the cluster-wide installation in [`docs/Installation-script.md`](../Installation-script.md) ([`:13`](../Installation-script.md#L13));
- the installation step of the Quick-Start pages ([`docs/Quick-Start.md:54`](../Quick-Start.md#L54), [`docs/Quick-Start-iSCSI.md:54`](../Quick-Start-iSCSI.md#L54), [`docs/Quick-Start-NFS.md:51`](../Quick-Start-NFS.md#L51));
- the deployment sentence of `docs/Home.md` ([`:11`](../Home.md#L11)).

The pages that describe an older plugin, and the root `README.md`, stay as they are, as the first paragraph says.

Add the series' bullets to the `debian/changelog` entry for 1.2.0. If no such
entry exists yet, open it as
`open-e-joviandss-proxmox-plugin (1.2.0-0) UNRELEASED; urgency=medium`, with
the trailer line of the 1.1.1-0 entry and a placeholder date in the same form.
The release commit, after the other changes of 1.2.0, sets its distribution
and date and bumps the version files
([question 15](#15-td_docs_series_released_as_1_2_0)). The entry names the
support of storage API 17, the three content types and the dialog. It also
says that every node of a cluster has to run the same plugin release, 1.2.0 or
later, and a cluster with mixed plugin releases is not supported, and warns
what a downgrade does to a storage restricted to one of the three: an older
plugin leaves an NFS storage out and gives an iSCSI storage no content type,
and a pve-storage below 9.1.17 widens it to the defaults of its type
([risk 4](#risks)).

Add a section `## The SAN view of Proxmox VE` to
[`docs/Plugin-configuration.md`](../Plugin-configuration.md), before its
Examples ([question 5](#5-td_docs_san_wipe_warned_in_operator_guides)). It
warns of
[dataloss_pve_storage_san_wipe_takes_attached_joviandss_lun_as_unused](#dataloss_pve_storage_san_wipe_takes_attached_joviandss_lun_as_unused).
From libpve-storage-perl 9.1.19 and pve-manager 9.2.34, a node's SAN view
lists the LUNs the node sees. It can list as unused an attached JovianDSS LUN
that no process holds open, and offer to wipe it. Node > Disks > LVM can make
a volume group on such a LUN if it holds no data. The section tells how to
recognise such a LUN: its vendor starts with `SCST_`, such as `SCST_BIO`, and
its target name with the storage's `target_prefix`,
`iqn.2025-04.proxmox.joviandss.iscsi:` by default. It says that the view hides
the Vendor and Target/Subsystem columns by default (pve-manager
`www/manager6/node/SANLuns.js:99-116`). It says not to wipe such a LUN, nor to
make a volume group on it.

Correct the `delete_timeout` section of the iSCSI guide
([`:244-252`](../Plugin-configuration.md#L244-L252),
[question 13](#13-td_docs_delete_timeout_default_and_limit_corrected)): when
the option is unset the code uses 118 seconds, and it cuts the timeout of
every jdssc call to 117 seconds and stops jdssc a second later, so a larger
value has no effect. A delete that takes longer is sent again up to five
times. Drop the advice to raise the value, and give its type as `integer`
([question 22](#22-td_plugin_delete_timeout_declared_integer)). Give the type
of `luns_per_target`, `control_port` and `data_port` as `integer` too, in the
iSCSI guide and, for `control_port`, in the NFS guide
([question 25](#25-td_plugin_port_and_lun_options_integer_and_advanced)). Give
the five `jdssc_rest_` properties the type `integer` on the engineering page,
as their schemas say
([question 28](#28-td_docs_engineering_page_types_integer)).

Name the hard limit of every jdssc call on the engineering page,
[`docs/Plugin-configuration-engineering.md`](../Plugin-configuration-engineering.md)
([question 23](#23-td_docs_jdssc_call_limit_named_on_engineering_page)): the
code cuts the timeout of every jdssc call to 117 seconds and stops jdssc a
second later, whatever `jdssc_timeout` or `delete_timeout` says, so neither
has an effect above 117. Say it where the page says that `jdssc_timeout`
bounds the run time
([`:62-65`](../Plugin-configuration-engineering.md#L62-L65)), and in the note
of the example "Waiting out a busy appliance"
([`:239-241`](../Plugin-configuration-engineering.md#L239-L241)), whose advice
to raise `jdssc_timeout` then holds only up to that limit.

Say on each page that describes a hidden option that the dialog leaves it out,
and that it is set with `pvesm` or in `storage.cfg`
([question 6](#6-td_plugin_web_ui_options_placed_per_ui_options_table),
[question 11](#11-td_plugin_create_subdirs_hidden_for_iscsi)): the engineering
page for `jdssc_timeout`, the engineering page and the NFS guide for the five
`jdssc_rest_` properties, the iSCSI guide for `delete_timeout`, and the NFS
guide for `server` once a storage is added. No page describes the other hidden
options: `config`, the iSCSI plugin's `create-subdirs` and the 12 lock
properties.

Name Proxmox VE 8 as the lowest release the package runs on
([question 18](#18-td_docs_proxmox_ve_8_named_lowest_release)): a row labelled
`Lowest Proxmox VE release`, with `8 (libpve-storage-perl 8.0.0~1)` for both
plugins, in the feature table of `docs/Home.md`, and a sentence in
[`docs/Plugin-installation-and-updating.md`](../Plugin-installation-and-updating.md),
next to its note that the plugin must be installed on every node. That
sentence also says that on Proxmox VE 7 the plugin stops PVE::Storage from
loading, and with it the node's API and web UI once they restart.

What must hold: every page of the first paragraph, apart from the three left as they are, lists the three content types.
`README.md` is unchanged.
The `content` sections of both guides give libpve-storage-perl 9.1.17, pve-manager 9.2.29 and this plugin 1.2.0 or later.
The new section of `docs/Plugin-installation-and-updating.md` says what a node with the old plugin does with a restricted storage.
The changelog entry names storage API 17, the three content types and the dialog.
The changelog entry, `docs/Plugin-installation-and-updating.md` and both guides state the rule on plugin releases of [question 27](#27-td_docs_same_plugin_release_on_every_node).
Each page of the list of [question 31](#31-td_docs_same_plugin_version_recommended_on_every_install_page) recommends the same plugin version on every node.
The changelog entry warns what a downgrade does to a restricted storage.
The iSCSI guide carries the section on the SAN view, and gives the default and the limit of `delete_timeout` that the code applies.
Each page that describes a hidden option says that the dialog leaves it out.
`docs/Home.md` and `docs/Plugin-installation-and-updating.md` name Proxmox VE 8 as the lowest release, and the last says what happens on Proxmox VE 7.
The engineering page names the 117-second limit of every jdssc call, for `jdssc_timeout` and `delete_timeout`.
The guides give the type `integer` for `delete_timeout`, `luns_per_target`, `control_port` and `data_port`, and the engineering page for its five properties.

## Consequences
[Consequences](#consequences)

- **Both plugins would report version 17** on libpve-storage-perl 9.1.17 and
  later, and the warning about an older API would be gone. From 9.1.12 to
  9.1.16 they would report 16 instead of 15, and the warning would be gone
  there too. On older releases they would report the release's version, as
  today.
- **NFS snapshots would keep working on version 17**, both their paths and
  their rollback.
- **The iSCSI plugin's VM states would be listed as VM states.** Its container
  volumes would be listed as container volumes by their owner, as today.
- **A JovianDSS storage could be restricted to VM disks, VM states or
  container volumes**, once every node runs pve-manager 9.2.29 or later.
- **Every node of a cluster would have to run the same plugin release, 1.2.0
  or later.** A cluster with mixed plugin releases would not be supported
  ([question 21](#21-td_docs_mixed_plugin_versions_not_supported)). On a node
  with the old plugin, a restricted NFS storage is left out of the
  configuration, and a restricted iSCSI storage holds nothing. Nothing
  enforces the rule. The release notes in `debian/changelog`, the page
  `docs/Plugin-installation-and-updating.md` and both guides say so
  ([question 12](#12-td_docs_plugin_on_every_node_before_content_type_restriction)).
- **The web UI would show both storage types by name**, with titled fields
  (Table 12). The block size, the ports, the debug and log options and a few
  others would be under Advanced. `config`, `delete_timeout`, `server`, the
  iSCSI plugin's `create-subdirs` and the jdssc, lock and multipath tuning
  options would leave the dialog, and be set with `pvesm`. `server` would
  still show when a storage is added.
- **Nothing stored would change, apart from one case.** The storage
  configuration, the names on the appliance and the password files would stay
  as they are. A value of `delete_timeout`, `luns_per_target`, `control_port`
  or `data_port` that is not a whole number would be dropped with a warning,
  and lost at the next write of `storage.cfg`
  ([question 22](#22-td_plugin_delete_timeout_declared_integer),
  [question 25](#25-td_plugin_port_and_lun_options_integer_and_advanced)).
- **The documentation would name Proxmox VE 8 as the lowest release**
  ([question 18](#18-td_docs_proxmox_ve_8_named_lowest_release)). An install
  on Proxmox VE 7 would still stop PVE::Storage from loading on that node, as
  with the current package ([risk 8](#risks)).
- **`delete_timeout` would be documented as the code applies it**: a default
  of 118 seconds, no effect above 117, and whole numbers only. The engineering
  page would name the same limit for `jdssc_timeout`
  ([question 22](#22-td_plugin_delete_timeout_declared_integer),
  [question 23](#23-td_docs_jdssc_call_limit_named_on_engineering_page),
  [question 13](#13-td_docs_delete_timeout_default_and_limit_corrected)).
- **The properties would stay shared.** The plugins would stay exposed to a
  property name that pve-storage takes later, as they are today.
- **The SAN wipe and the multipath blacklist would remain**
  ([Coexistence with the current pve-storage](#coexistence-with-the-current-pve-storage)).
  The iSCSI guide would warn of the wipe
  ([question 5](#5-td_docs_san_wipe_warned_in_operator_guides)). The blacklist
  would remain until a later record takes it
  ([question 10](#10-td_plugin_multipath_blacklist_left_to_later_record)).

Confidence: low until the [Testing](#testing) steps have run on a node with
version 17
([gap_lab_node_with_storage_api_v17](#gap_lab_node_with_storage_api_v17)).
After that, high for the code paths, which Table 3 lists and which are small,
and medium for the dialog until someone has seen it
([gap_lab_custom_plugin_storage_dialog](#gap_lab_custom_plugin_storage_dialog)).
Re-evaluate when pve-storage raises its version above 17 or resets its age.
Re-evaluate when an in-tree plugin declares one of the plugins' property
names, or when pve-storage adds a plugin method for the multipath allow list
or for claiming SAN LUNs. Re-evaluate when a live run shows a place that
Table 3 does not list.

## Risks
[Risks](#risks)

**Backward compatibility, preserved.** The storage configuration and its
property names, the names on the appliance, the password files, jdssc, and the
behaviour on every node below libpve-storage-perl 9.1.17, with two exceptions.
On 9.1.12 to 9.1.16 the version the plugins report goes from 15 to 16. A
stored value of an option that becomes `integer` is lost if it is not a whole
number. **Backward compatibility, not preserved.** On version 17 the plugins
answer other volume types (risks 1 and 3). An older plugin or pve-storage
cannot read a storage restricted to one of the new content types (risk 4). On
every release, a stored value of `delete_timeout`, `luns_per_target`,
`control_port` or `data_port` that is not a whole number is dropped with a
warning, and lost at the next write of `storage.cfg`
([question 22](#22-td_plugin_delete_timeout_declared_integer),
[question 25](#25-td_plugin_port_and_lun_options_integer_and_advanced)).

1. **A place left on `images`.** If one place of Table 3 kept its comparison, a
   VM disk would not be activated. `_activate_volume` would return 0 without
   an error, and `_path` would answer a file path under the storage's `path`.
   The VM would fail to start, and a delete would leave the zvol. Guard: one
   comparison helper, `guest_vtype_is`, for every place, no `images` literal
   compared with a type
   ([impl_plugin_iscsi_guest_volume_type_reported](#impl_plugin_iscsi_guest_volume_type_reported)),
   and Testing steps 6 to 9.
2. **A function missing on an older pve-storage.** On a node below 9.1.17, a
   call to `guest_volume_vtype` or to a helper of `PVE::Storage::Common` would
   die. Every operation of the storage would then fail on that node. Guard:
   the helpers check that the function exists
   ([impl_plugin_common_guest_volume_type_helpers](#impl_plugin_common_guest_volume_type_helpers)),
   and Testing step 1.
3. **Two answers in one cluster.** While a cluster is upgraded node by node, a
   node on 9.1.17 types a VM state as `vm-state`, and a node on 9.1.16 types it
   as `images`. Each node's pve-storage handles its own answer, and the type is
   stored nowhere. Guard: none. Testing step 12 describes the check, but the
   upgraded lab has no node to run it, so this risk rests on reading the code
   ([question 9](#9-td_lab_pve_91_cluster_upgraded_for_testing)).
4. **A restriction lost on downgrade.** A node that does not know a new
   content type reads a restricted storage another way. Below
   libpve-storage-perl 9.1.17, pve-storage cannot parse the storage's content
   list, because it does not know the type. It warns, and the storage gets the
   defaults of its type, which allow more: `images` for the NFS plugin,
   `images` and `rootdir` for the iSCSI plugin. On a current pve-storage with
   an older plugin, a restricted NFS storage fails its check and is left out
   of that node's configuration, and a restricted iSCSI storage, whose plugin
   accepts `none`, is left with no content type (pve-storage
   `src/PVE/Storage/Plugin.pm:564-578`, `:690-691`, pve-common
   `src/PVE/SectionConfig.pm:1565-1571`). Guard: pve-storage refuses the
   restriction while any node is older than pve-manager 9.2.29
   (`src/PVE/API2/Storage/Config.pm:31-41`). That check reads only the
   pve-manager version of each node. The documentation and the release notes
   say to install the plugin on every node first, and that a cluster with
   mixed plugin releases is not supported
   ([question 12](#12-td_docs_plugin_on_every_node_before_content_type_restriction),
   [question 21](#21-td_docs_mixed_plugin_versions_not_supported)), but
   nothing enforces it. Nothing guards a later downgrade, which the changelog
   entry warns about
   ([impl_docs_api_v17_support](#impl_docs_api_v17_support)).
5. **A field an operator needs, out of sight.** An advanced property is one
   click away in the dialog. A hidden property is not in the dialog, except a
   required one, which shows when a storage is added (`server`). It is set
   with `pvesm` or in `storage.cfg`, and the dialog does not show its value.
   `pvesm` is not affected. Guard: only the options that Table 12 marks
   `hidden` leave the dialog
   ([question 6](#6-td_plugin_web_ui_options_placed_per_ui_options_table)).
   The dialog leaves a hidden property's value as it is when it edits a
   storage, by a reading of `www/manager6/storage/CustomEdit.js:203`. Testing
   step 11 checks it.
6. **A property name taken later by pve-storage.** This document neither
   brings this risk nor removes it. If an in-tree plugin declares one of the
   40 names, both plugins are left out on every node of that release. Every
   JovianDSS storage would then be gone from those nodes. Guard: none
   ([Future work: property isolation](#future-work-property-isolation)).
7. **A JovianDSS LUN wiped from the SAN view.** On a node with
   libpve-storage-perl 9.1.19 or later, the SAN view can list as unused an
   attached JovianDSS LUN that no process holds open, and offer to wipe it.
   One case is an unused disk on the target of a running VM
   ([dataloss_pve_storage_san_wipe_takes_attached_joviandss_lun_as_unused](#dataloss_pve_storage_san_wipe_takes_attached_joviandss_lun_as_unused)).
   This document leaves the wipe possible
   ([question 5](#5-td_docs_san_wipe_warned_in_operator_guides)).
   Guard: only root can wipe. From pve-manager 9.2.40 the wipe dialog asks
   to confirm that no storage plugin uses the LUN. The iSCSI guide warns of it
   ([impl_docs_api_v17_support](#impl_docs_api_v17_support)). Nothing guards
   the API.
8. **The package installed on Proxmox VE 7.** On libpve-storage-perl 7.x the
   plugins list options that pve-storage does not declare, at least
   `create-base-path` and `create-subdirs`, and the initialisation of every
   storage plugin dies (pve-common 7.1-1, `src/PVE/SectionConfig.pm:190`;
   libpve-storage-perl 7.1-2, `PVE/Storage.pm:102`). Every program that loads
   PVE::Storage then fails on that node: `pvesm`, `qm` and `pct`, and, once
   they restart, the API daemons and with them the web UI. The current package
   has the same fault. Guard: the documentation names Proxmox VE 8 as the
   lowest release
   ([question 18](#18-td_docs_proxmox_ve_8_named_lowest_release)). The package
   declares no dependency that refuses the install.

## Affected systems and files
[Affected_systems_and_files](#affected-systems-and-files)

**Table 5 — Affected systems** · `tbl_systems_affected`

| System | Effect of this document | Where |
|---|---|---|
| iSCSI plugin | the parser and the six places that read its type, the version, the content types and those that `activate_storage` accepts, the schemas of `delete_timeout`, `luns_per_target`, `control_port`, `data_port` and `ssl_cert_verify`, the description for the dialog | `OpenEJovianDSSPlugin.pm` |
| NFS plugin | the snapshot path and the rollback diagnostic, the version, the content types, the description for the dialog | `OpenEJovianDSSNFSPlugin.pm` |
| Common module | the two helpers, and the titles of the lock properties | `OpenEJovianDSS/Common.pm` |
| Unit tests | tests under the stubbed versions of Testing step 1, and 17 | `tests/` |
| Documentation | the lowest Proxmox VE release, the content types and the versions they need, the upgrade order, the changelog, the warning about the SAN wipe, the default of `delete_timeout`, the options the dialog leaves out, the `integer` types, the 117-second limit of every jdssc call, and the rule that every node runs the same plugin release | `docs/`, `debian/changelog` |
| Lab | the [Testing](#testing) steps on the lab cluster, which the user upgrades ([question 9](#9-td_lab_pve_91_cluster_upgraded_for_testing)), and the registry of names in `issues/` ([question 29](#29-td_adr_names_registry_committed_with_series)) | pve-testing |
| Not affected | jdssc and the appliance's REST API. `OpenEJovianDSS/Lock.pm`. The activation, reactivation and LUN record code, apart from their type checks and the content types that `activate_storage` accepts. The storage configuration, and which plugin declares each property, apart from a stored value of an option that becomes `integer` that is not a whole number. The names on the appliance. The password files. `install.pl`. The multipath and udev configuration ([question 10](#10-td_plugin_multipath_blacklist_left_to_later_record)). The NVMe-oF plugin design | |

**Table 6 — Affected files** · `tbl_files_affected`

| File | Change | Stage |
|---|---|---|
| `OpenEJovianDSS/Common.pm` | `guest_vtype_is`, `guest_vtype_for` (1); the titles of the 12 lock properties (3) | 1, 3 |
| `OpenEJovianDSSNFSPlugin.pm` | the snapshot path and the rollback diagnostic (1); `api()` and the content types of `plugindata` (2); the display name, the advanced and hidden properties (3) | 1 to 3 |
| `OpenEJovianDSSPlugin.pm` | `parse_volname` and the six other places (1); `api()`, the content types of `plugindata` and those `activate_storage` accepts (2); the display name, the titles of the 28 properties of `properties()`, the advanced and hidden properties, the schemas of `delete_timeout`, `luns_per_target`, `control_port`, `data_port` and `ssl_cert_verify` (3) | 1 to 3 |
| `tests/` | the unit tests of each item, under the versions it must hold for | 1 to 3 |
| `docs/Home.md` | the content types, the lowest Proxmox VE release, the same plugin version on every node | 4 |
| `docs/Quick-Start.md` | the content types, the same plugin version on every node | 4 |
| `docs/Quick-Start-iSCSI.md` | the content types, the same plugin version on every node | 4 |
| `docs/Quick-Start-NFS.md` | the content types, the same plugin version on every node | 4 |
| `docs/Plugin-configuration.md` | the content types and the versions they need, the section on the SAN view, the `delete_timeout` section, the hidden `delete_timeout`, the `integer` types, the rule on plugin releases | 4 |
| `docs/Plugin-configuration-NFS.md` | the content types and the versions they need, the hidden `server` and REST properties, the `integer` type of `control_port`, the rule on plugin releases | 4 |
| `docs/Plugin-configuration-engineering.md` | the hidden REST properties and `jdssc_timeout`, the 117-second limit of every jdssc call, the `integer` types | 4 |
| `docs/Plugin-installation-and-updating.md` | the lowest Proxmox VE release, a section on updating a cluster ([question 17](#17-td_docs_upgrade_order_in_plugin_installation_and_updating)), the same plugin version on every node ([question 31](#31-td_docs_same_plugin_version_recommended_on_every_install_page)) | 4 |
| `docs/Plugin-installation-and-configuration.md` | the same plugin version on every node ([question 31](#31-td_docs_same_plugin_version_recommended_on_every_install_page)) | 4 |
| `docs/Installation-script.md` | the same plugin version on every node ([question 31](#31-td_docs_same_plugin_version_recommended_on_every_install_page)) | 4 |
| `debian/changelog` | the series' bullets of the 1.2.0 entry ([question 15](#15-td_docs_series_released_as_1_2_0)) | 4 |
| `docs/adr/0009-pve-storage-api-v17-support.md` | this document | before the series ([question 32](#32-td_adr_record_committed_before_series)) |
| pve-testing, `issues/` | the names of this document, registered ([question 7](#7-td_adr_names_registry_in_pve_testing_issues)) | with the series ([question 29](#29-td_adr_names_registry_committed_with_series)) |

## Testing
[Testing](#testing)

Steps 2 to 11 and 13 run on the upgraded lab, apart from the check of step 10
on an older node, and release 1.2.0 waits until they pass
([question 19](#19-td_plugin_release_waits_for_lab_testing_steps)).

1. **A node below libpve-storage-perl 9.1.17** ([risk 2](#risks),
   [rule_plugin_one_package_runs_on_api_9_to_17](#rule_plugin_one_package_runs_on_api_9_to_17)).
   With the version stubbed at 9, 10, 12, 15 and 16, both plugins answer that
   version. `parse_volname` answers `images` for every guest volume.
   `plugindata` lists the three new content types as well
   ([question 20](#20-td_plugin_content_types_offered_at_any_version)). No
   function that 9.1.17 brings is called.
2. **The version on a node with version 17**
   ([bug_plugin_api_reports_15_on_api_v17_host](#bug_plugin_api_reports_15_on_api_v17_host)).
   Neither plugin causes a warning about an older API, in the log of the
   daemons or in the output of `pvesm status`.
3. **An NFS snapshot of a VM disk on version 17**
   ([bug_plugin_nfs_volume_snapshot_mount_private_path_dies_on_guest_volume_type](#bug_plugin_nfs_volume_snapshot_mount_private_path_dies_on_guest_volume_type)).
   A rollback restores the disk's data. Afterwards no clone share of the
   snapshot is left on the appliance, and nothing is mounted under the
   storage's `private/mounts`.
4. **An NFS rollback of a container and of a running VM with its state, on
   version 17**
   ([rule_pve_api_v17_every_guest_volume_type_handled](#rule_pve_api_v17_every_guest_volume_type_handled),
   [question 30](#30-td_lab_nfs_rollback_step_running_vm_state_and_container)).
   A container on the NFS storage is snapshotted, changed and rolled back. Its
   data is then that of the snapshot. A running VM, whose disks and
   `vmstatestorage` are on the NFS storage, is snapshotted with its RAM.
   pve-storage lists the state volume `vm-<VMID>-state-<NAME>` as a VM state.
   A rollback starts the VM from that volume: a file written to a tmpfs in the
   guest before the snapshot is there again, and one written after it is gone.
5. **An NFS storage with an `images` entry in `content-dirs`**
   ([impl_plugin_nfs_snapshot_paths_guest_volume_type_normalised](#impl_plugin_nfs_snapshot_paths_guest_volume_type_normalised)).
   The snapshot path of each guest type follows the entry.
6. **A VM on an iSCSI storage on version 17: start, stop and live migration**
   ([risk 1](#risks)). Each disk is activated, and the VM starts. After the
   migration and the stop, the source node has no session left to the VM's
   target.
7. **A VM state on an iSCSI storage**
   ([bug_plugin_iscsi_vm_state_volumes_listed_as_vm_disks](#bug_plugin_iscsi_vm_state_volumes_listed_as_vm_disks)).
   A snapshot with RAM is listed under `vm-state`, not under `vm-vol`. A
   rollback to it resumes the VM. Deleting the snapshot removes the state
   volume from the appliance.
8. **A container on an iSCSI storage on version 17**
   ([risk 1](#risks)). It starts, and its volume is listed as a container
   volume. Deleting the container removes the zvol.
9. **An offline migration between two JovianDSS storages on version 17**
   ([risk 1](#risks)). The import is accepted, and the copy has the size of
   the source.
10. **An iSCSI and an NFS storage restricted to `vm-vol`, to `vm-state` and to
    `ct-vol`**
    ([impl_plugin_content_types_vm_vol_vm_state_ct_vol_offered](#impl_plugin_content_types_vm_vol_vm_state_ct_vol_offered),
    [risk 4](#risks)). Each activates and takes volumes of the type it allows.
    A storage restricted to `vm-state` refuses a VM disk. On a cluster with a
    node below pve-manager 9.2.29, pve-storage refuses the restriction.
11. **The dialog of each storage type**
    ([gap_lab_custom_plugin_storage_dialog](#gap_lab_custom_plugin_storage_dialog),
    [impl_plugin_web_ui_metadata_display_name_titles_advanced](#impl_plugin_web_ui_metadata_display_name_titles_advanced)).
    The type is shown by its display name, and the fields by the titles of
    Table 12. The Content field offers VM Disk, VM State and Container Volume.
    A storage added with Verify TLS Certificate unticked gets
    `ssl_cert_verify 0`. Saving the edit dialog keeps a stored
    `ssl_cert_verify 0`, and leaves an unset option unset. The options are
    where the column Shown of Table 12 puts them. Editing a storage leaves the
    value of a hidden property as it is. A password field is empty on edit.
    The password stays unchanged when the field is left empty. A storage added
    in the dialog has the same configuration as one added with `pvesm`.
12. **A cluster upgraded node by node**
    ([risk 3](#risks)). One node runs libpve-storage-perl 9.1.16, and one runs
    9.1.17. Both activate, snapshot and deactivate the volumes of one VM, and
    the VM migrates between them both ways.
13. **The SAN view on a node with libpve-storage-perl 9.1.19 or later**
    ([question 5](#5-td_docs_san_wipe_warned_in_operator_guides),
    [dataloss_pve_storage_san_wipe_takes_attached_joviandss_lun_as_unused](#dataloss_pve_storage_san_wipe_takes_attached_joviandss_lun_as_unused)).
    With a JovianDSS disk active on the node, the SAN view lists its LUN with
    the vendor and the target name that the iSCSI guide names. A disk
    activated through the storage API, with no VM to open it, shows whether
    the view lists it as unused. Nothing is wiped.

What these steps cannot reach:

- a node with a storage API below 15
  ([gap_lab_node_with_storage_api_below_15](#gap_lab_node_with_storage_api_below_15)).
  Step 1 covers it only with stubbed versions. From libpve-storage-perl
  8.0.0~1 on, the package still has to work there
  ([question 8](#8-td_plugin_api_lowest_version_9_kept),
  [question 18](#18-td_docs_proxmox_ve_8_named_lowest_release)).
- a node at storage API 16, with libpve-storage-perl 9.1.12 to 9.1.16, where
  the plugins report 16 instead of 15. Step 1 covers it only with stubbed
  versions.
- the NFS snapshot path of a VM state volume. No guest operation snapshots a
  state volume: qemu-server rolls back only the drives of a VM (qemu-server
  `src/PVE/QemuConfig.pm:561-568`). The unit tests of
  [impl_plugin_nfs_snapshot_paths_guest_volume_type_normalised](#impl_plugin_nfs_snapshot_paths_guest_volume_type_normalised)
  cover it.
- a stored value that is not a whole number, for an option that becomes
  `integer`. pve-common's parser of `storage.cfg` drops it, and the unit tests
  do not load that parser.
- the NFS rollback diagnostic's fallback to the type's name. The diagnostic
  runs only when a snapshot's file is missing. Only a unit test with stubs of
  `OpenEJovianDSS/NFSCommon.pm` reaches it.
- a downgrade after a restriction. Only the changelog entry covers it, in
  words.
- a cluster with mixed releases, once the lab cluster is upgraded
  ([question 9](#9-td_lab_pve_91_cluster_upgraded_for_testing)). Step 12 and
  the check of step 10 on a node below pve-manager 9.2.29 then have no node to
  run on. Risk 3 then rests on reading the code.
- a node with the old plugin in a cluster with a restricted storage. The
  documentation says that a cluster with mixed plugin releases is not
  supported, and no step runs one
  ([question 21](#21-td_docs_mixed_plugin_versions_not_supported)).
- the SAN wipe and the multipath blacklist
  ([Coexistence with the current pve-storage](#coexistence-with-the-current-pve-storage)).
  No step wipes a LUN: this document only warns of the wipe
  ([question 5](#5-td_docs_san_wipe_warned_in_operator_guides)).
  The blacklist has no step: a later record takes it
  ([question 10](#10-td_plugin_multipath_blacklist_left_to_later_record)).

## Relationship to other designs
[Relationship_to_other_designs](#relationship-to-other-designs)

- The NVMe-oF plugin design, `docs/design/0009-nvmeof-plugin-design.md` on
  branch `nvmeof-plugin`. It shares this document's number
  ([question 1](#1-td_adr_record_number_0009_shared_with_nvmeof_design)) and
  waits for it
  ([question 2](#2-td_plugin_api_v17_support_before_nvmeof_plugin)). It was
  written before the current pve-storage brought the in-tree `nvmeof` type and
  `PVE::NVMeOF`. It has to be read against them before work on it resumes. A
  third plugin type would face the questions of this document again: its
  version, its volume types and its property declarations.
- [Password resolution through `$ctx`](../design/0005-password-resolution-through-ctx.md):
  the plugin types and their password directories. This document does not
  change them.
- [Sensitive data transfer control](../design/0008-sensitive-data-transfer-control.md):
  the sensitive properties and the password file. This document does not
  change them. The plugins already meet version 17's rule on sensitive
  properties
  ([rule_pve_api_v17_sensitive_property_optional_in_options](#rule_pve_api_v17_sensitive_property_optional_in_options)).
- [Multi-layer lock](../design/0006-multi-layer-lock-design.md) and
  [Volume activation with reactivation](../design/0007-volume-activation-with-reactivation.md):
  the lock and activation code. This document changes that code only in the
  type checks of `_activate_volume` and `_deactivate_volume`, and in the
  content types that `activate_storage` accepts.
- [Conventions of design documents](../design/README.md) and
  [the CHAP ADR](0001-add-chap-auth.md): the earlier formats of this project's
  documents.
- [Known issues](../issues/ISSUES.md), Issue 11: the NFS plugin's notes from
  the review of storage API version 15.
- pve-storage, its `ApiChangeLog` and its code at `1b20a75`, read only.
- pve-testing: where the [Testing](#testing) steps run on a live node, and
  where `issues/` registers the names of this document
  ([question 7](#7-td_adr_names_registry_in_pve_testing_issues)).

### Future work: property isolation
[Future_work_property_isolation](#future-work-property-isolation)

Each plugin would own its property names, so that no name pve-storage takes
later could leave it out
([aopt_plugin_api_v17_volume_types_adopted_properties_isolated](#aopt_plugin_api_v17_volume_types_adopted_properties_isolated)).
What is known so far:

- the two plugins isolate together or not at all;
- the NFS plugin would declare its own copies of the JovianDSS properties and
  of `server`, `export` and `options`;
- a pve-storage below 9.1.18 needs today's layout, although 9.1.17 already
  reports version 17. So the release, not the API version, picks the layout,
  and both layouts have to stay equal in names and formats;
- a plugin must not declare a common property of the base plugin, nor
  `delete` or `digest`.

### Future work: SAN LUN inventory
[Future_work_SAN_LUN_inventory](#future-work-san-lun-inventory)

[dataloss_pve_storage_san_wipe_takes_attached_joviandss_lun_as_unused](#dataloss_pve_storage_san_wipe_takes_attached_joviandss_lun_as_unused).
pve-storage has no plugin method by which a plugin claims a LUN, and commit
`c5529ca`, which brought the wipe, does not mention one. Until such a method
exists, a JovianDSS LUN counts as used only while a process holds it open for
writing on the node that checks. Until then the iSCSI guide warns of the wipe
([question 5](#5-td_docs_san_wipe_warned_in_operator_guides)).

### Future work: cluster-wide multipath configuration
[Future_work_cluster_wide_multipath_configuration](#future-work-cluster-wide-multipath-configuration)

[bug_plugin_multipath_conf_blacklists_luns_of_every_other_array](#bug_plugin_multipath_conf_blacklists_luns_of_every_other_array).
pve-storage adds two kinds of LUN to multipath's allow list: those of its
iSCSI storages with `managed-multipath`, and the WWIDs an operator enters. Its
commit `51b8a5c` says that a plugin method for third-party storages can still
be added later. Its drop-ins and the plugin's drop-in share
`/etc/multipath/conf.d/`. Its `auto_resize grow_only` also applies to the
plugin's maps. The record that takes this work also takes the blacklist
([question 10](#10-td_plugin_multipath_blacklist_left_to_later_record)).

## Advice
[Advice](#advice)

- The user (2026-11-25):
  - the problem: make the plugins compatible with the latest storage API;
  - the number of this document and the delay of the NVMe-oF plugin
    (questions [1](#1-td_adr_record_number_0009_shared_with_nvmeof_design)
    and [2](#2-td_plugin_api_v17_support_before_nvmeof_plugin));
  - the option of the Decision
    ([question 4](#4-td_plugin_option_volume_types_adopted));
  - the format of the record, `ADR.spec.md`, with the ADRs of
    joviandss-kubernetescsi as worked examples.
- The user (2026-11-28):
  - the order of the priorities
    ([question 3](#3-td_adr_priorities_order_confirmed));
  - the updated format of the record, `ADR.spec.md`: its Wording rules, the
    alphabetical order of the Appendix, and the fixes to its
    inconsistencies, among them the Choices field of a tactical decision
    and questions of every kind in Tactical concerns;
  - the questions that wait on the user go to Open questions;
  - the oldest pve-storage the package supports
    ([question 8](#8-td_plugin_api_lowest_version_9_kept));
  - access to the lab nodes, and their upgrade
    ([question 9](#9-td_lab_pve_91_cluster_upgraded_for_testing)).
- The user (2026-11-30):
  - a JovianDSS volume is attached to a node only while a guest uses it, and
    removed once no guest does
    ([dataloss_pve_storage_san_wipe_takes_attached_joviandss_lun_as_unused](#dataloss_pve_storage_san_wipe_takes_attached_joviandss_lun_as_unused));
  - the split of the former question 5 into questions
    [5](#5-td_docs_san_wipe_warned_in_operator_guides) and
    [10](#10-td_plugin_multipath_blacklist_left_to_later_record);
  - the answer to [question 5](#5-td_docs_san_wipe_warned_in_operator_guides):
    a warning in the operator guides;
  - for [question 6](#6-td_plugin_web_ui_options_placed_per_ui_options_table):
    hiding properties as a choice; the table of the dialog's options in
    [UI-Options](#ui-options), with its column Shown; `config`,
    `delete_timeout`, `server` and every option whose name starts with
    `jdssc_` or `multipath_` hidden; `block_size`, `bwlimit`,
    `cluster_prefix`, `data_port`, `debug`, `log_file` and `luns_per_target`
    under Advanced; and the column Shown as the answer;
  - the answer to
    [question 7](#7-td_adr_names_registry_in_pve_testing_issues): the folder
    `issues/` in pve-testing;
  - the answer to
    [question 10](#10-td_plugin_multipath_blacklist_left_to_later_record): a
    later record for the multipath blacklist;
  - the answer to
    [question 11](#11-td_plugin_create_subdirs_hidden_for_iscsi): hide
    `create-subdirs` for the iSCSI plugin;
  - the answer to
    [question 12](#12-td_docs_plugin_on_every_node_before_content_type_restriction):
    a note on the upgrade order in the documentation, the release notes and
    Consequences;
  - the answer to
    [question 13](#13-td_docs_delete_timeout_default_and_limit_corrected):
    correct the documentation;
  - the answer to
    [question 14](#14-td_plugin_property_titles_listed_in_ui_options): a
    column Title in Table 12, drafted from the operator guides and the
    engineering page;
  - the answer to [question 15](#15-td_docs_series_released_as_1_2_0): release
    1.2.0;
  - the answer to
    [question 16](#16-td_plugin_series_merged_to_main_released_later): merge
    into `main`, release later with other changes;
  - the answer to
    [question 17](#17-td_docs_upgrade_order_in_plugin_installation_and_updating):
    `docs/Plugin-installation-and-updating.md`;
  - the answer to
    [question 19](#19-td_plugin_release_waits_for_lab_testing_steps): the lab
    steps pass before the release;
  - three reviews of this document, with the points that wait on the user as
    open questions: questions 11 to 13, 14 to 17, and 18 and 19.
- The user (2026-12-01):
  - the answer to
    [question 18](#18-td_docs_proxmox_ve_8_named_lowest_release): correct the
    text only, naming Proxmox VE 8 as the lowest release;
  - every code change of the series shown as a diff in the Appendix, with the
    function of each hunk named;
  - a smaller change of the NFS plugin's two lookups, with no helper, and of
    the parser;
  - the question what an older pve-storage does with content types it does not
    know;
  - two reviews of this document, with the points that wait on the user as
    questions 20 to 24;
  - the answer to
    [question 20](#20-td_plugin_content_types_offered_at_any_version): list
    the content types at any version;
  - a rewording of question 21, and its answer,
    [question 21](#21-td_docs_mixed_plugin_versions_not_supported): no lab
    test, and the documentation says that mixed plugin releases in a cluster
    are not supported;
  - the answer to
    [question 22](#22-td_plugin_delete_timeout_declared_integer): declare
    `delete_timeout` as `integer`;
  - the answer to
    [question 23](#23-td_docs_jdssc_call_limit_named_on_engineering_page):
    name the hard limit on the engineering page;
  - the answer to [question 24](#24-td_docs_root_readme_left_unchanged): leave
    the root `README.md` unchanged;
  - question 25, raised while question 22 was answered, and its answer,
    [question 25](#25-td_plugin_port_and_lun_options_integer_and_advanced):
    declare the three as `integer`, and put `control_port` under Advanced;
  - two more reviews of this document, and the answers to the four points they
    raised: [question 26](#26-td_plugin_ssl_cert_verify_default_1),
    [question 27](#27-td_docs_same_plugin_release_on_every_node),
    [question 28](#28-td_docs_engineering_page_types_integer) and
    [question 29](#29-td_adr_names_registry_committed_with_series);
  - a rewording of
    [impl_plugin_nfs_snapshot_paths_guest_volume_type_normalised](#impl_plugin_nfs_snapshot_paths_guest_volume_type_normalised)
    and of its two findings, with one code listing per finding, first in the
    Appendix and then, at the user's request, in the item;
  - Tactical concerns moved after the Decision, as the format of these records
    now orders it;
  - the diff of every other item moved from the Appendix into the item, as the
    format now allows;
  - two more reviews of this document, and the fixes they led to;
  - the Problem statement's last sentence with its typos fixed, and the answer
    to
    [question 30](#30-td_lab_nfs_rollback_step_running_vm_state_and_container):
    step 4 rolls back a running VM with its state, and a container;
  - two new Wording rules of the format: one sentence per line, and short sentences that build an idea step by step;
  - the answers to [question 31](#31-td_docs_same_plugin_version_recommended_on_every_install_page) and [question 32](#32-td_adr_record_committed_before_series): every installation page recommends the same plugin version, and this document is committed before the series;
  - the acceptance of this document by its approver.
- pve-storage at `1b20a75`, libpve-storage-perl 9.1.25 (read 2026-11-25): the
  `ApiChangeLog`, and the code behind Tables 1 to 3 and behind the rules of
  [What "compliant" means](#what-compliant-means).
- pve-storage commits (read 2026-11-25):
  - `3c65a2f` and `41b27f4`: the volume types;
  - `31af09d`, `f1190f8` and `d5cffae`: isolation, sensitive properties, and
    activation after the configuration lock;
  - `5994840` and `51b8a5c`: the multipath configuration;
  - `c5529ca`: the SAN wipe.
- pve-storage commits `3cc29a0`, `a799f75`, `e2dc01a` and `280bb6b`, and the
  releases after them (read 2026-11-28): the storage API versions 9 to 12, for
  [question 8](#8-td_plugin_api_lowest_version_9_kept).
- pve-manager at `2744df62`, 9.2.41, commits `b3781b97` and `ba140c9d` (read
  2026-11-25): the custom plugins in the Add menu and their display name in
  the summary, first in 9.2.29.
- pve-storage commits `2e5f0af`, `6a98c4b`, `08a33ed`, `b4a6440`, `81f9d4d`,
  `cd10dff` and `b24e01c`, and the releases after them (read 2026-11-30): the
  SAN inventory, volume groups on SAN LUNs, the loading of isolating plugins,
  and the first release of each item of Table 2.
- pve-manager commits `fdaf8754`, first in 9.2.36, and `d079fb4b`, whose SAN
  view first shipped in 9.2.34 (read 2026-11-30): the "Custom Plugins" list
  and the SAN view.
- pve-storage commits `8848f01`, `b6df595`, `4f90625` and `7c24229`, the
  loader of libpve-storage-perl 7.1-2 (`PVE/Storage.pm:102`), and pve-common
  at `54925b0`, `src/PVE/SectionConfig.pm` (read 2026-11-30): guest identity,
  the support of isolating plugins, the first release that declares
  `create-base-path` and `create-subdirs`, and how `storage.cfg` and the
  plugins' options are checked.
- pve-storage commits `5f84cec`, `0fe12a4` and `2d2a703`, all first in
  libpve-storage-perl 9.1.17 (read 2026-11-30): the plugin metadata for the
  dialog, `advanced-properties` and `hidden-properties`, for
  [question 6](#6-td_plugin_web_ui_options_placed_per_ui_options_table).
- pve-manager commit `c5fc7599`, first in 9.2.40, and its SAN view at
  `2744df62` (read 2026-11-30): the guards before a wipe, and the columns of
  the SAN view, for
  [question 5](#5-td_docs_san_wipe_warned_in_operator_guides).
- pve-common, `src/PVE/JSONSchema.pm` (read 2026-11-25): `title` in a property
  schema.
- pve-storage-plugin-examples, `plugin-sshfs` (read 2026-11-25): a third-party
  plugin's display name, titles and advanced properties.
- The analysis of the plugins against the current pve-storage, given to the
  user in the session that wrote this document (2026-11-25).
- A copy of `29c3e9c` with the diffs of [What changes](#what-changes) applied
  (2026-12-01): its unit tests, and a check with the storage API stubbed at
  17.
- libpve-storage-perl 9.1.11, 9.1.16 and 8.0.0~1, pve-common 7.1-1, and
  pve-manager's `www/manager6/storage/CustomEdit.js` at `2744df62` (read
  2026-12-01): how an older pve-storage treats a content type it does not
  know, the check of options in Proxmox VE 7, and which values of a checkbox
  the add dialog saves.
- The lab nodes (read 2026-11-28 and 2026-11-30): their releases and their
  iSCSI scan setting, for
  [question 9](#9-td_lab_pve_91_cluster_upgraded_for_testing), the gaps and
  [dataloss_pve_storage_san_wipe_takes_attached_joviandss_lun_as_unused](#dataloss_pve_storage_san_wipe_takes_attached_joviandss_lun_as_unused).
- Seven reviews of this document (2026-11-30): its consistency and wording,
  its claims about the plugins' code and about the code of Proxmox VE, two dry
  runs of its implementation, and two checks of its edits.
- The unit tests of this repository, run on `29c3e9c` (2026-11-25):
  [Measurements](#measurements).

## Appendix
[Appendix](#appendix)

### Coexistence with the current pve-storage
[Coexistence_with_the_current_pve_storage](#coexistence-with-the-current-pve-storage)

These faults arise where the iSCSI plugin's devices meet features of the
current pve-storage that are not part of the API. Each was found by reading
the code and the commit that brought the feature. The Decision only warns of
the first in the iSCSI guide, and leaves the second to a later record.

#### dataloss_pve_storage_san_wipe_takes_attached_joviandss_lun_as_unused

| | |
|---|---|
| Where | pve-storage `src/PVE/Storage/SAN.pm:56-68` and `:198-224`, where the SAN inventory assigns a LUN to a storage, and `:315-367`, the check that the wipe of commit `c5529ca` and the volume groups on SAN LUNs of commit `6a98c4b` run on the same criteria |
| What happens | pve-storage counts a LUN as used by a storage in three cases only. The LUN is the base of an LVM storage, or it holds the volume group of a storage with `vgname`, such as LVM or LVM-thin. Or it belongs to the target of a storage that serves images from a `target`, such as iSCSI with an images content type, iSCSI direct or ZFS over iSCSI, or to the subsystem of an NVMe over Fabrics storage that serves images. A JovianDSS LUN counts as used only while a process on the node holds it open for writing. The wipe refuses such a LUN only while it is in use on the node that wipes. Only root can wipe: the API method has no permissions, and the web UI offers the wipe only to `root@pam` (pve-manager `www/manager6/node/SANLuns.js:178-182`). From pve-manager 9.2.40 (commit `c5fc7599`), the wipe dialog asks to confirm that no other host or storage plugin uses the LUN, when the cluster has a storage of an external plugin. The SAN view offers the wipe, and Node > Disks > LVM makes a volume group. A new volume group refuses a LUN that holds data |
| Effect | a JovianDSS LUN that is attached to a node but not open there is offered for wiping in the SAN view, and for a new volume group under Node > Disks > LVM if it holds no data. The plugin attaches a disk only while a guest uses it. Deactivation removes the disk's device and logs out of the target once no LUN record is left (`OpenEJovianDSS/Common.pm:4548`, `:4431`). So the disk of a stopped VM, or of a VM on another node, is not attached. Two cases remain. The first is another disk on the same target. A VM's disks share the targets of its target group `vm-<vmid>`, up to `luns_per_target` on each (`:2270-2292`). A deactivated disk stays on its target: deactivation unpublishes only snapshots (`:4600-4607`) and VM states (`OpenEJovianDSSPlugin.pm:1965-1976`). The login at `:2817` attaches every LUN of the target, with `node.session.scan = auto`, as on the lab nodes. On a resize or a size not yet known, the rescan at `:5170` attaches every LUN of every session of the node, and the one at `:5180` every LUN of the target. Such a disk has no LUN record on the node and no process holds it open. An unused disk of a running VM is one. The second case is a disk whose deactivation failed. That deactivation ends with an error (`:4593`) |
| Evidence | code reading of `SAN.pm`, of pve-manager's SAN view at `2744df62`, and of the plugin's activation and deactivation. The commit messages of `c5529ca`, `6a98c4b` and `c5fc7599`. The lab's `/etc/iscsi/iscsid.conf`, read 2026-11-30. Not run |
| Assigned to | the warning: [impl_docs_api_v17_support](#impl_docs_api_v17_support) ([question 5](#5-td_docs_san_wipe_warned_in_operator_guides)). The fault itself is not assigned: [Future work: SAN LUN inventory](#future-work-san-lun-inventory) |

#### bug_plugin_multipath_conf_blacklists_luns_of_every_other_array

| | |
|---|---|
| Where | [`configs/multipath/open-e-joviandss.conf:25-35`](../../configs/multipath/open-e-joviandss.conf#L25-L35), installed as `/etc/multipath/conf.d/open-e-joviandss.conf` ([`Makefile:35`](../../Makefile#L35)) |
| What happens | the drop-in blacklists every vendor and makes an exception only for `SCST_`. This applies to every multipath device of the node |
| Effect | on a node with the package, multipath refuses every LUN of another array. pve-storage's cluster-wide multipath configuration reports each WWID it adds for such a LUN as refused. On that node, an in-tree iSCSI storage with `managed-multipath` gets no map, and neither does a Fibre Channel LUN |
| Evidence | code reading, and the commit message of pve-storage `51b8a5c`. Not run |
| Assigned to | not assigned: a later record ([question 10](#10-td_plugin_multipath_blacklist_left_to_later_record)). [Future work: cluster-wide multipath configuration](#future-work-cluster-wide-multipath-configuration) |

### Compliance matrix
[Compliance_matrix](#compliance-matrix)

**Table 7 — The rules, by plugin** · `tbl_compliance_by_rule`

| Rule | iSCSI plugin, current code | NFS plugin, current code | With the Decision applied |
|---|---|---|---|
| [rule_pve_api_version_reported_is_host_version_within_supported_range](#rule_pve_api_version_reported_is_host_version_within_supported_range) | fails: [bug_plugin_api_reports_15_on_api_v17_host](#bug_plugin_api_reports_15_on_api_v17_host) | fails: the same finding | met |
| [rule_pve_api_v17_every_guest_volume_type_handled](#rule_pve_api_v17_every_guest_volume_type_handled) | met while it answers `images` | met while it reports 15. Fails once it reports 17: [bug_plugin_nfs_volume_snapshot_mount_private_path_dies_on_guest_volume_type](#bug_plugin_nfs_volume_snapshot_mount_private_path_dies_on_guest_volume_type), [bug_plugin_nfs_rollback_missing_snapshot_diagnostic_uses_volume_type_as_subdir](#bug_plugin_nfs_rollback_missing_snapshot_diagnostic_uses_volume_type_as_subdir) | met |
| [rule_pve_api_v17_volume_type_reported_where_known](#rule_pve_api_v17_volume_type_reported_where_known) | fails: [bug_plugin_iscsi_vm_state_volumes_listed_as_vm_disks](#bug_plugin_iscsi_vm_state_volumes_listed_as_vm_disks) | met once it reports 17, by the inherited parser | met |
| [rule_pve_api_v17_content_types_offered_where_held](#rule_pve_api_v17_content_types_offered_where_held) | not offered | not offered | met |
| [rule_pve_api_v17_sensitive_property_optional_in_options](#rule_pve_api_v17_sensitive_property_optional_in_options) | met | met | met |
| [rule_pve_api_v17_isolation_only_at_api_17](#rule_pve_api_v17_isolation_only_at_api_17) | not set | not set | not set |
| [rule_pve_api_v16_format_names_checked_in_base_alloc_and_rename](#rule_pve_api_v16_format_names_checked_in_base_alloc_and_rename) | met: it has its own `alloc_image` and `rename_volume` | met: raw files with the `.raw` extension | met |
| [rule_plugin_one_package_runs_on_api_9_to_17](#rule_plugin_one_package_runs_on_api_9_to_17) | met from libpve-storage-perl 8.0.0~1 (API 10) to API 15; on Proxmox VE 7 the package does not load ([question 18](#18-td_docs_proxmox_ve_8_named_lowest_release)) | met from libpve-storage-perl 8.0.0~1 (API 10) to API 15; on Proxmox VE 7 the package does not load | met from libpve-storage-perl 8.0.0~1 on; on Proxmox VE 7 the package does not load |

### Evidence
[Evidence](#evidence)

**Table 8 — Evidence sources** · `tbl_evidence_sources`

| Source | What it is | Use |
|---|---|---|
| The current code, `29c3e9c` | the plugins, `OpenEJovianDSS/`, the tests, the operator documentation and the multipath configuration of `main` | every line reference to this repository, Table 3, Table 12 and Measurements |
| pve-storage at `1b20a75` | the `ApiChangeLog` and the code of libpve-storage-perl 9.1.25 | Tables 1 and 2, the rules, and [Coexistence with the current pve-storage](#coexistence-with-the-current-pve-storage) |
| The history of pve-storage | the commits that raised `APIVER`, and the releases after them | Table 1, and [question 8](#8-td_plugin_api_lowest_version_9_kept) |
| pve-manager at `2744df62` | the storage view of the web UI, `www/manager6/dc/StorageView.js`, the dialog of a custom plugin, `www/manager6/storage/CustomEdit.js`, and the SAN view | what the dialog shows, Table 12, [gap_lab_custom_plugin_storage_dialog](#gap_lab_custom_plugin_storage_dialog), and the guards before a wipe |
| pve-common at `54925b0` (9.2.15) | `src/PVE/JSONSchema.pm`, the schema of a property schema, and `src/PVE/SectionConfig.pm`, the parser of `storage.cfg` | the `title` key on older nodes, the `integer` types of [question 22](#22-td_plugin_delete_timeout_declared_integer) and [question 25](#25-td_plugin_port_and_lun_options_integer_and_advanced), the third choice of [question 11](#11-td_plugin_create_subdirs_hidden_for_iscsi), and [risk 4](#risks) |
| pve-common 7.1-1 | `src/PVE/SectionConfig.pm`, the check of options in Proxmox VE 7 | [risk 8](#risks) |
| pve-storage-plugin-examples, `plugin-sshfs` | a third-party plugin with UI metadata | [impl_plugin_web_ui_metadata_display_name_titles_advanced](#impl_plugin_web_ui_metadata_display_name_titles_advanced) |
| A copy of `29c3e9c` with the diffs of [What changes](#what-changes) applied (2026-12-01) | the code of the series, written ahead of the implementation; its 351 unit tests, and a check with the storage API stubbed at 17 | that the diffs apply and keep today's behaviour, and that they do what the items describe |
| The unit tests, run on `29c3e9c` | the Perl tests of `tests/` and the jdssc tests | Table 10 |
| The lab, read 2026-11-28 and 2026-11-30 | the package versions and the storage API of the three lab nodes, and their iSCSI scan setting | [question 9](#9-td_lab_pve_91_cluster_upgraded_for_testing), [Measurements](#measurements), the gaps, and [dataloss_pve_storage_san_wipe_takes_attached_joviandss_lun_as_unused](#dataloss_pve_storage_san_wipe_takes_attached_joviandss_lun_as_unused) |

Every finding of this document comes from reading the code. No live run has
checked one yet. Where a code reading and a live run disagree, the run wins.
Where the `ApiChangeLog` and the code of pve-storage disagree, the code wins,
and this document says where they differ.

### Evidence gaps
[Evidence_gaps](#evidence-gaps)

#### gap_lab_node_with_storage_api_v17

| | |
|---|---|
| Kind | a situation never recorded |
| Situation | either plugin on a node that runs libpve-storage-perl 9.1.17 or later |
| Why it matters | every finding of [Version 17 in the current code](#version-17-in-the-current-code) shows only there, and so do Testing steps 2 to 11 and 13, and the newer node of step 12 |
| Result | not run. When the lab was read, its nodes ran libpve-storage-perl 9.1.16 ([Measurements](#measurements)). The user upgrades them ([question 9](#9-td_lab_pve_91_cluster_upgraded_for_testing)) |

#### gap_lab_custom_plugin_storage_dialog

| | |
|---|---|
| Kind | a situation never recorded |
| Situation | the add and edit dialog of pve-manager 9.2.29 or later, for a `joviandss` and a `joviandss-nfs` storage |
| Why it matters | pve-manager builds the dialog from the plugins' options at any version, and [question 6](#6-td_plugin_web_ui_options_placed_per_ui_options_table) decides its sections |
| Result | not run. When the lab was read, its nodes ran pve-manager 9.2.28 ([Measurements](#measurements)). The user upgrades them ([question 9](#9-td_lab_pve_91_cluster_upgraded_for_testing)). When the lab was read, its package source offered pve-manager 9.3.1, newer than the 9.2.41 read here, so the dialog code of that release is read again before Testing step 11 |

#### gap_lab_node_with_storage_api_below_15

| | |
|---|---|
| Kind | a situation never recorded |
| Situation | either plugin on a node whose storage API is below 15. The plugins' lowest version is 9, but the package loads only from libpve-storage-perl 8.0.0~1, at storage API 10. On libpve-storage-perl 7.0-14 to 7.4-4, also at API 10, it does not load ([question 18](#18-td_docs_proxmox_ve_8_named_lowest_release)) |
| Why it matters | only the helpers' fallbacks run there, and the releases from libpve-storage-perl 8.0.0~1 on stay supported ([question 8](#8-td_plugin_api_lowest_version_9_kept), [question 18](#18-td_docs_proxmox_ve_8_named_lowest_release)) |
| Result | not run |

No attempt has closed a gap yet. The first two close on the upgraded lab
cluster (Testing steps 2 to 11 and 13,
[question 9](#9-td_lab_pve_91_cluster_upgraded_for_testing)). The third closes
only with a node on an older release, because the releases from
libpve-storage-perl 8.0.0~1 on stay supported
([question 8](#8-td_plugin_api_lowest_version_9_kept)).

### ID sources
[ID_sources](#id-sources)

**Table 9 — Where the names and IDs come from** · `tbl_id_sources`

| Names and IDs | Meaning | Source |
|---|---|---|
| `bug_`, `dataloss_`, `gap_`, `rule_`, `aopt_` and `impl_` names | the findings, gaps, rules, options and implementation items of this document | this document. The `bug_`, `dataloss_`, `gap_`, `rule_` and `impl_` names are registered in pve-testing, `issues/` ([question 7](#7-td_adr_names_registry_in_pve_testing_issues)) |
| `td_` names | the tactical decisions, numbered as the questions were | this document |
| Issue 11 | an entry of the project's list of known issues | `docs/issues/ISSUES.md` |
| designs 0005 to 0008 | the project's design documents | `docs/design/` |
| the NVMe-oF plugin design | a design document numbered 0009 | `docs/design/0009-nvmeof-plugin-design.md`, branch `nvmeof-plugin` |
| commit hashes of pve-storage, pve-manager and pve-common | the commits read | the repositories of Proxmox VE |

### Measurements
[Measurements](#measurements)

**Counted on the current code, `29c3e9c`.**

**Table 10 — Size of the change surface** · `tbl_change_surface`

| What | iSCSI plugin | NFS plugin |
|---|---|---|
| entries of `options()` | 47 | 38 |
| properties declared | 40: 28 in `properties()`, 12 of `lock_properties()` | 0 |
| places that read the type `parse_volname` answers (Table 3) | 6, and the parser | 2 |
| Perl unit tests of `tests/`, all passing | 351 in 10 files, both plugins together | |
| jdssc unit tests, `jdssc/tests/` | 177 passed, 4 skipped | |

**Read on the lab on 2026-11-28**, with `pveversion -v`, `apt-cache policy`
and `PVE::Storage::APIVER` on each node:

- the three lab nodes formed one cluster;
- each ran proxmox-ve 9.2.0, pve-manager 9.2.28 and libpve-storage-perl
  9.1.16, whose storage API is 16 and age 7;
- each had the plugin package `open-e-joviandss-proxmox-plugin` 1.1.1;
- the package source offered libpve-storage-perl 9.1.26 and pve-manager 9.3.1.
  The changelog of 9.1.26 has one entry since 9.1.25, about the rescan of
  in-tree iSCSI storages.

### Terms
[Terms](#terms)

**Table 11 — Terms** · `tbl_terms`

| Term | Meaning |
|---|---|
| storage API, version | the interface between pve-storage and a storage plugin. Its version is `PVE::Storage::APIVER`. A plugin says which version it implements in `api()` |
| age | `PVE::Storage::APIAGE`: how many versions below the current one pve-storage still loads |
| pve-storage, libpve-storage-perl | the storage library of Proxmox VE, and the package that ships it |
| pve-manager | the package of the Proxmox VE web UI and its API |
| plugin type | `joviandss` for the iSCSI plugin, and `joviandss-nfs` for the NFS plugin |
| `plugindata` | the method by which a plugin describes its content types, formats and sensitive properties. From libpve-storage-perl 9.1.17, pve-storage also reads from it the plugin's metadata for the web UI, whatever version the plugin reports |
| property, option | a key of a storage's section in `storage.cfg`. A plugin declares properties in `properties()`, and lists the ones its storages use in `options()` |
| common property | a property the base plugin declares, which every plugin may use |
| property isolation | `'isolate-properties' => 1`: a plugin's properties belong to it alone |
| sensitive property | a property whose value goes to the plugin's hooks and not to `storage.cfg`. Here these are the passwords |
| lock properties | the 12 properties of `lock_properties()`: the type, path, acquire timeout and hold timeout of each of the three lock classes `jdssc_general`, `jdssc_info` and `multipath` |
| volume type | the first answer of `parse_volname`: `images`, `vm-vol`, `vm-state`, `ct-vol`, `rootdir`, `iso` and the others |
| guest type | `images`, `vm-vol`, `vm-state` or `ct-vol`: the types of the volumes of VMs and containers |
| content type | a type of content a storage holds, listed in its `content` property. `images` and `rootdir` allow every guest type of VMs and of containers |
| VM disk, VM state | a disk of a VM (`vm-vol`), and the saved RAM of a VM snapshot or of a hibernated VM (`vm-state`) |
| container volume | a volume of a container (`ct-vol`). A raw one has a name like a VM disk |
| custom plugin | a third-party storage plugin, as the web UI names it |
| dialog | the web UI's form to add or edit a storage |
| advanced section, hidden property | the part of the dialog shown only once Advanced is ticked, which holds the properties of `advanced-properties`; and a property of `hidden-properties`, which the dialog leaves out |
| SAN inventory | pve-storage's list of the LUNs a node sees, with the storage that uses each |
| SAN view | the page Node > SAN of the web UI, from pve-manager 9.2.34, which shows a node's SAN inventory and offers to wipe a LUN |
| LUN record | the file in which the iSCSI plugin keeps, on each node, the target, the LUN and the device of a volume it activated there, under `/etc/joviandss/state` |
| operator guides | `docs/Plugin-configuration.md` (the iSCSI guide) and `docs/Plugin-configuration-NFS.md` (the NFS guide). The engineering page, `docs/Plugin-configuration-engineering.md`, describes the REST tuning properties apart from them |
| LUN, zvol | the logical unit of an iSCSI target. Here each LUN is a zvol, a ZFS volume on the appliance |
| WWID | the identifier of a LUN that multipath keys its maps by |
| drop-in | a file under `/etc/multipath/conf.d/` that multipath reads with its configuration |
| lab | the Proxmox VE cluster and the appliances that pve-testing runs on |

### UI-Options
[UI_Options](#ui-options)

**The options of both storage types, read on the current code, `29c3e9c`, and
on pve-manager at `2744df62`.** pve-manager 9.2.29 and later builds the add
and edit dialog of a storage from them (`www/manager6/storage/CustomEdit.js`).
Today the dialog puts each option where the column Dialog today says, in the
order of this table. An option that pve-storage declares carries its title,
except `mkdir`. Any other option is labelled with its name.
[Question 6](#6-td_plugin_web_ui_options_placed_per_ui_options_table) moves
some options to the advanced section and leaves some out, as the column Shown
gives them.

The columns:

- **Title**: the label of the option's field. For each of the 40 JovianDSS
  properties, the title that stage 3 gives it
  ([question 14](#14-td_plugin_property_titles_listed_in_ui_options)). For an
  option that pve-storage declares, pve-storage's own title, marked
  (pve-storage); `mkdir` has none. A field that pve-manager draws for every
  type may show another label, such as Enable for `disable`.
- **Plugins**: the plugins whose `options()` list the option, 47 for the
  iSCSI plugin and 38 for the NFS plugin (Table 10).
- **Dialog today**: where the dialog puts the option and how it treats it.
  *main* is the main section. A *required* field must be filled when a storage
  is added. A *fixed* field is read only on edit. A *sensitive* field never
  shows the value, and an empty field leaves it unchanged. An *own field,
  first* comes first in its section, with a widget of its own. A *panel of
  every type* field and the *Backup Retention tab* are drawn by pve-manager
  for every storage type, and the tab, for a type that holds no backups, is
  left out when a storage is added and greyed out when it is edited. Neither
  follows the advanced and hidden flags.
- **Shown**: where the dialog shows the option, as
  [question 6](#6-td_plugin_web_ui_options_placed_per_ui_options_table) and
  [question 11](#11-td_plugin_create_subdirs_hidden_for_iscsi) decide.
  `normal` is shown without ticking Advanced, `advanced` the section shown
  once Advanced is ticked, and `hidden` is not in the dialog. The fields drawn
  for every type stay `normal`, as they do not follow the flags, and a
  required option stays in the dialog when a storage is added.
- **Default**: the `default` of the option's schema. Where the schema has
  none, the value the code falls back to, marked (code), or the one jdssc
  applies, marked (jdssc). The lock values are in
  `OpenEJovianDSS/Lock.pm:75-108`.
- **Described in**: the operator page that describes the option. The *iSCSI
  guide* is `docs/Plugin-configuration.md`, the *NFS guide*
  `docs/Plugin-configuration-NFS.md`, and the *engineering page*
  `docs/Plugin-configuration-engineering.md`. The NFS guide's *inherited
  list* names the options of pve-storage and refers to the Proxmox VE
  documentation for them.
- **Relation**: the options it works with, and where this document refers to
  it.

**Table 12 — Options in the storage dialog** · `tbl_ui_options`

| Option | Title | Plugins | Dialog today | Shown | Default | Described in | What it does | Relation |
|---|---|---|---|---|---|---|---|---|
| `block_size` | Block Size | iSCSI | main | `advanced` | `16K` | iSCSI guide | block size of a new volume, 4K to 1M | with `thin_provisioning`, read when a volume is created |
| `bwlimit` | Bandwidth Limit (pve-storage) | NFS | main | `advanced` | none | NFS guide, inherited list | bandwidth limits of storage operations | pve-storage's own option, as for the in-tree `nfs` type |
| `chap_enabled` | CHAP Authentication | iSCSI | main | `normal` | `0` | iSCSI guide; `docs/CHAP-Authentication.md` | turns on CHAP for the storage's iSCSI targets | needs `chap_user_name` and `chap_user_password` |
| `chap_user_name` | CHAP User | iSCSI | main | `normal` | none | iSCSI guide | CHAP initiator user name | read only while `chap_enabled` is 1 |
| `chap_user_password` | CHAP Password | iSCSI | main, sensitive | `normal` | none | iSCSI guide | CHAP initiator password, kept out of `storage.cfg` | read only while `chap_enabled` is 1 |
| `cluster_prefix` | Cluster Prefix | iSCSI | main, fixed | `advanced` | none | iSCSI guide; `docs/Cluster-Prefix.md` | prefix of the volume names, which keeps the volumes of two Proxmox clusters on one pool apart | goes before every volume name in `pool_name` |
| `config` | jdssc Config File | iSCSI | main | `hidden` | none | none | a jdssc configuration file, passed with `-c` (`OpenEJovianDSS/Common.pm:1407-1410`) | — |
| `content` | Content (pve-storage) | both | own field, first | `normal` | iSCSI `images,rootdir`; NFS `images` | iSCSI and NFS guides | the content types the storage holds | stage 2 adds `vm-vol`, `vm-state` and `ct-vol`, which pve-storage accepts from 9.1.17 ([impl_plugin_content_types_vm_vol_vm_state_ct_vol_offered](#impl_plugin_content_types_vm_vol_vm_state_ct_vol_offered)) |
| `content-dirs` | Content Directories (pve-storage) | both | main | iSCSI `advanced`; NFS `normal` | none | NFS guide, inherited list; not the iSCSI guide | names of the sub-directories per content type | under `path`, with `create-subdirs` |
| `control_addresses` | Control Addresses | both | main | `normal` | `data_addresses`, and for NFS then `server` (code) | iSCSI and NFS guides | the appliance's addresses for REST requests | with `control_port`, `user_name`, `user_password` and `ssl_cert_verify`; the `jdssc_rest_` options retry over them |
| `control_port` | Control Port | both | main | `advanced` | `82` | iSCSI and NFS guides | the REST port, one for every control address | for `control_addresses` |
| `create-base-path` | Create Base Directory (pve-storage) | both | main | `normal` | `yes` (pve-storage) | iSCSI and NFS guides | creates `path` if it does not exist | for `path` |
| `create-subdirs` | Populate Base Directory (pve-storage) | both | main | iSCSI `hidden`; NFS `normal` | `yes` (pve-storage) | NFS guide, inherited list; not the iSCSI guide | NFS: creates the sub-directories of the content types. iSCSI: no effect, as the plugin's `activate_storage` does not call the base one, which alone reads it ([question 11](#11-td_plugin_create_subdirs_hidden_for_iscsi)) | under `path`, with `content-dirs`; replaces `mkdir` |
| `data_addresses` | Data Addresses | both | main; required for iSCSI | `normal` | none | iSCSI and NFS guides | iSCSI: the appliance's addresses for iSCSI data. NFS: a middle tier of the REST addresses, not the mount | iSCSI: with `data_port`. NFS: between `control_addresses` and `server` |
| `data_copy_bs` | Copy Block Size | iSCSI | main | `advanced` | `64K` | none | dd block size of an offline export or import of a volume; on import also the size of the zero detection | — |
| `data_port` | Data Port | iSCSI | main | `advanced` | `3260` | iSCSI guide | the iSCSI port, one for every data address | for `data_addresses` |
| `debug` | Debug Logging | both | main | `advanced` | `0` | iSCSI and NFS guides | writes debug messages to the log | with `log_file` |
| `delete_timeout` | Delete Timeout | iSCSI | main | `hidden` | `600` in the schema and the guide; the code uses 118 (`OpenEJovianDSS/Common.pm:485`) | iSCSI guide | seconds a volume delete may take | every jdssc call is cut to 117 seconds (`OpenEJovianDSS/Common.pm:1424-1425`), so a value above 117 has no effect ([question 13](#13-td_docs_delete_timeout_default_and_limit_corrected)) |
| `disable` | Disable (pve-storage) | both | panel of every type, as Enable | `normal` | none | iSCSI and NFS guides | turns the storage off | does not follow the advanced or hidden flags |
| `export` | Export Path (pve-storage) | NFS | main, required, fixed | `normal` | none | NFS guide | the share the appliance exports; it also names the pool | with `server` and `options` |
| `format` | Default Format (pve-storage) | NFS | main | `normal` | `raw` | NFS guide, inherited list | image format of new volumes; `raw` only | — |
| `jdssc_general_lock_acquire_timeout` | General Lock Wait | both | main | `hidden` | `1200` (code) | none | seconds to wait for the general lock | the four `jdssc_general_lock_` options set one lock together |
| `jdssc_general_lock_hold_timeout` | General Lock Hold Limit | both | main | `hidden` | `119` (code) | none | longest hold of the general lock, in seconds; 0 removes the deadline, though a cluster lock still stops at 117 seconds | the four `jdssc_general_lock_` options set one lock together |
| `jdssc_general_lock_path` | General Lock Directory | both | main | `hidden` | set by the type | none | directory of the general lock | must suit `jdssc_general_lock_type` |
| `jdssc_general_lock_type` | General Lock Scope | both | main | `hidden` | `cluster` (code) | none | scope of the general lock: `node` or `cluster` | the four `jdssc_general_lock_` options set one lock together |
| `jdssc_info_lock_acquire_timeout` | Info Lock Wait | both | main | `hidden` | `40` (code) | none | seconds to wait for the info lock | the four `jdssc_info_lock_` options set one lock together |
| `jdssc_info_lock_hold_timeout` | Info Lock Hold Limit | both | main | `hidden` | `119` (code) | none | longest hold of the info lock, in seconds; 0 removes the deadline, though a cluster lock still stops at 117 seconds | the four `jdssc_info_lock_` options set one lock together |
| `jdssc_info_lock_path` | Info Lock Directory | both | main | `hidden` | set by the type | none | directory of the info lock | must suit `jdssc_info_lock_type` |
| `jdssc_info_lock_type` | Info Lock Scope | both | main | `hidden` | `node` (code) | none | scope of the info lock: `node` or `cluster` | the four `jdssc_info_lock_` options set one lock together |
| `jdssc_rest_connect_timeout` | REST Connect Timeout | both | main | `hidden` | `5` | engineering page; NFS guide names it | seconds to wait for a TCP connection to one control address | with `control_addresses` |
| `jdssc_rest_read_timeout` | REST Read Timeout | both | main | `hidden` | `570` | engineering page; NFS guide names it | seconds of silence in a REST reply before jdssc gives up on it | the whole call is bounded by `jdssc_timeout` |
| `jdssc_rest_request_send_cycle_attempts` | REST Retry Rounds | both | main | `hidden` | `17` | engineering page; NFS guide names it | rounds over the control addresses before a request is given up | with `jdssc_rest_request_send_cycle_delay` |
| `jdssc_rest_request_send_cycle_delay` | REST Retry Delay | both | main | `hidden` | `3` | engineering page; NFS guide names it | seconds between two rounds | with `jdssc_rest_request_send_cycle_attempts` |
| `jdssc_rest_send_retry_on_decode_error_attempts` | REST Resends on Bad Reply | both | main | `hidden` | `5` | engineering page; NFS guide names it | re-sends of a request whose reply is not valid JSON | — |
| `jdssc_timeout` | jdssc Timeout | iSCSI | main | `hidden` | `113` | none; the engineering page names it | seconds one jdssc call may run, cut to 117 | bounds the `jdssc_rest_` retries |
| `log_file` | Log File | both | main | `advanced` | `/var/log/joviandss/joviandss.log` | iSCSI and NFS guides | the plugin's log file | with `debug` |
| `luns_per_target` | LUNs per Target | iSCSI | main | `advanced` | `8` | iSCSI guide | most LUNs on one target of a VM | with `target_prefix`; the targets of [question 5](#5-td_docs_san_wipe_warned_in_operator_guides) |
| `max-protected-backups` | Maximum Protected (pve-storage) | NFS | Backup Retention tab | `normal` | pve-storage | NFS guide, inherited list | protected backups per guest | with `prune-backups`, for the `backup` content type |
| `mkdir` | none (pve-storage) | NFS | main | `normal` | `yes` (pve-storage) | NFS guide, inherited list | creates `path` and its sub-directories | deprecated by pve-storage for `create-base-path` and `create-subdirs` |
| `multipath` | Multipath | iSCSI | main | `normal` | `0` | iSCSI guide; `docs/Multipathing.md` | attaches volumes through multipath | with the `multipath_lock_` options and the drop-in of [question 10](#10-td_plugin_multipath_blacklist_left_to_later_record) |
| `multipath_lock_acquire_timeout` | Multipath Lock Wait | iSCSI | main | `hidden` | `60` (code) | none | seconds to wait for the multipath lock | the four `multipath_lock_` options set one lock together |
| `multipath_lock_hold_timeout` | Multipath Lock Hold Limit | iSCSI | main | `hidden` | `60` (code) | none | longest hold of the multipath lock, in seconds; 0 removes the deadline, though a cluster lock still stops at 117 seconds | the four `multipath_lock_` options set one lock together |
| `multipath_lock_path` | Multipath Lock Directory | iSCSI | main | `hidden` | set by the type | none | directory of the multipath lock | must suit `multipath_lock_type` |
| `multipath_lock_type` | Multipath Lock Scope | iSCSI | main | `hidden` | `node` (code) | none | scope of the multipath lock: `node` or `cluster` | the four `multipath_lock_` options set one lock together |
| `nodes` | Nodes (pve-storage) | NFS | panel of every type | `normal` | every node | NFS guide, inherited list | the nodes that may use the storage | the iSCSI plugin does not list it, so its dialog hides the field; does not follow the advanced or hidden flags |
| `options` | Mount Options (pve-storage) | NFS | main | `normal` | none | NFS guide | NFS mount options | with `server` and `export` |
| `path` | Path (pve-storage) | both | iSCSI main; NFS main, required, fixed | `normal` | none | iSCSI and NFS guides | a directory on the node. The iSCSI plugin keeps no data in it; the NFS plugin mounts the export there | with `create-base-path`. `options()` of the iSCSI plugin lists it as optional, but the plugin dies without it (`OpenEJovianDSS/Common.pm:315`) |
| `pool_name` | Pool | iSCSI | main, required, fixed | `normal` | `Pool-0` | iSCSI guide | the appliance pool that holds the volumes | with `cluster_prefix` |
| `preallocation` | Preallocation (pve-storage) | NFS | own selector | `normal` | `metadata` (pve-storage) | NFS guide, inherited list | preallocation of new images | with `format` |
| `prune-backups` | Backup Retention (pve-storage) | NFS | Backup Retention tab | `normal` | none | NFS guide, inherited list | how many backups to keep | with `max-protected-backups`, for the `backup` content type |
| `server` | Server (pve-storage) | NFS | main, required, fixed | `hidden` | none | NFS guide | the address the export is mounted from | with `export`; the last tier of the REST addresses |
| `shared` | Shared (pve-storage) | both | own field, first | `normal` | `0` (code) | iSCSI and NFS guides | marks the storage as the same on every node | — |
| `ssl_cert_verify` | Verify TLS Certificate | both | main | `normal` | `1` (jdssc). Stage 3 makes it the schema's default ([question 26](#26-td_plugin_ssl_cert_verify_default_1)) | iSCSI and NFS guides | verifies the appliance's certificate on REST | for `control_addresses` |
| `target_prefix` | Target Prefix | iSCSI | main | `normal` | `iqn.2025-04.proxmox.joviandss.iscsi:` | iSCSI guide | the start of every iSCSI target name of the storage | with `luns_per_target`; two storages with one prefix share targets (`OpenEJovianDSS/Common.pm:4455`) |
| `thin_provisioning` | Thin Provisioning | iSCSI | main | `normal` | `1` | iSCSI guide | creates new volumes as thin | with `block_size` |
| `user_name` | REST User | both | main, required | `normal` | `admin` | iSCSI and NFS guides | the REST user | with `user_password` |
| `user_password` | REST Password | both | main, sensitive | `normal` | none | iSCSI and NFS guides | the REST password, kept out of `storage.cfg` | with `user_name` |

### Version 17 in the current code
[Version_17_in_the_current_code](#version-17-in-the-current-code)

These faults show on a pve-storage with version 17, the two NFS faults only
once the plugins report 17. Each was found by reading the code against the
current pve-storage. This document fixes each of them.

#### bug_plugin_api_reports_15_on_api_v17_host

| | |
|---|---|
| Where | [`OpenEJovianDSSPlugin.pm:111-121`](../../OpenEJovianDSSPlugin.pm#L111-L121), [`OpenEJovianDSSNFSPlugin.pm:55-65`](../../OpenEJovianDSSNFSPlugin.pm#L55-L65), `api` |
| What happens | the highest version the plugins answer is 15, so they answer 15 to a pve-storage at 17 |
| Effect | pve-storage prints that the plugin implements an older API on every load. It does so in every daemon and in every `pvesm`, `qm` and `pct` call |
| Evidence | code reading, and pve-storage `src/PVE/Storage.pm:166-169` |
| Assigned to | [impl_plugin_api_version_17_reported](#impl_plugin_api_version_17_reported), stage 2 |

#### bug_plugin_nfs_volume_snapshot_mount_private_path_dies_on_guest_volume_type

| | |
|---|---|
| Where | [`OpenEJovianDSSNFSPlugin.pm:198-212`](../../OpenEJovianDSSNFSPlugin.pm#L198-L212), `volume_snapshot_mount_private_path`. `_path` calls it for a snapshot ([`:184-195`](../../OpenEJovianDSSNFSPlugin.pm#L184-L195)) |
| What happens | it turns the volume type into a directory with pve-storage's table of directories by content type. The table has `images`, but not `vm-vol`, `vm-state` or `ct-vol`, so the function dies with `unknown vtype`. The parser that the plugin inherits answers these types as soon as the plugin reports version 17 |
| Effect | the plugin cannot give the path of any snapshot of a guest volume, so every rollback fails. It fails at [`:507`](../../OpenEJovianDSSNFSPlugin.pm#L507), after a clone of the snapshot was published as a share and mounted, and before the cleanup of [`:654-686`](../../OpenEJovianDSSNFSPlugin.pm#L654-L686) runs. So the clone's share stays on the appliance, and stays mounted on the node |
| Evidence | code reading against pve-storage `src/PVE/Storage/Plugin.pm:905-913` and `:1052-1060` |
| Assigned to | [impl_plugin_nfs_snapshot_paths_guest_volume_type_normalised](#impl_plugin_nfs_snapshot_paths_guest_volume_type_normalised), stage 1 |

#### bug_plugin_nfs_rollback_missing_snapshot_diagnostic_uses_volume_type_as_subdir

| | |
|---|---|
| Where | [`OpenEJovianDSSNFSPlugin.pm:591-593`](../../OpenEJovianDSSNFSPlugin.pm#L591-L593), the diagnostic of a rollback whose snapshot path does not exist |
| What happens | when a rollback finds no snapshot file, it writes each directory on the way to the file to the debug log. For a type that the table of directories does not have, it takes the type's name as the directory |
| Effect | on version 17 the log shows `vm-vol/<vmid>`, a directory that never exists, while the files are in `images/<vmid>`. The rollback fails either way, because the file is missing ([`:616-617`](../../OpenEJovianDSSNFSPlugin.pm#L616-L617)). The finding shows only once [bug_plugin_nfs_volume_snapshot_mount_private_path_dies_on_guest_volume_type](#bug_plugin_nfs_volume_snapshot_mount_private_path_dies_on_guest_volume_type) is closed: until then the same rollback dies earlier, in the path lookup (`OpenEJovianDSSNFSPlugin.pm:507`) |
| Evidence | code reading |
| Assigned to | [impl_plugin_nfs_snapshot_paths_guest_volume_type_normalised](#impl_plugin_nfs_snapshot_paths_guest_volume_type_normalised), stage 1 |

#### bug_plugin_iscsi_vm_state_volumes_listed_as_vm_disks

| | |
|---|---|
| Where | [`OpenEJovianDSSPlugin.pm:2151-2153`](../../OpenEJovianDSSPlugin.pm#L2151-L2153), `parse_volname` |
| What happens | it answers `images` for a `vm-<VMID>-state-<NAME>` volume. pve-storage types a listed `images` volume as `vm-vol` unless the parser says `vm-state` |
| Effect | on libpve-storage-perl 9.1.17 and later, a listing by `vm-state` holds no JovianDSS VM state. The states are listed as VM disks |
| Evidence | code reading against pve-storage `src/PVE/Storage.pm:1418-1430` |
| Assigned to | [impl_plugin_iscsi_guest_volume_type_reported](#impl_plugin_iscsi_guest_volume_type_reported), stage 1, which takes effect with stage 2 |

### What "compliant" means
[What_compliant_means](#what-compliant-means)

This document holds the plugins to the rules below. Most come from the
`ApiChangeLog` for versions 16 and 17. One comes from pve-storage's loader
(`src/PVE/Storage.pm:152-169`), and one from this project. Some
rules cover offers that version 17 makes optional. They are rules here
because the Decision takes those offers.

#### rule_pve_api_version_reported_is_host_version_within_supported_range

| | |
|---|---|
| Requirement | `api()` answers the pve-storage version when the plugin supports it, and its highest supported version otherwise |
| Checked against | pve-storage `src/PVE/Storage.pm:152-169` |

#### rule_pve_api_v17_every_guest_volume_type_handled

| | |
|---|---|
| Requirement | every place that reads a type from `parse_volname` treats `images`, `vm-vol`, `vm-state` and `ct-vol` alike. This holds for the plugin's own parser and for an inherited one |
| Checked against | the `ApiChangeLog`, version 17, the volume types |

#### rule_pve_api_v17_volume_type_reported_where_known

| | |
|---|---|
| Requirement | a plugin whose names tell a VM disk from a VM state answers `vm-vol` and `vm-state`, as the in-tree plugins do through `guest_volume_vtype` |
| Checked against | the `ApiChangeLog`, version 17, and pve-storage `src/PVE/Storage.pm:1418-1430` |

#### rule_pve_api_v17_content_types_offered_where_held

| | |
|---|---|
| Requirement | `plugindata` lists `vm-vol`, `vm-state` and `ct-vol` where the storage can hold volumes of the type |
| Checked against | the `ApiChangeLog`, version 17, the content types. Also the `plugindata` of the in-tree NFS plugin, pve-storage `src/PVE/Storage/NFSPlugin.pm:54-70` |

#### rule_pve_api_v17_sensitive_property_optional_in_options

| | |
|---|---|
| Requirement | each property of `sensitive-properties` is optional where `options()` lists it |
| Checked against | the `ApiChangeLog`, version 17, the plugin metadata |

#### rule_pve_api_v17_isolation_only_at_api_17

| | |
|---|---|
| Requirement | `isolate-properties` is set only when `api()` answers 17 or more, and only on libpve-storage-perl 9.1.18 or later. On 9.1.17, which reports 17, once a plugin isolates, no storage can be updated without its type, which the web UI and `pvesm set` do not send. An isolating plugin declares no common property of the base plugin, nor `delete` or `digest` |
| Checked against | pve-storage `src/PVE/Storage.pm:73-90`, and commits `08a33ed` and `4f90625`, first in 9.1.18 |

#### rule_pve_api_v16_format_names_checked_in_base_alloc_and_rename

| | |
|---|---|
| Requirement | a plugin that inherits `alloc_image` or `rename_volume` has names that `volname_for_format` accepts for its formats |
| Checked against | the `ApiChangeLog`, version 16, and pve-storage `src/PVE/Storage/Plugin.pm:1274`, `:2669` |

#### rule_plugin_one_package_runs_on_api_9_to_17

| | |
|---|---|
| Requirement | from libpve-storage-perl 8.0.0~1 on, the package loads and behaves as before on every version it answers below 17, apart from the version 16 it reports on 9.1.12 to 9.1.16 and the type checks of `delete_timeout`, `luns_per_target`, `control_port` and `data_port`. It calls no function that the pve-storage of the node lacks |
| Checked against | the plugins' `api()`, and the unit tests under a stubbed version |
