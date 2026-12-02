#    Copyright (c) 2025 Open-E, Inc.
#    All Rights Reserved.
#
#    Licensed under the Apache License, Version 2.0 (the "License"); you may
#    not use this file except in compliance with the License. You may obtain
#    a copy of the License at
#
#         http://www.apache.org/licenses/LICENSE-2.0
#
#    Unless required by applicable law or agreed to in writing, software
#    distributed under the License is distributed on an "AS IS" BASIS, WITHOUT
#    WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied. See the
#    License for the specific language governing permissions and limitations
#    under the License.
#
#    ACKNOWLEDGMENT
#    This plugin is based on PVE::Storage::NFSPlugin by Proxmox Server
#    Solutions GmbH. We thank the Proxmox team for their excellent work.
#    https://www.proxmox.com/

package PVE::Storage::Custom::OpenEJovianDSSNFSPlugin;

use strict;
use warnings;

use IO::File;
use Net::IP;
use File::Path;

use PVE::Network;
use PVE::Tools qw(run_command);
use PVE::ProcFSTools;
use PVE::Storage::Plugin;
use PVE::Storage::DirPlugin;
use PVE::JSONSchema qw(get_standard_option);
use PVE::Cluster;

use OpenEJovianDSS::Common qw(:all);
use OpenEJovianDSS::NFSCommon qw(:all);
use OpenEJovianDSS::Lock;

use base qw(PVE::Storage::Plugin);

my $PLUGIN_VERSION = '1.2.0-pre1-0';

#    Open-E JovianDSS NFS Proxmox plugin
#
#    0.1.0 - 2025.01.09
#               Initial prototype implementation
#               NFS-based storage with JovianDSS ZFS snapshot support
#

# Configuration

sub api {
    my $supported_apiver_min = 9;
    my $supported_apiver_max = 17;

    my $api_ver = PVE::Storage::APIVER;

    if ($api_ver >= $supported_apiver_min and $api_ver <= $supported_apiver_max) {
        return $api_ver;
    }
    return $supported_apiver_max;
}

sub type {
    return OpenEJovianDSS::Common::PLUGIN_TYPE_JOVIANDSS_NFS;
}

sub plugindata {
    return {
        content => [
            {
                images => 1,
                rootdir => 1,
                vztmpl => 1,
                iso => 1,
                backup => 1,
                snippets => 1,
                import => 1,
                'vm-vol' => 1,
                'vm-state' => 1,
                'ct-vol' => 1,
            },
            { images => 1 },
        ],
        format => [{ raw => 1 }, 'raw'],
        'sensitive-properties' => {
            'user_password' => 1,
        },
        # hashes like 'sensitive-properties': a list makes pve-storage skip
        # the plugin's metadata, and the type drops out of the web UI's Add menu
        'advanced-properties' => {
            map { $_ => 1 } qw(bwlimit control_port debug log_file)
        },
        'hidden-properties' => {
            map { $_ => 1 } qw(
              server
              jdssc_general_lock_type jdssc_general_lock_path
              jdssc_general_lock_acquire_timeout jdssc_general_lock_hold_timeout
              jdssc_info_lock_type jdssc_info_lock_path
              jdssc_info_lock_acquire_timeout jdssc_info_lock_hold_timeout
              jdssc_rest_connect_timeout jdssc_rest_read_timeout
              jdssc_rest_request_send_cycle_attempts
              jdssc_rest_request_send_cycle_delay
              jdssc_rest_send_retry_on_decode_error_attempts
            )
        },
        meta => { 'display-name' => 'Open-E JovianDSS NFS' },
    };
}

sub properties {
    # All JovianDSS-specific properties (user_name, control_addresses, etc.)
    # are already registered globally by OpenEJovianDSSPlugin (iSCSI plugin).
    # Re-declaring them here causes a duplicate property error in
    # PVE::SectionConfig when both plugins are loaded together.
    return {};
}

sub options {
    return {
        server                                         => { fixed    => 1 },
        export                                         => { fixed    => 1 },
        path                                           => { fixed    => 1 },
        'content-dirs'                                 => { optional => 1 },
        nodes                                          => { optional => 1 },
        disable                                        => { optional => 1 },
        'prune-backups'                                => { optional => 1 },
        'max-protected-backups'                        => { optional => 1 },
        options                                        => { optional => 1 },
        content                                        => { optional => 1 },
        shared                                         => { optional => 1 },
        format                                         => { optional => 1 },
        mkdir                                          => { optional => 1 },
        'create-base-path'                             => { optional => 1 },
        'create-subdirs'                               => { optional => 1 },
        bwlimit                                        => { optional => 1 },
        preallocation                                  => { optional => 1 },
        user_name                                      => { },
        user_password                                  => { optional => 1 },
        control_addresses                              => { optional => 1 },
        control_port                                   => { optional => 1 },
        data_addresses                                 => { optional => 1 },
        jdssc_general_lock_type                        => { optional => 1 },
        jdssc_general_lock_path                        => { optional => 1 },
        jdssc_general_lock_acquire_timeout             => { optional => 1 },
        jdssc_general_lock_hold_timeout                => { optional => 1 },
        jdssc_info_lock_type                           => { optional => 1 },
        jdssc_info_lock_path                           => { optional => 1 },
        jdssc_info_lock_acquire_timeout                => { optional => 1 },
        jdssc_info_lock_hold_timeout                   => { optional => 1 },
        jdssc_rest_connect_timeout                     => { optional => 1 },
        jdssc_rest_read_timeout                        => { optional => 1 },
        jdssc_rest_request_send_cycle_attempts         => { optional => 1 },
        jdssc_rest_request_send_cycle_delay            => { optional => 1 },
        jdssc_rest_send_retry_on_decode_error_attempts => { optional => 1 },
        ssl_cert_verify                                => { optional => 1 },
        debug                                          => { optional => 1 },
        log_file                                       => { optional => 1 },
    };
}


# Editing this function should be done with care
# As it is used in other places to identify volume and snapshot location
# within file system
# Path should not create, delete, attach of detach any resources
# It returns expected path
# It does not check if actual object exists
sub path {
    my ( $class, $scfg, $volname, $storeid, $snapname ) = @_;
    # Thin entry point for PVE core: create the per-operation ctx once and
    # delegate. Internal callers must use _path() with the ctx of the volume's
    # own storage so the ctx is built exactly once and threaded down.
    my $path = _path( $class, new_ctx( $scfg, $storeid ), $volname, $snapname );
    # PVE core calls path() in list context and gates deletion on the owner
    # vmid (campaign finding C3-01): without the triple, qm destroy/unlink
    # silently leak disk files. Same contract mapping as the iSCSI plugin.
    my ( $vtype, undef, $vmid ) = $class->parse_volname($volname);
    return wantarray ? ( $path, $vmid, $vtype ) : $path;
}

