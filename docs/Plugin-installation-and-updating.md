# Installing/Uninstalling

The JovianDSS Proxmox plugin can be deployed using the automated installation script (recommended), installing the Debian package manually, or by running the Makefile-based installation from source.

**Important**  
The JovianDSS plugin **must** be installed on **every** Proxmox VE node in your cluster.
Install the same version of the plugin on every node.

The plugin runs on Proxmox VE 8 and later: libpve-storage-perl 8.0.0~1 is the lowest release it supports.
On Proxmox VE 7 the plugin stops `PVE::Storage` from loading, and with it the node's API and web UI once they restart.

## Automated Installation (Recommended)

The easiest way to install the JovianDSS Proxmox plugin is using our automated installation script. This script handles downloading, verification, and installation across all cluster nodes.

### Fresh Installation

It is recommended to run the installation command via `ssh`, *not* through the [Proxmox Web UI shell](https://pve.proxmox.com/wiki/Graphical_User_Interface#:~:text=syntax%2E-,Shell).
The plugin installation requires a restart of Proxmox services, which the [Web UI shell](https://pve.proxmox.com/wiki/Graphical_User_Interface#:~:text=syntax%2E-,Shell) shell depends on.
Therefore, using the `--restart` flag in the Web UI shell will abruptly terminate the terminal session and prematurely stop the installation script.

**Install on all cluster nodes over `ssh`**

```bash
curl -fsSL https://raw.githubusercontent.com/open-e/JovianDSS-Proxmox/main/install.pl | perl - --all-nodes --restart
```

**Install on all cluster nodes with [Proxmox Web UI shell](https://pve.proxmox.com/wiki/Graphical_User_Interface#:~:text=syntax%2E-,Shell)**

If installing from the [Proxmox Web UI shell](https://pve.proxmox.com/wiki/Graphical_User_Interface#:~:text=syntax%2E-,Shell), do not use the `--restart` flag:

```bash
curl -fsSL https://raw.githubusercontent.com/open-e/JovianDSS-Proxmox/main/install.pl | perl - --all-nodes
```

Once installation is complete, restart the Proxmox VE services on all cluster nodes:

```bash
systemctl restart pvedaemon
systemctl restart pvestatd.service
systemctl restart pveproxy.service
systemctl restart pve-ha-lrm.service
systemctl restart pve-ha-crm.service
```

### Additional Options

```bash
# Install latest stable version on local node only
curl -fsSL https://raw.githubusercontent.com/open-e/JovianDSS-Proxmox/main/install.pl | perl -

# Install pre-release version on all nodes
curl -fsSL https://raw.githubusercontent.com/open-e/JovianDSS-Proxmox/main/install.pl | perl - --pre --all-nodes

# Install specific version on all nodes
curl -fsSL https://raw.githubusercontent.com/open-e/JovianDSS-Proxmox/main/install.pl | perl - --version v1.0.0 --all-nodes

# Test installation without making changes
curl -fsSL https://raw.githubusercontent.com/open-e/JovianDSS-Proxmox/main/install.pl | perl - --dry-run --all-nodes
```

More about installation script can be found at [here](https://github.com/open-e/JovianDSS-Proxmox/wiki/Installation-script).

### Download and Run Locally

If you prefer to download and inspect the script first:

```bash
# Download the script
curl -fsSL https://raw.githubusercontent.com/open-e/JovianDSS-Proxmox/main/install.pl -o install.pl

# Make it executable and run
chmod +x install.pl
./install.pl --all-nodes

# View available options
./install.pl --help
```

### Security Features

The installation script includes several security features:

- **Package verification**: Downloads and verifies SHA256 checksums when available
- **HTTPS-only downloads**: All downloads use secure HTTPS connections
- **Source verification**: Downloads packages directly from GitHub releases
- **Cluster discovery**: Automatically discovers all cluster nodes
- **Confirmation prompts**: Shows all affected nodes before proceeding

### Troubleshooting

If you encounter issues:

1. **Permission errors**: Try adding `--sudo` flag if not running as root
2. **Network issues**: Ensure nodes can access GitHub and have internet connectivity
3. **SSH issues**: For cluster operations, ensure SSH key authentication is set up between nodes

After installation, proceed to the [Configuration](#configuration) section to set up storage configurations.

## Automated Removal

Automated removal from all nodes in the cluster can be accomplished by invoking the installation script with the `--remove` flag:

**Remove from all cluster nodes**

```bash
curl -fsSL https://raw.githubusercontent.com/open-e/JovianDSS-Proxmox/main/install.pl | perl - --remove --all-nodes
```

In the same manner, removal from a single node can be done using:

**Remove from a single node**

```bash
curl -fsSL https://raw.githubusercontent.com/open-e/JovianDSS-Proxmox/main/install.pl | perl - --remove
```

## Manual Installation for `deb` package

```bash
apt install ./open-e-joviandss-proxmox-plugin-v1.0.0-0.deb
```

After installation  restart the Proxmox VE services to make them aware of plugin.

```bash
systemctl restart pvedaemon
systemctl restart pvestatd.service
systemctl restart pveproxy.service
systemctl restart pve-ha-lrm.service
systemctl restart pve-ha-crm.service
```

To remove the plugin call:

```bash
apt remove -y open-e-joviandss-proxmox-plugin
```

## Install from source 

Installation can be done by `make` inside source code folder:

```bash
apt install git python3-oslo.utils python3-yaml python3-requests python3-retry open-iscsi multipath-tools sg3-utils libstring-util-perl
git clone https://github.com/open-e/JovianDSS-Proxmox.git
cd ./JovianDSS-Proxmox
make install
```

Removing JovianDSS Proxmox plugin:

```bash
make uninstall
```


## Updating a cluster

Every node of a cluster has to run the same plugin release, 1.2.0 or later.
A cluster with mixed plugin releases is not supported.
Update the plugin on all nodes, for example with the `--all-nodes` option of the installation script.

From release 1.2.0, a storage can be limited to VM disks, VM states or container volumes, with the content types `vm-vol`, `vm-state` and `ct-vol`.
These content types need libpve-storage-perl 9.1.17 on every node.
Before a storage is limited to one of them, every node also needs pve-manager 9.2.29 and this plugin, 1.2.0 or later.
pve-storage itself refuses to add one of them to a storage while any node runs a pve-manager older than 9.2.29.

All nodes of a cluster share one storage configuration.
A node with an older plugin does not know the content types `vm-vol`, `vm-state` and `ct-vol`.
When a storage is limited to one of them, that node misreads it:

- an NFS storage disappears from that node, and its guests cannot use their volumes there;
- an iSCSI storage stays, but that node sees no content types on it, and uses it for nothing.

So update the plugin on every node before you limit a storage to one of these content types.

## Configuration

For a concise walk-through, see the [iSCSI Quick Start guide](https://github.com/open-e/JovianDSS-Proxmox/wiki/Quick-Start-iSCSI) or the [NFS Quick Start guide](https://github.com/open-e/JovianDSS-Proxmox/wiki/Quick-Start-NFS).

For a full listing of all configuration options and their meanings, refer to the [Plugin Configuration guide](https://github.com/open-e/JovianDSS-Proxmox/wiki/Plugin-configuration).
