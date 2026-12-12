# Understanding Volume and Snapshot Names in JovianDSS Proxmox Plugin

This guide explains how your VM disks and snapshots get their names when using the JovianDSS Proxmox plugin. Understanding this helps you manage your storage more effectively and avoid common naming issues.

## The Big Picture

When you create a VM disk in Proxmox, the plugin stores it on JovianDSS in one of two ways, depending on the storage type:
1. **iSCSI storage:** each disk is a zvol, a block volume with a name like `v_vm-100-disk-0`
2. **NFS storage:** the whole storage is one dataset, and each disk is a file in it, like `images/100/vm-100-disk-0.raw`

Snapshots follow the same split, so this guide has four parts:
- [iSCSI Zvol Naming Rules](#iscsi-zvol-naming-rules)
- [iSCSI Zvol Snapshot Naming Rules](#iscsi-zvol-snapshot-naming-rules)
- [NFS Dataset Volume Naming Rules](#nfs-dataset-volume-naming-rules)
- [NFS Dataset Snapshot Naming Rules](#nfs-dataset-snapshot-naming-rules)

## How Proxmox Names Your Disks

Proxmox follows a simple, predictable pattern for naming VM disks:

**For regular VMs:**
- First disk: `vm-100-disk-0`
- Second disk: `vm-100-disk-1`
- Third disk: `vm-100-disk-2`

**For VM templates:**
- Template disks get a "base-" prefix: `base-100-disk-0`
- This happens on iSCSI storages only; on NFS storages the disk files keep their `vm-` names

The number "100" in these examples is the VM ID - a unique number Proxmox assigns to each virtual machine. Your VMs might have different numbers like 101, 102, 200, etc.

**Complete disk names in Proxmox:**
When you see disks in the Proxmox interface, they appear with the storage name first:
- `local:vm-100-disk-0` (disk on "local" storage)
- `jdss-storage:vm-101-disk-1` (disk on JovianDSS iSCSI storage)
- `jdss-nfs:101/vm-101-disk-1.raw` (disk on JovianDSS NFS storage)

## iSCSI Zvol Naming Rules

The iSCSI plugin stores each disk as a zvol on JovianDSS.
JovianDSS has strict rules about what characters can be used in volume names. Understanding these rules helps explain why the plugin sometimes creates different types of names.

### JovianDSS Character Limitations
JovianDSS volumes can only contain these characters:
- **Letters:** a-z, A-Z (both uppercase and lowercase)
- **Numbers:** 0-9
- **Special characters:** Only underscore (_) and dash (-)
- **Maximum length:** 132 characters, prefix included; the pool name is not counted

**Important:** JovianDSS cannot use periods, spaces, slashes, or any other special symbols in volume names.

### How the Plugin Handles Different Volume Names

The plugin automatically chooses the right naming strategy based on what characters are in the volume name Proxmox requests.

#### Simple Names with Standard Prefix (v_)
When Proxmox requests a volume name that only contains allowed characters, the plugin adds a simple `v_` prefix.

**What qualifies as a simple name:**
- Only letters (a-z, A-Z)
- Only numbers (0-9)
- Only underscores (_) and dashes (-)
- No spaces, periods, or other special characters

Letters and digits from other alphabets also count: `vm-100-disk-café` becomes `v_vm-100-disk-café`, not a `vh_` name.
Whether JovianDSS accepts such names has not been tested, so use only the ASCII characters above.

**Example:**
- Proxmox requests: `vm-100-disk-0`
- JovianDSS creates: `v_vm-100-disk-0`

**Encoding examples:** `jdssc` encodes any name, but the iSCSI plugin only manages guest disks named like `vm-<vmid>-…` or `base-<vmid>-…`, so Proxmox cannot use these:
- `backup-server-001` becomes `v_backup-server-001`
- `web_server_disk_1` becomes `v_web_server_disk_1`

The `v_` prefix marks a volume managed by the plugin. JovianDSS itself does not interpret it.

#### Complex Names with Human-Friendly Prefix (vh_)
The `vh_` prefix stands for **human friendly**.
The plugin uses it when Proxmox requests a volume name that contains characters JovianDSS doesn't support.
The name after the prefix has two parts:
- **First part:** the name in a human-friendly form that JovianDSS can store
- **Second part:** the original name in Base32 format

**What triggers human-friendly naming:**
- Periods (.) - common in file extensions like `.raw`, `.qcow2`
- Spaces - like `my disk name`
- Slashes (/ or \) - from path-like names
- Special symbols - @, #, $, %, etc.
- Any other symbol; letters and digits from other alphabets, such as `é`, do not count (see [Simple Names](#simple-names-with-standard-prefix-v_))

**How human-friendly naming works:**
1. The plugin takes the original name from Proxmox
2. Creates a sanitized version by replacing problematic characters with underscores
3. Converts the entire original name using Base32 encoding
4. Combines them in the format: `vh_{sanitized}_{base32-encoded}`

**Base32 encoding explained:**
Base32 encoding converts any text into a format that only uses letters A-Z and numbers 2-7.
This ensures the name will be compatible with JovianDSS, no matter what special characters were in the original name.
Base32 padding characters (`=`) are replaced with dashes.

**Example:**
- Proxmox requests: `vm-100-disk-0.raw`
- JovianDSS creates: `vh_vm-100-disk-0_raw_OZWS2MJQGAWWI2LTNMWTALTSMF3Q----`

**Encoding examples:** `jdssc` encodes these too, but Proxmox cannot use them as guest disks:
- `my server disk` becomes `vh_my_server_disk_NV4SA43FOJ3GK4RAMRUXG2Y-`
- `backup/vm-100/disk-0` becomes `vh_backup_vm-100_disk-0_MJQWG23VOAXXM3JNGEYDAL3ENFZWWLJQ`

**Important notes about human-friendly names:**
- They become much longer than the original name
- The sanitized portion keeps them human-readable
- The Base32 portion ensures the complete original name is preserved
- The volume works exactly the same as a simple-named volume
- You can still manage them normally through Proxmox

#### Clone Names
**Clones:** a clone gets the next free disk name of the new VM, so it normally has a simple `v_` name:
- Original: `v_vm-100-disk-0`
- Clone to VM 101: `v_vm-101-disk-0`

A **linked clone** of a template shares data with the template disk and depends on it.
Delete the linked clones before deleting the template.
The plugin makes a linked clone from a snapshot of the template disk; see [Snapshots with `v_` Names](#snapshots-with-v_-names).
A **full clone** is an independent copy.

### Special Volume Names

#### Snapshot Extended Clones (`se_` prefix)
When you need to **attach** a snapshot in Proxmox (to browse its contents or mount it), the plugin creates a temporary clone volume with an `se_` prefix.
On NFS storages `se_` is the name of the snapshot itself; see [NFS Dataset Snapshot Naming Rules](#nfs-dataset-snapshot-naming-rules).

**How `se_` clone names are formed:**
```
se_{snapshot_name}_{base32-encoded-volume-reference}
```

**Examples:**
- Attaching snapshot "before-update" from volume `vm-100-disk-0`
- Creates extended clone: `se_before-update_{base32-encoded-vm-100-disk-0}`

- Attaching snapshot "daily-backup" from complex volume name
- Creates extended clone: `se_daily-backup_{base32-encoded-volume-info}`

#### Extended Clones and Linked Clones
- **Extended clones** (`se_` prefix): Temporary, read-only access to snapshot data
- **Linked clones** (`v_` prefix): Permanent, writable volumes created from snapshots

**Key differences:**
| Feature | `se_` Extended Clones | `v_` Linked Clones |
|---------|---------------------|-------------------|
| Purpose | Temporary snapshot access | Permanent new volume |
| Writable | Read-only | Fully writable |
| Lifetime | Until detached | Until manually deleted |
| Storage | Shared with original | Shared with original, plus its own changes |
| Management | Automatic | Manual |

## iSCSI Zvol Snapshot Naming Rules

On iSCSI storages a Proxmox snapshot of a disk is a ZFS snapshot of that disk's zvol.
A snapshot name has to pass the rules of both Proxmox and the plugin. Proxmox checks the name first, and its rules are the stricter ones.

### Proxmox Snapshot Name Limitations
Proxmox snapshot names can only contain these characters:
- **First character:** a letter, a-z or A-Z
- **Other characters:** letters, numbers 0-9, underscore (_) and dash (-)
- **Length:** 2 to 40 characters

**Reserved names:** `current` cannot be used for any snapshot. VMs also refuse `pending`, in any letter case, and containers refuse `vzdump`.

These limitations apply on NFS storages too.

### How the Plugin Stores Snapshot Names
Every name Proxmox accepts uses only letters, numbers, `_` and `-`, so the plugin keeps it unchanged and adds the `s_` prefix: `s_{snapshot_name}`, for example `before-update` becomes `s_before-update`.

These are **true ZFS snapshots** - read-only point-in-time references, kept until you delete them in Proxmox. They take no space when created and grow as the volume changes.

A snapshot made in Proxmox never gets an `sh_` or `shv_` name. Those are for names with other characters, which Proxmox does not allow.

### JovianDSS Length Limits
- **Snapshot:** no limit of its own, but the full name `<pool>/<volume>@<snapshot>` can be at most 255 characters
- **Clone used to attach a snapshot:** at most 132 characters, the same as a volume

The attach clone is the one that can run out of room. Its name holds the snapshot name and the Base32 form of the volume name, and Base32 makes a name about 1.6 times longer (see [Snapshot Extended Clones](#snapshot-extended-clones-se_-prefix)). With a 40-character snapshot name, the volume name, including the [cluster prefix](Cluster-Prefix), can be at most 55 characters.

**Important:** JovianDSS refuses a longer clone name, so attaching that snapshot fails. Shorter snapshot names leave more room.

### Special Snapshot Names

#### Snapshots with `v_` Names
When Proxmox makes a **linked clone** of a template, the plugin first takes a snapshot of the template disk and names it after the new clone.
The snapshot and the new volume therefore have the same `v_` name.

**Example:** linked clone of template 100 to VM 101
- Template disk: `v_base-100-disk-0`
- Snapshot of the template disk: `v_vm-101-disk-0`
- New volume: `v_vm-101-disk-0`

A linked clone made from an existing Proxmox snapshot uses that `s_` snapshot instead, so no `v_` snapshot is created.

## NFS Dataset Volume Naming Rules

An NFS storage is one dataset on JovianDSS: the one in the storage's `export` property.
For example, `/Pools/Pool-2/test1` is dataset `test1` in pool `Pool-2`.
You create the dataset on JovianDSS yourself, and the plugin uses its name unchanged: no `v_` prefix and no [cluster prefix](Cluster-Prefix).

### Disk Files
Each disk is a file inside the dataset, named by Proxmox the same way as on any file storage:
- Disk: `images/100/vm-100-disk-0.raw`
- RAM state saved with a VM snapshot: `images/100/vm-100-state-snap1.raw`

In Proxmox the disk appears as `jdss-nfs:100/vm-100-disk-0.raw`.
The `content-dirs` property can change the `images` directory.

The plugin does not rename disk files, so the zvol rules above (`v_`, `vh_`, Base32 and the 132-character limit) do not apply to them.

### Templates and Clones
- **Templates:** converting a VM to a template marks it as a template, but its disk files keep their `vm-` names; no `base-` files are made
- **Linked clones:** not supported; Proxmox refuses them on NFS storages
- **Full clones:** supported; the clone is a new file of the new VM, for example `images/101/vm-101-disk-0.raw`

## NFS Dataset Snapshot Naming Rules

On NFS storages a Proxmox snapshot is a ZFS snapshot of the whole dataset.
Snapshot names follow the same [Proxmox rules](#proxmox-snapshot-name-limitations) as on iSCSI.

### How the Plugin Names Dataset Snapshots
All VMs share the dataset, so the plugin puts the VM ID in the snapshot name:
```
se_{vmid}_{snapshot_name}_{base32-encoded-dataset}
```

**Example:** snapshot `before-update` of VM 100 on dataset `test1` is `se_100_before-update_ORSXG5BR`.

- **One snapshot per VM:** Proxmox asks for a snapshot of each disk; the first request creates the dataset snapshot and the others reuse it
- **It covers the whole dataset,** including the files of other VMs; the plugin uses the VM ID in the name to show each VM only its own snapshots
- **It is kept until you delete it in Proxmox**

Here `se_` is the snapshot itself, not a clone as on iSCSI.

### Attaching a Dataset Snapshot
To read files from a snapshot, for example during a rollback, the plugin creates a clone of the snapshot and an NFS share for that clone.
Both get the same name as the snapshot, for example `se_100_before-update_ORSXG5BR`.

The Proxmox node mounts the share under the storage path, at `private/mounts/{vmid}/{disk file}/{snapshot_name}`, for example `private/mounts/100/vm-100-disk-0.raw/before-update`.

### Dataset Snapshot Length Limits
- **Snapshot:** no limit of its own, but the full name `<pool>/<dataset>@<snapshot>` can be at most 255 characters
- **Clone used to attach a snapshot:** at most 132 characters

The clone name holds the VM ID, the snapshot name and the Base32 form of the dataset name.
With a 40-character snapshot name, the dataset name, including any parent datasets in the export path, can be at most 45 characters, or 50 if the VM ID has 3 digits.

**Important:** JovianDSS refuses a longer clone name, so attaching that snapshot fails, and so does rolling back to it.

## Quick Reference: Name Types

Every zvol name on an iSCSI storage is built in layers:

```
<type prefix>[<cluster prefix>_]<Proxmox name>
```

For example, in `v_pveA_vm-100-disk-0`, `v_` is the type, `pveA_` is the [cluster prefix](Cluster-Prefix) and `vm-100-disk-0` is the Proxmox name.
On NFS storages the dataset keeps its own name and disks are files; see [NFS Dataset Volume Naming Rules](#nfs-dataset-volume-naming-rules).

In the tables below `<base32>` stands for a Base32-encoded name.

### Type Prefixes

| Prefix | Object | When it is used | Example |
|--------|--------|-----------------|---------|
| `v_` | Volume | iSCSI: normal disk, template or clone whose name has only letters, digits, `_` and `-` | `v_vm-100-disk-0` |
| `v_` | Snapshot | iSCSI: taken on the template disk when making a linked clone; named after the clone | `v_vm-101-disk-0` on `v_base-100-disk-0` |
| `vh_` | Volume | iSCSI: human friendly name: the name has other characters, for example the `.raw` ending of saved VM RAM state | `vh_vm-100-state-snap1_raw_<base32>` |
| `s_` | Snapshot | iSCSI: normal Proxmox snapshot | `s_snap1` |
| `se_` | Volume (clone) | iSCSI: snapshot that is being attached; `<base32>` is the source volume | `se_snap1_<base32>` |
| `se_` | Snapshot, clone and share | NFS: Proxmox snapshot, plus the temporary clone and share used to access it; `<base32>` is the dataset | `se_100_snap1_<base32>` |
| `sh_` | Snapshot | Same as iSCSI `s_`, for a snapshot name with characters Proxmox does not allow; only made by running `jdssc` by hand | `sh_snap_1_<base32>` |
| `shv_` | Volume (clone) | Same as iSCSI `se_`, for attaching an `sh_` snapshot; only made by running `jdssc` by hand | `shv_snap_1_<base32>_<base32>` |

### Prefixes Inside the Name

| Prefix | Where | Meaning |
|--------|-------|---------|
| `vm-<vmid>-disk-` | iSCSI, NFS files | VM or container disk |
| `vm-<vmid>-state-` | iSCSI, NFS files | RAM state saved with a VM snapshot |
| `base-<vmid>-disk-` | iSCSI | Template disk |
| `<cluster_prefix>_` | iSCSI | Added only if `cluster_prefix` is set; hidden from Proxmox |
| `<vmid>_` | NFS snapshots | Shows which VM owns the snapshot, because all VMs share one dataset |
| `<target_prefix>:vm-<vmid>-<n>` | iSCSI targets | Target name; does not include `cluster_prefix` |

### Prefixes Not Created by the Plugin

The plugin recognizes these prefixes but does not create them:

| Prefix | Status |
|--------|--------|
| `sp_` | NFS snapshot tied to one Proxmox volume; can only be created by running `jdssc` by hand |
| `t_` | Hidden volume; only cleanup code remains |
| `vb_`, `sb_`, `te_` | Old name formats |
| `autosnap_` | Not shown in Proxmox as a snapshot |
| `sn_` | Do not use: a snapshot with this prefix stops the plugin from listing that volume's snapshots |

### Quick Decision Guide
**If you see `v_` or `vh_` (iSCSI):** This is a regular volume that you can manage normally. A `v_` snapshot on a template disk is the one a linked clone was made from
**If you see `s_`:** This is a permanent ZFS snapshot - manage through Proxmox snapshot interface
**If you see `se_` on iSCSI:** This is a temporary snapshot access clone - don't delete it manually!
**If you see `sh_` or `shv_`:** This was made by running `jdssc` by hand, not by Proxmox
**If you see `se_` on NFS:** This is a Proxmox snapshot, or the temporary clone and share used to access it - manage through Proxmox snapshot interface

## Key Points to Remember

### To Get Simple, Clean Names (v_ prefix)
On iSCSI storages, stick to these characters in disk names:
- **Letters:** A-Z, a-z
- **Numbers:** 0-9
- **Dashes:** -
- **Underscores:** _

### What Causes Human-Friendly Names (vh_ prefix)
On iSCSI storages, these characters will trigger human-friendly naming:
- Periods (.) - common in file extensions
- Spaces - in names like "my disk"
- Slashes (/ or \) - from path-like names
- Special symbols like @#$%^&*()

### Length Limits
- **JovianDSS maximum:** 132 characters for a zvol name, prefixes included
- **Simple names (`v_`):** the original name, including the cluster prefix, can be up to 130 characters
- **Human-friendly names (`vh_`):** Can become 2-3 times longer than the original, so the original can be at most 48 characters
- **iSCSI snapshots:** see [JovianDSS Length Limits](#joviandss-length-limits)
- **NFS datasets:** keep the dataset name at most 45 characters so its snapshots can be attached; see [Dataset Snapshot Length Limits](#dataset-snapshot-length-limits)

### Reserved Prefixes
Never manually create volumes or snapshots starting with:
- `v_` or `vh_` (managed by plugin for volumes and linked clones)
- `s_`, `sh_`, `se_` or `shv_` (managed by plugin for snapshots and extended clones)
- Any prefix listed in [Prefixes Not Created by the Plugin](#prefixes-not-created-by-the-plugin)