sub _path {
    my ( $class, $ctx, $volname, $snapname ) = @_;
    my $scfg = $ctx->{scfg};
    OpenEJovianDSS::Common::debugmsg($ctx, 'debug', "Path start for volume ${volname} "
          . OpenEJovianDSS::Common::safe_var_print( "snapshot", $snapname )
          . "\n");

    my $pool = OpenEJovianDSS::NFSCommon::pool_name_get( $scfg );
    my $storage_path = OpenEJovianDSS::Common::get_path($ctx);

    my $path = undef;

    # There is no need to deactivate volume
    # Because of that we skip only volume deactivation
    if ((! defined($snapname)) || ($snapname eq '')) {
        # Volume path
        # it is simple as it represents same path structure as NFS
        $path = $class->filesystem_path( $scfg, $volname, $snapname );
        return OpenEJovianDSS::Common::safe_word($path, 'Volume path');
    } else {
        # Snapshot path
        #
        # Snapshot path is more complicated as each snapshot is a dedicated share
        #
        # Storage path/private/mounts/{vmid}/{volname}/{snapname}/{storage root path}

        my ( $vtype, $name, $vmid ) = $class->parse_volname($volname);

        my $mount_in_path = $class->volume_snapshot_mount_private_path( $scfg, $vtype,
                                $vmid, $name, $snapname);
        $path = "${storage_path}/${mount_in_path}";
        return OpenEJovianDSS::Common::safe_word($path, 'Snapshot path');
    }
}

sub volume_snapshot_mount_private_path {
    my ( $class, $scfg, $vtype, $vmid, $name, $snapname ) = @_;

    # every guest type lives under 'images', as in pve-storage's get_subdir
    $vtype = 'images' if guest_vtype_is($vtype);
    my $vtype_subdirs = $class->get_vtype_subdirs();

    die "unknown vtype '$vtype'\n" if !exists($vtype_subdirs->{$vtype});

    my $subdir = $scfg->{"content-dirs"}->{$vtype} // $vtype_subdirs->{$vtype};

    my $pmvs = OpenEJovianDSS::NFSCommon::nas_private_mounts_volname_snapname($vmid, $name, $snapname);

    my $path = "${pmvs}/${subdir}/${vmid}/${name}";

    return $path;
}

sub check_config {
    #TODO: review this code
    my ($class, $sectionId, $config, $create, $skipSchemaCheck) = @_;

    $config->{path} = "/mnt/pve/$sectionId" if $create && !$config->{path};

    return $class->SUPER::check_config(
        $sectionId, $config, $create, $skipSchemaCheck
    );
}

# Storage implementation

sub status {
    my ($class, $storeid, $scfg, $cache) = @_;
    my $ctx = new_ctx($scfg, $storeid);

    $cache->{mountdata} = PVE::ProcFSTools::parse_proc_mounts()
        if !$cache->{mountdata};

    my $path = $scfg->{path};
    my $server = OpenEJovianDSS::Common::get_data_address($ctx);
    my $export = $scfg->{export};

    return undef
      if !OpenEJovianDSS::NFSCommon::path_is_nfs($ctx, $path, $export, $server );

    return $class->SUPER::status($storeid, $scfg, $cache);
}

sub get_identity {
    my ($class, $scfg, $storeid) = @_;

    my $datname = OpenEJovianDSS::NFSCommon::dataset_name_get( $scfg );

    my $ctx = new_ctx($scfg, $storeid);

    my $pool = OpenEJovianDSS::NFSCommon::pool_name_get( $scfg );

    for my $attempt (1 .. 3) {
        my $stats = eval {
            joviandss_cmd( $ctx, [ "pool", $pool, "get" ], 10, 0 );
        };
        if ($@) {
            debugmsg( $ctx, 'warn', "Storage identity check failed (attempt ${attempt}): $@" );
            next;
        }

        my ( $pool_name, $pool_id, $total, $avail, $used ) = split( " ", $stats );
        unless ( defined($total) && defined($avail) && defined($used) ) {
            debugmsg( $ctx, 'warn', "Unexpected pool info output (attempt ${attempt}): ${stats}\n" );
            next;
        }
        return "${pool_name}-${pool_id}-${datname}";
    }

    die "Unable to get identity info for pool ${pool} share ${datname} after 3 attempts\n";
}

sub activate_storage {
    my ( $class, $storeid, $scfg, $cache ) = @_;
    my $ctx = new_ctx($scfg, $storeid);

    OpenEJovianDSS::Common::debugmsg( $ctx, "debug",
        "Activate NFS storage ${storeid}\n" );

    my $sharemntpath = OpenEJovianDSS::Common::get_path($ctx);
    my $data_address = OpenEJovianDSS::Common::get_data_address($ctx);
    my $sharepath = $scfg->{export};

    #my $timeout = 2;
    #if (!PVE::Tools::run_fork_with_timeout($timeout, sub { -d $path })) {
    #      die "unable to activate storage '$storeid' - "
    #          . "directory '$path' does not exist or is unreachable\n";
    #}
    unless ( -d $sharemntpath) {
        $class->config_aware_base_mkdir( $scfg, $sharemntpath );
        #TODO: remove this line
        #make_path $sharemntpath, { owner => 'root', group => 'root' };
    }

    if ( OpenEJovianDSS::NFSCommon::path_is_mnt( $ctx, $sharemntpath ) ) {
        if ( OpenEJovianDSS::NFSCommon::path_is_nfs( $ctx,
                $sharemntpath, $sharepath, $data_address ) ) {
            OpenEJovianDSS::Common::debugmsg( $ctx, "debug", "Storage ${storeid} share ${sharepath} already mounted at ${sharemntpath}" );
        } else {
            die "Unable to activate storage at path ${sharemntpath}, as other resource is mounted."
                . " Please unmount resources at path ${sharemntpath} or assign different 'path' in config.\n";
        }
    } else {
        OpenEJovianDSS::NFSCommon::mount( $ctx,
                    $data_address, $sharepath, $sharemntpath, $scfg->{options} );
    }

    $class->SUPER::activate_storage( $storeid, $scfg, $cache );
}

sub deactivate_storage {
    my ($class, $storeid, $scfg, $cache) = @_;
    my $ctx = new_ctx($scfg, $storeid);

    my $sharemntpath = $scfg->{path};
    my $data_address = OpenEJovianDSS::Common::get_data_address($ctx);
    my $sharepath = $scfg->{export};

    OpenEJovianDSS::Common::debugmsg($ctx, "debug",
        "Deactivate NFS storage ${storeid} at path ${sharemntpath}\n");

    if (OpenEJovianDSS::NFSCommon::path_is_mnt( $ctx, $sharemntpath )) {
        OpenEJovianDSS::NFSCommon::umount($ctx, $sharemntpath);

        OpenEJovianDSS::Common::debugmsg($ctx, "debug",
            "Deactivate NFS storage ${storeid} done.\n");
        return 1;
    }

    OpenEJovianDSS::Common::debugmsg($ctx, "debug",
        "Deactivate NFS storage ${storeid} at path ${sharemntpath} done nothing. "
        . "As path is not a mountpoint.\n");
    return 1;
}

sub check_connection {
    my ($class, $storeid, $scfg) = @_;
    my $ctx = new_ctx($scfg, $storeid);

    my $server = OpenEJovianDSS::Common::get_data_address($ctx);
    my $opts = $scfg->{options};

    $server = OpenEJovianDSS::Common::safe_word($server, 'Server address');
    my $cmd;

    my $is_v4 = defined($opts) && $opts =~ /vers=4.*/;
    if ($is_v4) {
        my $ip = PVE::JSONSchema::pve_verify_ip($server, 1);
        if (!defined($ip)) {
            $ip = PVE::Network::get_ip_from_hostname($server);
        }

        my $transport =
          PVE::JSONSchema::pve_verify_ipv4($ip, 1) ? 'tcp' : 'tcp6';

        $cmd = ['/usr/sbin/rpcinfo', '-T', $transport, $ip, 'nfs', '4'];
    } else {
        $cmd = ['/sbin/showmount', '--no-headers', '--exports', $server];
    }

    eval {
        run_command($cmd,
          timeout => 10, outfunc => sub { }, errfunc => sub { });
    };
    if (my $err = $@) {
        if ($is_v4) {
            my $port = 2049;
            $port = $1 if defined($opts) && $opts =~ /port=(\d+)/;

            return 0 if $port == 0;

            return PVE::Network::tcp_ping($server, $port, 2);
        }
        return 0;
    }

    return 1;
}


# Volume snapshot operations (ZFS snapshots via JovianDSS REST API)

sub volume_snapshot {
    my ( $class, $scfg, $storeid, $volname, $snap ) = @_;
    my $ctx = new_ctx($scfg, $storeid);

    my $pool = OpenEJovianDSS::NFSCommon::pool_name_get( $scfg );
    my $datname = OpenEJovianDSS::NFSCommon::dataset_name_get( $scfg );

    my ( $vtype, $name, $vmid ) = $class->parse_volname($volname);

    OpenEJovianDSS::Common::debugmsg( $ctx, 'debug',
        "Creating snapshot ${snap} for dataset ${datname}\n" );

    my $vol_path = _path($class, $ctx, $volname, undef);

    die "volume ${volname} not found at path ${vol_path}\n"
        unless -e $vol_path;

    my $sync_cmd = ['/usr/bin/sync', $vol_path];
    eval {
        run_command($sync_cmd,
          timeout => 10,
          outfunc => sub { },
          errfunc => sub { cmd_log_output($ctx, 'error', $sync_cmd, shift) });
    };

    # Use JovianDSS REST API to create ZFS snapshot on NAS volume (dataset)
    # REST API path: /pools/{pool}/nas-volumes/{dataset}/snapshots
    # Use -d flag because dataset name from export property is the exact dataset name on JovianDSS
    # Encode vmid into snapshot name so list/delete can filter per volume
    my $internal_snap = OpenEJovianDSS::NFSCommon::nas_sname($snap, $vmid);

    OpenEJovianDSS::Common::joviandss_cmd( $ctx,
        [ "pool", $pool, "nas_volume", "-d", $datname,
          "snapshots", "create", "--ignoreexists", $internal_snap ] );
}

sub volume_snapshot_info {
    my ( $class, $scfg, $storeid, $volname ) = @_;

    my $ctx = new_ctx($scfg, $storeid);
    my $datname = OpenEJovianDSS::NFSCommon::dataset_name_get( $scfg );

    my ( $vtype, $name, $vmid ) = $class->parse_volname($volname);

    return OpenEJovianDSS::NFSCommon::snapshots_info(
        $ctx, $datname, $name );
}

sub volume_snapshot_needs_fsfreeze {
    return 0;
}

sub volume_snapshot_rollback {
    my ( $class, $scfg, $storeid, $volname, $snapname ) = @_;
    my $ctx = new_ctx($scfg, $storeid);
    return _volume_snapshot_rollback_lock( $class, $ctx, $volname, $snapname );
}

sub _volume_snapshot_rollback_lock {
    my ( $class, $ctx, $volname, $snapname ) = @_;

    my ( undef, undef, $vmid ) = eval { $class->parse_volname($volname) };
    my $res;
    if ( defined $vmid ) {
        $res = OpenEJovianDSS::Lock::with_lock(
            $ctx, 'vm', $vmid, undef,
            sub { _volume_snapshot_rollback( $class, $ctx, $volname, $snapname ) },
        );
    } else {
        $res = OpenEJovianDSS::Lock::with_lock(
            $ctx, 'storage', undef, undef,
            sub { _volume_snapshot_rollback( $class, $ctx, $volname, $snapname ) },
        );
    }
    die $@ if $@;
    return $res;
}

sub _volume_snapshot_rollback {
    my ( $class, $ctx, $volname, $snapname ) = @_;

    my $scfg    = $ctx->{scfg};
    my $storeid = $ctx->{storeid};

    my $pool = OpenEJovianDSS::NFSCommon::pool_name_get( $scfg );
    my $datname = OpenEJovianDSS::NFSCommon::dataset_name_get( $scfg );
    my ( $vtype, $name, $vmid, undef, undef, undef, $format ) =
        $class->parse_volname($volname);

    OpenEJovianDSS::Common::debugmsg( $ctx, "debug",
        "Rolling back volume ${name} volname ${volname} to snapshot ${snapname}\n" );

    my $sharepath = OpenEJovianDSS::NFSCommon::snapshot_publish($ctx,
            $datname, $name, $snapname );

    OpenEJovianDSS::Common::debugmsg( $ctx, "debug",
        "Snapshot ${snapname} published as NFS share: '${sharepath}'\n" );

    # Activate snapshot and mount it
    my $snapmntpath;
    eval {
        $snapmntpath = OpenEJovianDSS::NFSCommon::snapshot_activate($ctx,
            $pool, $datname, $vmid, $name, $snapname, $sharepath );
    };
    my $err = $@;
    if ( $err ) {
        eval{
           OpenEJovianDSS::NFSCommon::snapshot_unpublish( $ctx,
               $datname, $name, $snapname );
        };
        my $errup = $@;
        if ($errup) {
            die "Fail to unpublish: ${errup} after failed activation ${err}\n";
        } else {
            die "Failed to activate: $err\n";
        }
    }

    OpenEJovianDSS::Common::debugmsg( $ctx, "debug",
        "Snapshot ${snapname} NFS share mounted at: '${snapmntpath}'\n" );

    # Here we have share active and mounted

    # Log top-level contents of mount point to diagnose structure mismatch
    eval {
        if ( defined($snapmntpath) && opendir( my $dh, $snapmntpath ) ) {
            my @entries = grep { $_ ne '.' && $_ ne '..' } readdir($dh);
            closedir($dh);
            OpenEJovianDSS::Common::debugmsg( $ctx, "debug",
                "Mount point '${snapmntpath}' top-level entries: ["
                . join( ", ", sort @entries ) . "]\n" );
        }
    };

    eval {
        # The paths are looked up inside this eval: if a lookup dies, the
        # cleanup below still unmounts and unpublishes the snapshot's clone.
        my $vol_path = _path($class, $ctx, $volname, undef);
        my $snap_path = _path($class, $ctx, $volname, $snapname);

        OpenEJovianDSS::Common::debugmsg( $ctx, "debug",
            "Rollback paths:\n"
            . "  volume (destination): '${vol_path}'\n"
            . "  snapshot (source):    '${snap_path}'\n"
            . "  snapshot exists: " . ( -e $snap_path ? "YES" : "NO" ) . "\n"
            . "  format: " . ( defined($format) ? $format : "raw" ) . "\n" );

        # Step 2: Physically copy VM/container file from activated snapshot

        unless ( -e $snap_path ) {
            my $diag = "Expected path '${snap_path}' not found.\n\n";

            # --- /proc/mounts: all entries under private/mounts ----------
            my $storage_path = OpenEJovianDSS::Common::get_path($ctx);
            my $private_base = "${storage_path}/private/mounts";
            $diag .= "=== /proc/mounts entries under '${private_base}' ===\n";
            eval {
                open( my $fh, '<', '/proc/mounts' )
                    or die "cannot open /proc/mounts: $!\n";
                my $found_any = 0;
                while ( my $line = <$fh> ) {
                    if ( index( $line, $private_base ) >= 0 ) {
                        $diag .= "  ${line}";
                        $found_any = 1;
                    }
                }
                close($fh);
                $diag .= "  (none)\n" unless $found_any;
            };
            $diag .= "  (error reading /proc/mounts: $@)\n" if $@;
            $diag .= "\n";

            # --- helper: list one directory's contents -------------------
            my $list_dir = sub {
                my ($dir) = @_;
                my $out = '';
                if ( -d $dir ) {
                    eval {
                        if ( opendir( my $dh, $dir ) ) {
                            my @entries = sort grep { $_ ne '.' && $_ ne '..' }
                                          readdir($dh);
                            closedir($dh);
                            if (@entries) {
                                for my $e (@entries) {
                                    my $full = "${dir}/${e}";
                                    my $tag  = -l $full ? 'link'
                                             : -d $full ? 'dir '
                                             : -f $full ? 'file'
                                             :            '?   ';
                                    my $size = -f $full
                                        ? sprintf( ' (%d bytes)',
                                                   (stat($full))[7] )
                                        : '';
                                    $out .= "    [${tag}] ${e}${size}\n";
                                }
                            } else {
                                $out .= "    (empty)\n";
                            }
                        } else {
                            $out .= "    (opendir failed: $!)\n";
                        }
                    };
                    $out .= "    (error: $@)\n" if $@;
                } else {
                    $out .= "    (directory does not exist)\n";
                }
                return $out;
            };

            # --- walk the expected path one level at a time --------------
            $vtype = 'images' if guest_vtype_is($vtype);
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
            for my $lvl (@levels) {
                my ( $dir, $label ) = @$lvl;
                my $exists = -d $dir ? 'EXISTS' : 'MISSING';
                $diag .= "=== ${label}: '${dir}' [${exists}] ===\n";
                $diag .= $list_dir->($dir);
                $diag .= "\n";
            }
            $diag .= "=== expected file: '${snap_path}' ["
                     . ( -e $snap_path ? 'EXISTS' : 'MISSING' )
                     . "] ===\n";

            OpenEJovianDSS::Common::debugmsg( $ctx, "debug",
                "Snapshot volume not found - diagnostic report:\n${diag}" );

            die "Unable to identify volume ${volname} data within "
                . "snapshot ${snapname}\n";
        }

        OpenEJovianDSS::Common::debugmsg( $ctx, "debug",
            "Copying ${snap_path} to ${vol_path}\n" );

        my $start = time();
        print("\nStart volume rollback ${volname}\n");

        my $copy_cmd;
        if ( !defined($format) || $format eq 'raw' ) {
            # Raw image: block-level sparse copy
            $copy_cmd = [
                'systemd-run', '--scope', '-p', 'IOWeight=10',
                'dd', "if=${snap_path}", "of=${vol_path}",
                'bs=1M', 'conv=sparse', 'status=progress',
            ];
        } else {
            # Structured format (qcow2, vmdk): use qemu-img to preserve
            # internal metadata
            $copy_cmd = [
                'qemu-img', 'convert', '-p',
                '-f', $format, '-O', $format,
                $snap_path, $vol_path,
            ];
        }
        PVE::Tools::run_command( $copy_cmd,
            errmsg => "rollback copy failed" );
        my $end = time();
        my $passed = $end - $start;
        print("\nVolume rollback ${volname} took ${passed} seconds\n");

        OpenEJovianDSS::Common::debugmsg( $ctx, "debug",
            "File copy completed successfully, took : ${passed} seconds" );
    };
    my $copy_err = $@;

    eval {
        OpenEJovianDSS::NFSCommon::snapshot_deactivate( $ctx,
                $datname, $vmid, $name, $snapname );
    };
    my $deactivate_err = $@;

    if ($deactivate_err) {
        if ($copy_err) {
            die "Failed to umount volume ${volname} snapshot ${snapname} from ${snapmntpath} err: ${deactivate_err} "
                . "After failed volume rollback: ${copy_err}. "
                . "Please conduct manual unmounting of folder ${snapmntpath} "
                . "Please conduct manual share ${sharepath} removal on the side JovianDSS storage.\n";
        } else {
            die "Failed to umount volume ${volname} snapshot ${snapname} from ${snapmntpath} "
                . "Please conduct manual unmounting of folder ${snapmntpath}. "
                . "Please conduct manual share ${sharepath} removal on the side JovianDSS storage.\n";
        }
    }
    eval{
       OpenEJovianDSS::NFSCommon::snapshot_unpublish( $ctx,
           $datname, $name, $snapname );
    };
    my $errup = $@;
    if ($errup) {
        if ($copy_err) {
            die "Failed to remove share ${sharepath} representing volume ${volname} snapshot ${snapname}: ${errup}, "
                . "after failed restore operation: ${copy_err}. "
                . "Please conduct manual share ${sharepath} removal on the side JovianDSS storage.\n";
        } else {
            die "Failed to remove share ${sharepath} representing volume ${volname} snapshot ${snapname}: ${errup}. "
                . "Please conduct manual share ${sharepath} removal on the side JovianDSS storage.\n";
        }
    }

    if ($copy_err) {
        die "Volume rollback Failed: ${copy_err}.\n";
    }
    OpenEJovianDSS::Common::debugmsg( $ctx, "debug",
        "Rollback of volume ${volname} to snapshot ${snapname} done\n" );
}

sub volume_rollback_is_possible {
    my ( $class, $scfg, $storeid, $volname, $snap, $blockers ) = @_;
    my $ctx = new_ctx($scfg, $storeid);

    my $pool = OpenEJovianDSS::NFSCommon::pool_name_get( $scfg );
    my $datname = OpenEJovianDSS::NFSCommon::dataset_name_get( $scfg );
    my ( $vtype, $name, $vmid ) = $class->parse_volname($volname);

    my $managed_by_ha =
        OpenEJovianDSS::Common::ha_state_is_defined($ctx, $vmid);
    if ($managed_by_ha) {
        my $hastate = OpenEJovianDSS::Common::ha_state_get($ctx, $vmid);
        if ($hastate ne 'ignored') {
            my $resource_type =
                OpenEJovianDSS::Common::ha_type_get($ctx, $vmid);
            die "Rollback blocked: ${resource_type}:${vmid} is controlled"
                . " by High Availability (state: ${hastate}).\n"
                . "Rollback requires temporary manual control to prevent"
                . " HA from restarting or moving the resource.\n"
                . "Disable HA management before retrying:\n"
                . "Web UI: Datacenter -> HA -> Resources ->"
                . " set state to ignored\n"
                . "CLI: ha-manager set ${resource_type}:${vmid}"
                . " --state ignored\n";
        }
    }

    # Check if snapshot exists via REST API
    # TODO: have to be rewrittent to better handle many snapshots
    my $found = 0;
    eval {
        my $snapshots = OpenEJovianDSS::NFSCommon::snapshots_info(
            $ctx, $datname, $name );

        if ( exists $snapshots->{$snap} ) {
            $found = 1;
        } else {
            OpenEJovianDSS::Common::debugmsg( $ctx, "debug",
                "Snapshot ${snap} not found for dataset ${datname}\n" );
            $found = 0;
        }
    };
    if ( $@ ) {
        OpenEJovianDSS::Common::debugmsg( $ctx, "debug",
            "Failed to check snapshot existence: $@\n" );
        return 0;
    }

    # For NFS file-based storage, rollback is a copy operation
    # We use clone-based approach, so no blockers for child snapshots
    # The parent class handles basic blocker checks (e.g., running VM)

    # TODO: consider checking free space
    return $found;
}

sub activate_volume {
    my ( $class, $storeid, $scfg, $volname, $snapname, $cache ) = @_;
    my $ctx = new_ctx($scfg, $storeid);
    return _activate_volume_lock( $class, $ctx, $volname, $snapname, $cache );
}

sub _activate_volume_lock {
    my ( $class, $ctx, $volname, $snapname, $cache ) = @_;
    my $scfg    = $ctx->{scfg};
    my $storeid = $ctx->{storeid};

    my ( undef, undef, $vmid ) = eval { $class->parse_volname($volname) };
    my $res;
    if ( defined $vmid ) {
        $res = OpenEJovianDSS::Lock::with_lock(
            $ctx, 'vm', $vmid, undef,
            sub { _activate_volume( $class, $ctx, $volname, $snapname, $cache ) },
        );
    } else {
        $res = OpenEJovianDSS::Lock::with_lock(
            $ctx, 'storage', undef, undef,
            sub { _activate_volume( $class, $ctx, $volname, $snapname, $cache ) },
        );
    }
    die $@ if $@;
    return $res;
}

sub _activate_volume {
    my ( $class, $ctx, $volname, $snapname, $cache ) = @_;
    my $scfg    = $ctx->{scfg};
    my $storeid = $ctx->{storeid};

    OpenEJovianDSS::Common::debugmsg( $ctx, "debug",
        "Activate volume ${volname}"
        . ( $snapname ? " snapshot ${snapname}" : "" ) . "\n" );

    my $path = OpenEJovianDSS::Common::get_path($ctx);
    my $server = OpenEJovianDSS::Common::get_data_address($ctx);
    my $export = $scfg->{export};

    my $pool = OpenEJovianDSS::NFSCommon::pool_name_get( $scfg );
    my $datname = OpenEJovianDSS::NFSCommon::dataset_name_get( $scfg );

    my ( $vtype, $name, $vmid ) = $class->parse_volname($volname);

    unless ( OpenEJovianDSS::NFSCommon::path_is_nfs( $ctx, $path, $export, $server ) ) {
        die "Storage '${storeid}' is not mounted. "
            . "NFS share ${server}:${export} not mounted at ${path}\n";
    }

    OpenEJovianDSS::Common::debugmsg( $ctx, "debug",
        "Volume ${volname} activated (storage is mounted)\n" );
    # There is no need to activate volume
    # Because of that we skip only volume deactivation
    if (! defined($snapname) ) {
        return 1;
    }
    if ($snapname eq '') {
        return 1;
    }

    my $sharepath = OpenEJovianDSS::NFSCommon::snapshot_publish( $ctx,
                        $datname, $name, $snapname );
    eval {
        OpenEJovianDSS::NFSCommon::snapshot_activate( $ctx,
            $pool, $datname, $vmid, $name, $snapname, $sharepath );
    };

    my $err = $@;

    if ( $err ) {
        warn "NAS volume activation failed: $err";
        eval {
            OpenEJovianDSS::NFSCommon::snapshot_unpublish( $ctx,
                $datname, $name, $snapname );
        };
        my $errdeactivate = $@;

        if ( $errdeactivate ) {
            die "Failed to attach ${volname} snapshot ${snapname} error: ${err}\n"
                . "Recovery failed: ${errdeactivate}\n"
                . "Remove share ${sharepath} manually\n";
        }
        die "Failed to publish ${volname} snapshot ${snapname} error: ${err}\n";
    }
    return 1;
}

sub deactivate_volume {
    my ( $class, $storeid, $scfg, $volname, $snapname, $cache ) = @_;
    my $ctx = new_ctx($scfg, $storeid);
    return _deactivate_volume_lock( $class, $ctx, $volname, $snapname, $cache );
}

sub _deactivate_volume_lock {
    my ( $class, $ctx, $volname, $snapname, $cache ) = @_;
    my $scfg    = $ctx->{scfg};
    my $storeid = $ctx->{storeid};

    my ( undef, undef, $vmid ) = eval { $class->parse_volname($volname) };
    my $res;
    if ( defined $vmid ) {
        $res = OpenEJovianDSS::Lock::with_lock(
            $ctx, 'vm', $vmid, undef,
            sub { _deactivate_volume( $class, $ctx, $volname, $snapname, $cache ) },
        );
    } else {
        $res = OpenEJovianDSS::Lock::with_lock(
            $ctx, 'storage', undef, undef,
            sub { _deactivate_volume( $class, $ctx, $volname, $snapname, $cache ) },
        );
    }
    die $@ if $@;
    return $res;
}

sub _deactivate_volume {
    my ( $class, $ctx, $volname, $snapname, $cache ) = @_;
    my $scfg    = $ctx->{scfg};
    my $storeid = $ctx->{storeid};

    OpenEJovianDSS::Common::debugmsg( $ctx, "debug",
        "Deactivate volume ${volname}"
        . ( $snapname ? " snapshot ${snapname}" : "" ) . "\n" );

    my $pool = OpenEJovianDSS::NFSCommon::pool_name_get( $scfg );
    my $datname = OpenEJovianDSS::NFSCommon::dataset_name_get( $scfg );
    my $path = $scfg->{path};
    my ( $vtype, $name, $vmid ) = $class->parse_volname($volname);

    if ( defined($snapname) ) {
        if ($snapname ne '') {
            OpenEJovianDSS::NFSCommon::snapshot_deactivate_unpublish( $ctx, $datname, $vmid, $name, $snapname );
            return 1;
        }
        OpenEJovianDSS::Common::debugmsg( $ctx, "debug",
            "Proceed to volume ${volname} deactivation as snapname is empty");
    }
    my $vol_path = _path($class, $ctx, $volname, undef);

    my $sync_cmd = ['/usr/bin/sync', $vol_path];
    eval {
        run_command($sync_cmd,
          timeout => 10,
          outfunc => sub { },
          errfunc => sub { cmd_log_output($ctx, 'error', $sync_cmd, shift) });
    };
    OpenEJovianDSS::NFSCommon::all_snapshots_deactivate_unpublish(
        $ctx, $datname, $vmid, $name );

    return 1;
}

sub volume_snapshot_delete {
    my ( $class, $scfg, $storeid, $volname, $snapname, $running ) = @_;
    my $ctx = new_ctx($scfg, $storeid);
    return _volume_snapshot_delete_lock( $class, $ctx, $volname, $snapname, $running );
}

sub _volume_snapshot_delete_lock {
    my ( $class, $ctx, $volname, $snapname, $running ) = @_;

    my ( undef, undef, $vmid ) = eval { $class->parse_volname($volname) };
    my $res;
    if ( defined $vmid ) {
        $res = OpenEJovianDSS::Lock::with_lock(
            $ctx, 'vm', $vmid, undef,
            sub { _volume_snapshot_delete( $class, $ctx, $volname, $snapname, $running ) },
        );
    } else {
        $res = OpenEJovianDSS::Lock::with_lock(
            $ctx, 'storage', undef, undef,
            sub { _volume_snapshot_delete( $class, $ctx, $volname, $snapname, $running ) },
        );
    }
    die $@ if $@;
    return $res;
}

sub _volume_snapshot_delete {
    my ( $class, $ctx, $volname, $snapname, $running ) = @_;

    my $scfg    = $ctx->{scfg};
    my $storeid = $ctx->{storeid};

    my $pool = OpenEJovianDSS::NFSCommon::pool_name_get( $scfg );
    my $datname = OpenEJovianDSS::NFSCommon::dataset_name_get( $scfg );
    my ( $vtype, $name, $vmid ) = $class->parse_volname($volname);

    OpenEJovianDSS::Common::debugmsg( $ctx, 'debug',
        "Deleting snapshot ${snapname} of volume ${volname} from dataset ${datname}\n" );

    OpenEJovianDSS::NFSCommon::snapshot_deactivate_unpublish( $ctx, $datname, $vmid, $name, $snapname );

    # REST API path: /pools/{pool}/nas-volumes/{dataset}/snapshots/{snapshot}
    my $internal_snap = OpenEJovianDSS::NFSCommon::nas_sname($snapname, $vmid);
    OpenEJovianDSS::Common::joviandss_cmd( $ctx,
        [ "pool", $pool, "nas_volume", "-d", $datname,
          "snapshot", $internal_snap, "delete" ] );

    OpenEJovianDSS::Common::debugmsg( $ctx, 'debug',
        "Deleting snapshot ${snapname} of volume ${volname} from dataset ${datname} done.\n" );
}

# TODO: delete this code
#
#sub volume_snapshot_list {
#    my ( $class, $scfg, $storeid, $volname ) = @_;
#
#    my $pool = $class->get_pool_name( $scfg );
#    my $dataset = $class->get_dataset_name( $scfg );
#
#    # REST API path: /pools/{pool}/nas-volumes/{dataset}/snapshots
#    my $jdssc = OpenEJovianDSS::Common::joviandss_cmd( $scfg, $storeid,
#        [ "pool", $pool, "nas_volume", "-d", $dataset, "snapshots", "list" ] );
#
#    #TODO: should provide list of proxmox volume snapshots
#    #not all snapshots at once
#
#    my $res = [];
#    foreach ( split( /\n/, $jdssc ) ) {
#        my ( $sname ) = split;
#        push @$res, { 'name' => "$sname" };
#    }
#
#    return $res;
#}

# Inherit remaining functionality from parent class

sub get_volume_attribute {
    return PVE::Storage::DirPlugin::get_volume_attribute(@_);
}

sub update_volume_attribute {
    return PVE::Storage::DirPlugin::update_volume_attribute(@_);
}

sub get_import_metadata {
    return PVE::Storage::DirPlugin::get_import_metadata(@_);
}

sub volume_has_feature {
    my ($class, $scfg, $feature, $storeid,
        $volname, $snapname, $running, $opts) = @_;

    my $features = {
        snapshot => {
            current => 1,
            snap    => 0,
        },
        clone => {
            current => 0,
            snap    => 0,
        },
        template => {
            current => 0,
        },
        copy => {
            current => 1,
            snap    => 1,
        },
    };

    my ($vtype, $name, $vmid, $basename, $basevmid, $isBase, $format) =
        $class->parse_volname($volname);

    my $key = undef;
    if ($snapname) {
        $key = 'snap';
    } else {
        $key = $isBase ? 'base' : 'current';
    }

    return 1 if $features->{$feature}->{$key};
    return undef;
}

# Hooks for password management

sub on_add_hook {
    my ($class, $storeid, $scfg, %sensitive) = @_;
    my $ctx = new_ctx($scfg, $storeid);

    if (OpenEJovianDSS::Common::get_create_base_path($ctx)) {
        my $path = OpenEJovianDSS::Common::get_path($ctx);
        if (! -d $path) {
            File::Path::make_path($path,
              { owner => 'root', group => 'root' });
            chmod 0755, $path;
        }
    }
    if (exists($sensitive{user_password})) {
        if (defined($sensitive{user_password})) {
            OpenEJovianDSS::Common::password_file_set_password(
                $class->type(), $storeid, $sensitive{user_password});
        }
    }
    OpenEJovianDSS::Common::password_file_require_user_password(
        $ctx, $storeid);
}

sub on_delete_hook {
    my ($class, $storeid, $scfg) = @_;
    OpenEJovianDSS::Common::password_file_delete( $class->type(), $storeid );
}

sub on_update_hook {
    my ($class, $storeid, $opts_update, %opts_sensitive) = @_;

    my $storage_type = $class->type();

    # Check update
    foreach my $opt ( keys %{ $opts_update } ) {
        if ($opt eq 'user_password') {
            if ( defined( $opts_update->{'user_password'}) ) {
                OpenEJovianDSS::Common::password_file_set_password(
                    $storage_type, $storeid,
                    $opts_update->{'user_password'} );
            }
        }
    }
    # Check sensitive
    foreach my $opt ( keys %opts_sensitive ) {
        if ($opt eq 'user_password') {
            if ( defined( $opts_sensitive{'user_password'}) ) {
                OpenEJovianDSS::Common::password_file_set_password(
                    $storage_type, $storeid,
                    $opts_sensitive{'user_password'} );
            } else {
                # dies: user_password can be changed but never cleared
                OpenEJovianDSS::Common::password_file_delete_user_password();
            }
        }
    }

    return undef;
}

sub _storage_property_update_check {
    my($class, $ctx, $prop_update, $prop_delete, $prop_sensitive) = @_;
    return;
}

sub _storage_property_update_apply {
    my($class, $ctx, $prop_update, $prop_delete, $prop_sensitive) = @_;
    return;
}

sub _storage_property_sensitive_check {
    my($class, $ctx, $prop_update, $prop_delete, $prop_sensitive) = @_;

    foreach my $opt ( keys %{ $prop_sensitive } ) {
        if ($opt eq 'user_password') {
            if ( ! defined( $prop_sensitive->{'user_password'}) ) {
                die "user_password is required and should not be removed\n";
            }
        }
    }
}

sub _storage_property_sensitive_apply {
    my($class, $ctx, $prop_update, $prop_delete, $prop_sensitive) = @_;

    foreach my $opt ( keys %{ $prop_sensitive } ) {
        if ($opt eq 'user_password') {
            if ( defined( $prop_sensitive->{'user_password'}) ) {
                OpenEJovianDSS::Common::password_file_set_password(
                    $class->type(), $ctx->{storeid},
                    $prop_sensitive->{'user_password'} );
            } else {
                die "user_password is required and should not be removed\n";
            }
        }
    }
}

sub _storage_property_delete_check {
    my($class, $ctx, $prop_update, $prop_delete, $prop_sensitive) = @_;

    foreach my $opt (@{ $prop_delete} ) {
        # REST API credentials check
        if ($opt =~ /^user_(\w+)/) {
            die "Both user_name and user_password is required and should not be removed\n";
        }
    }
}

sub _storage_property_delete_apply {
    my($class, $ctx, $prop_update, $prop_delete, $prop_sensitive) = @_;
    return;
}

sub on_update_hook_full {
    my ($class, $storeid, $scfg, $opts_update, $opts_delete, $opts_sensitive) = @_;

    $opts_delete //= [];
    # Check that same property is not updated/added and removed
    # in one request
    foreach my $opt ( @{ $opts_delete } ) {
        if ( exists( $opts_update->{$opt} ) ) {
            die "property '${opt}' is both updated and deleted\n";
        }

        if ( exists( $opts_sensitive->{$opt} ) ) {
            # If sensitive property to be deleted it will be present in sensitive
            # as undefined
            if ( defined($opts_sensitive->{$opt} ) ) {
                die "property '${opt}' is both updated and deleted\n";
            }
        }
    }

    my $scfg_updated = { %{$scfg} };

    # Update config state
    foreach my $opt ( keys %{ $opts_update } ) {
        $scfg_updated->{$opt} = $opts_update->{$opt};
    }
    foreach my $opt (@{ $opts_delete }) {
        delete $scfg_updated->{$opt};
    }

    my $ctx = new_ctx( $scfg_updated, $storeid );

    $class->_storage_property_sensitive_check($ctx,
        $opts_update, $opts_delete, $opts_sensitive);
    $class->_storage_property_update_check( $ctx,
        $opts_update, $opts_delete, $opts_sensitive);
    $class->_storage_property_delete_check( $ctx,
        $opts_update, $opts_delete, $opts_sensitive);

    $class->_storage_property_sensitive_apply( $ctx,
        $opts_update, $opts_delete, $opts_sensitive);
    $class->_storage_property_update_apply( $ctx,
        $opts_update, $opts_delete, $opts_sensitive);
    $class->_storage_property_delete_apply( $ctx,
        $opts_update, $opts_delete, $opts_sensitive);

    OpenEJovianDSS::Common::debugmsg( $ctx, "debug", "Update storage ${storeid} done" );
    return undef;
}

sub volume_qemu_snapshot_method {
    my ($class, $storeid, $scfg, $volname) = @_;
    return 'storage';
}

sub volume_resize {
    my ( $class, $scfg, $storeid, $volname, $size, $running, $snapname ) = @_;

    if ( defined( $snapname ) ) {
        die "resizing a snapshot is not supported for joviandss-nfs plugin\n";
    };

    return $class->SUPER::volume_resize( $scfg, $storeid, $volname, $size, $running );
}

sub alloc_image {
    my ( $class, $storeid, $scfg, $vmid, $fmt, $name, $size ) = @_;

    # Same guard as the iSCSI plugin (Issue 8): PVE does not enforce the
    # storage's format list at allocation time, so raw-only must be refused
    # here - SUPER::alloc_image would otherwise create a real qcow2/vmdk
    # file on the share.
    if ( defined($fmt) && $fmt ne 'raw' ) {
        die "unsupported format '${fmt}' - "
          . "storage '${storeid}' only supports raw\n";
    }

    my $ctx = new_ctx($scfg, $storeid);
    return _alloc_image_lock( $class, $ctx, $vmid, $fmt, $name, $size );
}

sub _alloc_image_lock {
    my ( $class, $ctx, $vmid, $fmt, $name, $size ) = @_;

    my $res = OpenEJovianDSS::Lock::with_lock(
        $ctx, 'vm', $vmid, undef,
        sub { _alloc_image( $class, $ctx, $vmid, $fmt, $name, $size ) },
    );
    die $@ if $@;
    return $res;
}

sub _alloc_image {
    my ( $class, $ctx, $vmid, $fmt, $name, $size ) = @_;
    my $scfg    = $ctx->{scfg};
    my $storeid = $ctx->{storeid};
    return $class->SUPER::alloc_image( $storeid, $scfg, $vmid, $fmt, $name, $size );
}

sub free_image {
    my ( $class, $storeid, $scfg, $volname, $isBase, $_format ) = @_;
    my $ctx = new_ctx($scfg, $storeid);
    return _free_image_lock( $class, $ctx, $volname, $isBase, $_format );
}

sub _free_image_lock {
    my ( $class, $ctx, $volname, $isBase, $_format ) = @_;

    my ( undef, undef, $vmid ) = eval { $class->parse_volname($volname) };
    my $res;
    if ( defined $vmid ) {
        $res = OpenEJovianDSS::Lock::with_lock(
            $ctx, 'vm', $vmid, undef,
            sub { _free_image( $class, $ctx, $volname, $isBase, $_format ) },
        );
    } else {
        $res = OpenEJovianDSS::Lock::with_lock(
            $ctx, 'storage', undef, undef,
            sub { _free_image( $class, $ctx, $volname, $isBase, $_format ) },
        );
    }
    die $@ if $@;
    return $res;
}

sub _free_image {
    my ( $class, $ctx, $volname, $isBase, $_format ) = @_;
    my $scfg    = $ctx->{scfg};
    my $storeid = $ctx->{storeid};
    return $class->SUPER::free_image( $storeid, $scfg, $volname, $isBase, $_format );
}

sub clone_image {
    my ( $class, $scfg, $storeid, $volname, $vmid, $snap ) = @_;
    my $ctx = new_ctx($scfg, $storeid);
    return _clone_image_lock( $class, $ctx, $volname, $vmid, $snap );
}

sub _clone_image_lock {
    my ( $class, $ctx, $volname, $vmid, $snap ) = @_;

    my ( undef, undef, $src_vmid ) = eval { $class->parse_volname($volname) };

    my $code = sub {
        _clone_image( $class, $ctx, $volname, $vmid, $snap )
    };

    my $res;
    if ( !defined($src_vmid) || $src_vmid == $vmid ) {
        # Source vmid unknown or same as destination: single lock is sufficient.
        $res = OpenEJovianDSS::Lock::with_lock(
            $ctx, 'vm', $vmid, undef, $code,
        );
    } elsif ( $src_vmid < $vmid ) {
        # Acquire lower vmid first to prevent deadlock.
        $res = OpenEJovianDSS::Lock::with_lock(
            $ctx, 'vm', $src_vmid, undef,
            sub {
                my $r = OpenEJovianDSS::Lock::with_lock(
                    $ctx, 'vm', $vmid, undef, $code,
                );
                die $@ if $@;
                return $r;
            },
        );
    } else {
        # Acquire lower vmid first (vmid is lower here).
        $res = OpenEJovianDSS::Lock::with_lock(
            $ctx, 'vm', $vmid, undef,
            sub {
                my $r = OpenEJovianDSS::Lock::with_lock(
                    $ctx, 'vm', $src_vmid, undef, $code,
                );
                die $@ if $@;
                return $r;
            },
        );
    }
    die $@ if $@;
    return $res;
}

sub _clone_image {
    my ( $class, $ctx, $volname, $vmid, $snap ) = @_;
    my $scfg    = $ctx->{scfg};
    my $storeid = $ctx->{storeid};
    return $class->SUPER::clone_image( $scfg, $storeid, $volname, $vmid, $snap );
}

# cluster_lock_storage — strict no-op pass-through.
# Per-VM locking is handled inside each plugin method (_activate_volume_lock,
# _deactivate_volume_lock) via OpenEJovianDSS::Lock. If this function also
# acquired a lock and the plugin method it calls also tried to acquire the same
# lock, the inner mkdir would block forever (deadlock).
sub cluster_lock_storage {
    my ($class, $storeid, $shared, $timeout, $func, @param) = @_;
    return $func->(@param);
}

1;
