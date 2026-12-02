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

package PVE::Storage::Custom::OpenEJovianDSSPlugin;

use strict;
use warnings;

use Data::Dumper;

#use Encode   qw(decode encode);
#use Storable qw(lock_store lock_retrieve);

use File::Path qw(make_path);

#use File::Temp qw(tempfile);
use File::Basename;

use Time::HiRes qw(gettimeofday);

use PVE::Tools qw(run_command);
use PVE::Tools qw($IPV4RE);
use PVE::Tools qw($IPV6RE);

#use PVE::INotify;
#TODO: comment/uncomment to enable criticue operation
use PVE::Storage;
use PVE::Storage::Plugin;

#use PVE::SafeSyslog;

use OpenEJovianDSS::Common qw(:all);
use OpenEJovianDSS::Lock;
use base                   qw(PVE::Storage::Plugin);

use constant COMPRESSOR_RE => 'gz|lzo|zst';

use constant BLOCKDEV => '/usr/sbin/blockdev';

my $PLUGIN_VERSION = '1.1.1-pre1-0';

#    Open-E JovianDSS Proxmox plugin
#
#    0.9.8-5 - 2024.09.30
#               Add rollback to the latest volume snapshot
#               Introduce share option that substitutes proxmox code modification
#               Fix migration failure
#               Extend REST API error handling
#               Fix volume provisioning bug
#               Fix Pool selection bug
#               Prevent possible iscsi target name collision
#
#    0.9.9.0 - 2024.11.15
#               Add NFS base context volume
#               Fix volume resize problem
#               Fix incorrect volume allocation size
#               Fix volume migration problem
#
#    0.9.9.1 - 2024.12.13
#               Provide dynamic target name prefix generation
#               Enforce VIP addresses for iscsi targets
#               Fix volume resize for running machine
#
#    0.9.9.2 - 2024.12.17
#               Add logging to jdssc debug file
#               Fix data corruption during migration
#
#    0.9.10-8 - 2025.04.02
#               Make plugin configurable solely by from storage.cfg
#               Provide code style improvement
#
#    0.10.0-0 - 2025.06.17
#               Storing information about activated volumes and snapshots
#               localy
#               Support proxmox API v11
#               Major code rework
#
#    0.10.2-0 - 2025.08.08
#               Fix sparce lun numbering for iscsi
#
#    0.10.3-0 - 2025.08.12
#               Fix misleading "multiple records" error during VM snapshot creation
#               Fix deletion of non-existing volumes
#               Improve error message formatting for LUN record conflicts
#
#    0.10.4-0 - 2025.08.13
#               Add sensitive-properties support for user_password
#               Update API version to 12 for Proxmox VE 9.x support
#
#    0.10.5-0 - 2025.08.14
#               Enable thin provisioning by default
#               Improve iSCSI session management and error handling
#               Add comprehensive thin/thick provisioning test scenarios
#               Update documentation with Proxmox backup limitations
#               Fix redundant iSCSI login attempts and error messages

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
    return OpenEJovianDSS::Common::PLUGIN_TYPE_JOVIANDSS;
}

sub plugindata {
    return {
        content => [
            {
                images     => 1,
                rootdir    => 1,
                none       => 1,
                'vm-vol'   => 1,
                'vm-state' => 1,
                'ct-vol'   => 1,
            },
            { images => 1, rootdir => 1 }
        ],
        format => [ { raw => 1, subvol => 0 }, 'raw' ],
        'sensitive-properties' => {
            'user_password'      => 1,
            'chap_user_password' => 1,
        },
        # hashes like 'sensitive-properties': a list makes pve-storage skip
        # the plugin's metadata, and the type drops out of the web UI's Add menu
        'advanced-properties' => {
            map { $_ => 1 } qw(
              block_size cluster_prefix content-dirs control_port data_copy_bs
              data_port debug log_file luns_per_target
            )
        },
        'hidden-properties' => {
            map { $_ => 1 } qw(
              config create-subdirs delete_timeout jdssc_timeout
              jdssc_general_lock_type jdssc_general_lock_path
              jdssc_general_lock_acquire_timeout jdssc_general_lock_hold_timeout
              jdssc_info_lock_type jdssc_info_lock_path
              jdssc_info_lock_acquire_timeout jdssc_info_lock_hold_timeout
              multipath_lock_type multipath_lock_path
              multipath_lock_acquire_timeout multipath_lock_hold_timeout
              jdssc_rest_connect_timeout jdssc_rest_read_timeout
              jdssc_rest_request_send_cycle_attempts
              jdssc_rest_request_send_cycle_delay
              jdssc_rest_send_retry_on_decode_error_attempts
            )
        },
        meta => { 'display-name' => 'Open-E JovianDSS iSCSI' },
    };
}

sub properties {
    return {
        pool_name => {
            title       => "Pool",
            description => "JovianDSS Pool name",
            type        => 'string',
            default     => OpenEJovianDSS::Common::get_default_pool(),
        },
        config => {
            title       => "jdssc Config File",
            description => "JovianDSS config address",
            type        => 'string',
        },
        multipath => {
            title       => "Multipath",
            description => "Enable multipath support",
            type        => 'boolean',
            default     => OpenEJovianDSS::Common::get_default_multipath(),
        },
        user_name => {
            title       => "REST User",
            description => "User name that will be used in REST communication",
            type        => 'string',
            default     => OpenEJovianDSS::Common::get_default_user_name(),
        },
        user_password => {
            title       => "REST Password",
            description =>
              "User password that will be used in REST communication",
            type => 'string',
        },
        target_prefix => {
            title       => "Target Prefix",
            description => "Prefix of iSCSI target 'iqn.2025-04.iscsi:'",
            type        => 'string',
            default     => OpenEJovianDSS::Common::get_default_target_prefix(),
        },
        luns_per_target => {
            title       => "LUNs per Target",
            description =>
              'Maximum number of luns assigned to single iSCSI target',
            type    => 'integer',
            minimum => 1,
            default => OpenEJovianDSS::Common::get_default_luns_per_target(),
        },
        jdssc_timeout => {
            title       => "jdssc Timeout",
            description =>
              'Default execution timeout in seconds for jdssc calls; the plugin '
              . 'kills the process at timeout + 1 (bounded by the cluster-lock clamp)',
            type    => 'integer',
            minimum => 10,
            default => OpenEJovianDSS::Common::get_default_jdssc_timeout(),
        },
        jdssc_rest_connect_timeout => {
            title       => "REST Connect Timeout",
            description =>
              'Seconds jdssc waits for a TCP connection to a control address '
              . 'before giving up on it and moving to the next one. This is '
              . 'what bounds how fast an unreachable controller is abandoned',
            type    => 'integer',
            minimum => 1,
            default =>
              OpenEJovianDSS::Common::get_default_jdssc_rest_connect_timeout(),
        },
        jdssc_rest_read_timeout => {
            title       => "REST Read Timeout",
            description =>
              'Seconds jdssc waits between bytes of a REST response before '
              . 'giving up on it. This is an inactivity timeout, not a '
              . 'deadline for the whole response: a slow but steady transfer '
              . 'is never interrupted by it. Total run time is bounded by '
              . 'jdssc_timeout instead',
            type    => 'integer',
            minimum => 1,
            default =>
              OpenEJovianDSS::Common::get_default_jdssc_rest_read_timeout(),
        },
        jdssc_rest_request_send_cycle_attempts => {
            title       => "REST Retry Rounds",
            description =>
              'How many times jdssc cycles the control addresses before a REST '
              . 'request is given up on; each round tries every address and '
              . 'then sleeps jdssc_rest_request_send_cycle_delay seconds',
            type    => 'integer',
            minimum => 1,
            default =>
              OpenEJovianDSS::Common::get_default_jdssc_rest_request_send_cycle_attempts(),
        },
        jdssc_rest_request_send_cycle_delay => {
            title       => "REST Retry Delay",
            description =>
              'Seconds jdssc sleeps between REST request retry rounds; 0 retries '
              . 'without sleeping',
            type    => 'integer',
            minimum => 0,
            default =>
              OpenEJovianDSS::Common::get_default_jdssc_rest_request_send_cycle_delay(),
        },
        jdssc_rest_send_retry_on_decode_error_attempts => {
            title       => "REST Resends on Bad Reply",
            description =>
              'How many times jdssc re-sends a single REST request when the '
              . 'appliance answers with undecodable JSON',
            type    => 'integer',
            minimum => 1,
            default =>
              OpenEJovianDSS::Common::get_default_jdssc_rest_send_retry_on_decode_error_attempts(),
        },
        %{ OpenEJovianDSS::Common::lock_properties() },
        ssl_cert_verify => {
            title       => "Verify TLS Certificate",
            description =>
              "Enforce certificate verification for REST over SSL/TLS",
            type    => 'boolean',
            default => 1,
        },
        delete_timeout => {
            title       => "Delete Timeout",
            description =>
              "Timeout in seconds of one attempt to delete a volume (default 117). "
              . "The plugin cuts the timeout of every jdssc call to 117 seconds "
              . "and stops jdssc a second later, so a larger value has no effect.",
            type    => 'integer',
            minimum => 1,
            default => 117,
        },
        data_copy_bs => {
            title       => "Copy Block Size",
            description =>
              "dd block size for offline volume export/import streams "
              . "(default 64K). On import this is also the zero-detection "
              . "granularity for sparse writes.",
            type    => 'string',
            default => '64K',
        },
        control_addresses => {
            title       => "Control Addresses",
            description =>
"Coma separated list of ip addresses, that will be used to send control REST requests to JovianDSS storage",
            type => 'string',
        },
        control_port => {
            title       => "Control Port",
            description =>
"Port number that will be used to send REST request, single for all addresses",
            type    => 'integer',
            minimum => 1,
            maximum => 65535,
            default => OpenEJovianDSS::Common::get_default_control_port(),
        },
        data_addresses => {
            title       => "Data Addresses",
            description =>
"Coma separated list of ip addresses, that will be used to transfer storage data(iSCSI data)",
            type => 'string',
        },
        data_port => {
            title       => "Data Port",
            description =>
"Port number that will be used to transfer storage data(iSCSI data)",
            type    => 'integer',
            minimum => 1,
            maximum => 65535,
            default => OpenEJovianDSS::Common::get_default_data_port(),
        },
        block_size => {
            title       => "Block Size",
            description =>
              'Block size for newly created volumes, allowed values are: '
              . '4K 8K 16K 32K 64K 128K 256K 512K 1M',
            type    => 'string',
            default => '16K'
        },
        thin_provisioning => {
            title       => "Thin Provisioning",
            description => 'Create new volumes as thin',
            type        => 'boolean',
            default     => 1,
        },
        chap_enabled => {
            title       => "CHAP Authentication",
            description => 'Enable CHAP authentication for iSCSI targets',
            type        => 'boolean',
            default     => 0,
        },
        chap_user_name => {
            title       => "CHAP User",
            description => 'CHAP initiator username presented to iSCSI targets',
            type        => 'string',
        },
        chap_user_password => {
            title       => "CHAP Password",
            description => 'CHAP initiator password for iSCSI authentication',
            type        => 'string',
        },
        cluster_prefix => {
            title       => "Cluster Prefix",
            description =>
              "Volume name prefix for cluster isolation. "
              . "When set, only volumes whose names start with this prefix "
              . "are visible to this storage instance. Allows multiple "
              . "Proxmox clusters to share the same JovianDSS pool without "
              . "seeing each other's volumes. "
              . "Only letters and digits allowed (e.g. 'pveA', 'cluster01').",
            type    => 'string',
            pattern => '[a-zA-Z][a-zA-Z0-9]*',
        },
        debug => {
            title       => "Debug Logging",
            description => "Allow debug prints",
            type        => 'boolean',
            default     => OpenEJovianDSS::Common::get_default_debug(),
        },
        log_file => {
            title       => "Log File",
            description => "Log file path",
            type        => 'string',
            default     => '/var/log/joviandss/joviandss.log',
        },
    };
}

sub options {
    return {
        pool_name                                      => { fixed    => 1 },
        config                                         => { optional => 1 },
        path                                           => { optional => 1 },
        debug                                          => { optional => 1 },
        multipath                                      => { optional => 1 },
        content                                        => { optional => 1 },
        shared                                         => { optional => 1 },
        disable                                        => { optional => 1 },
        target_prefix                                  => { optional => 1 },
        luns_per_target                                => { optional => 1 },
        jdssc_timeout                                  => { optional => 1 },
        jdssc_rest_connect_timeout                     => { optional => 1 },
        jdssc_rest_read_timeout                        => { optional => 1 },
        jdssc_rest_request_send_cycle_attempts         => { optional => 1 },
        jdssc_rest_request_send_cycle_delay            => { optional => 1 },
        jdssc_rest_send_retry_on_decode_error_attempts => { optional => 1 },
        jdssc_general_lock_type                        => { optional => 1 },
        jdssc_general_lock_path                        => { optional => 1 },
        jdssc_general_lock_acquire_timeout             => { optional => 1 },
        jdssc_general_lock_hold_timeout                => { optional => 1 },
        jdssc_info_lock_type                           => { optional => 1 },
        jdssc_info_lock_path                           => { optional => 1 },
        jdssc_info_lock_acquire_timeout                => { optional => 1 },
        jdssc_info_lock_hold_timeout                   => { optional => 1 },
        multipath_lock_type                            => { optional => 1 },
        multipath_lock_path                            => { optional => 1 },
        multipath_lock_acquire_timeout                 => { optional => 1 },
        multipath_lock_hold_timeout                    => { optional => 1 },
        ssl_cert_verify                                => { optional => 1 },
        delete_timeout                                 => { optional => 1 },
        data_copy_bs                                   => { optional => 1 },
        user_name                                      => { },
        user_password                                  => { optional => 1 },
        control_addresses                              => { optional => 1 },
        control_port                                   => { optional => 1 },
        data_addresses                                 => { },
        data_port                                      => { optional => 1 },
        block_size                                     => { optional => 1 },
        thin_provisioning                              => { optional => 1 },
        chap_enabled                                   => { optional => 1 },
        chap_user_name                                 => { optional => 1 },
        chap_user_password                             => { optional => 1 },
        cluster_prefix                                 => { optional => 1, fixed => 1 },
        log_file                                       => { optional => 1 },
        'create-subdirs'                               => { optional => 1 },
        'create-base-path'                             => { optional => 1 },
        'content-dirs'                                 => { optional => 1 },
    };
}

my $ISCSIADM = '/usr/bin/iscsiadm';
$ISCSIADM = undef if !-X $ISCSIADM;

my $SYSTEMCTL = '/usr/bin/systemctl';
$SYSTEMCTL = undef if !-X $SYSTEMCTL;

sub path {
    my ( $class, $scfg, $volname, $storeid, $snapname ) = @_;
    # Thin entry point for PVE core: create the per-operation ctx once, delegate,
    # then map _path()'s fixed [$path, $vmid, $vtype] shape onto PVE's wantarray
    # contract here, at the top level. Internal callers must use _path() with the
    # ctx of the volume's own storage so the ctx is built exactly once and threaded
    # down.
    my ( $path, $vmid, $vtype ) =
      @{ _path( $class, new_ctx( $scfg, $storeid ), $volname, $snapname ) };
    return wantarray ? ( $path, $vmid, $vtype ) : $path;
}

# _path always returns a fixed-shape arrayref [$path, $vmid, $vtype] and never
# branches on wantarray (internal helper convention — context handling lives only
# in the top-level path()). $path is undef when the volume does not exist.
sub _path {
    my ( $class, $ctx, $volname, $snapname ) = @_;
    my $scfg = $ctx->{scfg};
    debugmsg($ctx, 'debug', "Path start for volume ${volname} "
          . safe_var_print( "snapshot", $snapname )
          . "\n");

    my $pool = get_pool($ctx);

    my ( $vtype, $name, $vmid ) = $class->parse_volname($volname);
    my $volname_clustered = OpenEJovianDSS::Common::volume_name_clustered( $ctx, $volname );

    my $path = undef;

    if ( guest_vtype_is($vtype) ) {
        my $til = lun_record_local_get_info_list( $ctx, $volname_clustered, $snapname );

        unless (@$til) {
            eval {
                debugmsg($ctx, 'debug', "None lun records found for volume ${volname}, "
                      . safe_var_print( "snapshot", $snapname )
                      . "\n");

                my $pathval = block_device_path_from_rest( $ctx, $volname_clustered, $snapname );

                $pathval =~ m{^([\:\w\-/\.]+)$}
                  or die "Invalid source path '$pathval'";
                $path = $pathval;
            };

            if ($@) {
                my $error = $@;
                # Handle specific "volume does not exist" error
                my $clean_error = $error;
                $clean_error =~ s/\s+$//;
                if ($clean_error =~ /^JDSS resource .+ does not exist\.$/) {
                    debugmsg($ctx, "debug", "Volume $volname does not exist: ${clean_error}");
                    return [ undef, $vmid, $vtype ];
                }
                debugmsg($ctx, "error",
                    "Unable to identify expected block device path for volume "
                    . safe_var_print( "snapshot", $snapname )
                    . "activation error: ${error}");
                die $error;  # Re-throw other errors
            }

            if (defined($path)) {
                debugmsg($ctx, 'debug', "Path after activation of volume ${volname} "
                      . safe_var_print( "snapshot", $snapname )
                      . "${path}\n");
                return [ $path, $vmid, $vtype ];
            }
        }

        if ( @$til == 1 ) {
            my ( $targetname, $lunid, $lunrecpath, $lr ) = @{ $til->[0] };
            my $pathval;
            debugmsg($ctx, 'debug', "One lun record found for volume ${volname}, "
                  . safe_var_print( "snapshot", $snapname )
                  . "\n");
            eval {
                $pathval =
                  block_device_path_from_lun_rec( $ctx,
                    $targetname, $lunid, $lr );
                $pathval =~ m{^([\:\w\-/\.]+)$}
                  or die "Invalid source path '$pathval'";
            };

# TODO: reevaluate this section
# If we are not able to identify block device for existing lun record
# something is off, there fore we deactivate volume and activate it again
# We have to check that activate/deactivate transaction will not lead to unexpected
# side effect, like deactivation of volume snapshot should not lead to volume deactivation
            if ($@) {
                debugmsg($ctx, 'debug', "Path unable to identify device for volume ${volname}, "
                  . safe_var_print( "snapshot", $snapname )
                  . " $@\n");
                volume_deactivate( $ctx,
                    $vmid, $volname_clustered, $snapname, undef );
                my $bdpl =
                  volume_activate( $ctx,
                    $vmid, $volname_clustered, $snapname, undef );

                unless ( defined($bdpl) ) {
                    die "Unable to identify block device related to ${volname} "
                      . safe_var_print( "snapshot",
                        $snapname )
                      . "\n";
                }
                $pathval = ${$bdpl}[0];
                $pathval =~ m{^([\:\w\-/\.]+)$}
                  or die "Invalid source path '$pathval'";
            }
            debugmsg($ctx, 'debug', "Path from lun record ${volname}, "
                  . safe_var_print( "snapshot", $snapname )
                  . "${pathval}\n");

            return [ $pathval, $vmid, $vtype ];
        }

        # Check if we actually have multiple records or if this is a different error
        if (@$til == 0) {
            # This means volume activation must have failed in the unless block
            die "Resource ${volname} "
              . safe_var_print( "snapshot", $snapname )
              . " activation failed - no LUN records found and unable to create new record\n";
        } elsif (@$til > 1) {
            # Actually multiple records found
            my $records_info = "";
            for my $i (0 .. $#{$til}) {
                my ($targetname, $lunid, $lunrecpath, $lr) = @{$til->[$i]};
                my $vol = $lr->{volname} // 'undef';
                my $snap = defined($lr->{snapname}) ? $lr->{snapname} : 'undef';
                $records_info .= "Record $i: volume=$vol snapshot=$snap target=$targetname lun=$lunid\n";
            }
            debugmsg($ctx, 'warn', "Failed to identify correct record for ${volname} "
              . safe_var_print( "snapshot", $snapname )
              . "\nFound records:\n${records_info}"
            );
            die "Resource ${volname} "
              . safe_var_print( "snapshot", $snapname )
              . " have multiple records:\n${records_info}";
        } else {
            # This should never happen (we already handled @$til == 1 case above)
            die "Unexpected error in LUN record handling for ${volname} "
              . safe_var_print( "snapshot", $snapname )
              . "\n";
        }

    }
    else {
        # filesystem_path is wantarray-aware; capture its full triple in list
        # context and box it into the fixed shape.
        my ( $fs_path, $fs_vmid, $fs_vtype ) =
          $class->filesystem_path( $scfg, $volname, $snapname );
        return [ $fs_path, $fs_vmid, $fs_vtype ];
    }
}

# Offline storage migration support (PVE storage_migrate and the
# cross-cluster 'disk-import' tunnel command): plain raw+size streams only.
#
# A single point-in-time state — the live volume or one named snapshot — can
# be exported.  A volume together with its snapshot history (with_snapshots)
# or an incremental stream (base_snapshot) cannot be represented in a raw
# stream and is refused by returning an empty format list, which PVE reports
# as "no matching import/export format".

sub volume_export_formats {
    my ( $class, $scfg, $storeid, $volname, $snapshot, $base_snapshot, $with_snapshots ) = @_;

    if ( $with_snapshots || defined($base_snapshot) ) {
        return ();
    }
    return ('raw+size');
}

# Lock strategy (see docs/design/multi-layer-lock-design.md): no overarching
# lock is taken for the whole export/import.  Each step that needs
# serialization is invoked through its own _*_lock entry point from this top
# level; everything else — validation, stream header handling and the bulk
# copy — runs without holding any lock.  This also makes concurrent
# export|import of the SAME vmid on one cluster safe (the steps interleave
# instead of deadlocking on the whole-method vm lock — Issue 5).

sub volume_export {
    my ( $class, $scfg, $storeid, $fh, $volname, $format, $snapshot, $base_snapshot, $with_snapshots ) = @_;

    # Cheap refusals happen before any ctx or lock exists.
    if ( $format ne 'raw+size' ) {
        die "volume export format '${format}' not available for $class\n";
    }
    if ( $with_snapshots || defined($base_snapshot) ) {
        die "cannot export volume snapshot history as raw+size stream\n";
    }

    my $ctx = new_ctx( $scfg, $storeid );

    debugmsg( $ctx, "debug",
            "Export volume ${volname} "
          . safe_var_print( "snapshot", $snapshot )
          . " start" );

    # For a snapshot export activation publishes a clone of the snapshot and
    # _path() resolves to the clone's block device, so the very same copy
    # path serves both the live volume and any point-in-time state.
    _activate_volume_lock( $class, $ctx, $volname, $snapshot, {} );
    eval {
        my ($path) = @{ _path( $class, $ctx, $volname, $snapshot ) };

        # The device itself is the authoritative size source: for a snapshot
        # export it is the snapshot clone, so a volume resized after the
        # snapshot still exports with the size the stream actually carries.
        my $size = undef;
        run_command(
            [ BLOCKDEV, '--getsize64', $path ],
            outfunc => sub { $size = shift; },
        );
        if ( defined($size) ) {
            $size = OpenEJovianDSS::Common::clean_word($size);
        }

        # No safe_word on the device answer: a result that is not a clean
        # number — empty, error text, anything — must route to the jdssc
        # fallback below rather than die here.
        if ( !defined($size) || $size !~ /^\d+$/ ) {

            my $volname_clustered = OpenEJovianDSS::Common::volume_name_clustered( $ctx, $volname );
            my $pool = get_pool($ctx);
            $size = joviandss_cmd( $ctx,
                                      [ "pool",
                                        $pool,
                                        "volume",
                                        $volname_clustered,
                                        "get",
                                        "-s" ],
                                      118,
                                      3,
                                      undef,
                                      'jdssc_info' );

            $size = OpenEJovianDSS::Common::clean_word($size);
            $size = OpenEJovianDSS::Common::safe_word($size);
            if ( !defined($size) || $size !~ /^\d+$/ ) {
                die "unable to determine size of volume ${volname}\n";
            }
        }
        PVE::Storage::Plugin::write_common_header( $fh, $size );
        data_copy( $ctx, $path, $fh );
    };
    my $err = $@;

    _deactivate_volume_lock( $class, $ctx, $volname, $snapshot, {} );

    if ($err) {
        die $err;
    }

    debugmsg( $ctx, "debug",
            "Export volume ${volname} "
          . safe_var_print( "snapshot", $snapshot )
          . " done" );
    return;
}

sub volume_import_formats {
    my ( $class, $scfg, $storeid, $volname, $snapshot, $base_snapshot, $with_snapshots ) = @_;

    if ( $with_snapshots || defined($base_snapshot) ) {
        return ();
    }
    return ('raw+size');
}

sub volume_import {
    my ( $class, $scfg, $storeid, $fh, $volname, $format, $snapshot, $base_snapshot, $with_snapshots, $allow_rename ) = @_;

    if ( $format ne 'raw+size' ) {
        die "volume import format '${format}' not available for $class\n";
    }
    if ( $with_snapshots || defined($base_snapshot) ) {
        die "cannot import volumes together with their snapshots in $class\n";
    }

    my $ctx = new_ctx( $scfg, $storeid );

    # parse_volname normalizes the PVE-composed "$vmid/$name.raw" convention,
    # so $name below is the plain JovianDSS volume name whichever form the
    # caller passed.
    my ( $vtype, $name, $vmid ) = $class->parse_volname($volname);

    if ( !guest_vtype_is($vtype) ) {
        die "cannot import volume type '${vtype}'\n";
    }

    my $size = PVE::Storage::Plugin::read_common_header($fh);
    my $size_kib = int( ( $size + 1023 ) / 1024 );

    debugmsg( $ctx, "debug",
        "Import volume ${name} size ${size} allow rename "
      . ( $allow_rename ? 1 : 0 ) );

    my $newname = $name;
    eval { _alloc_image_lock( $class, $ctx, $vmid, 'raw', $name, $size_kib ) };
    if ( my $alloc_err = $@ ) {
        if ( !$allow_rename || $alloc_err !~ /already exists/i ) {
            die $alloc_err;
        }
        # Requested name is taken: let alloc_image auto-select a free one
        # (this also applies the storage's cluster_prefix).
        warn "volume '${name}' already exists - importing with a different name\n";
        $newname = _alloc_image_lock( $class, $ctx, $vmid, 'raw', undef, $size_kib );
    }

    eval { _activate_volume_lock( $class, $ctx, $newname, undef, {} ) };
    if ( my $err = $@ ) {
        _free_image_lock( $class, $ctx, $newname, 0, 'raw' );
        die $err;
    }

    eval {
        my ($path) = @{ _path( $class, $ctx, $newname, undef ) };
        OpenEJovianDSS::Common::data_copy( $ctx, $fh, $path );
    };
    my $err = $@;

    _deactivate_volume_lock( $class, $ctx, $newname, undef, {} );

    if ($err) {
        die $err;
    }

    debugmsg( $ctx, "debug", "Import volume ${newname} done" );
    return "$ctx->{storeid}:${newname}";
}

sub rename_volume {
    my ( $class, $scfg, $storeid, $original_volname, $new_vmid, $new_volname ) = @_;
    my $ctx = new_ctx($scfg, $storeid);
    return _rename_volume_lock( $class, $ctx, $original_volname, $new_vmid, $new_volname );
}

sub _rename_volume_lock {
    my ( $class, $ctx, $original_volname, $new_vmid, $new_volname ) = @_;
    my $storeid = $ctx->{storeid};
    my $scfg    = $ctx->{scfg};

    my ( undef, undef, $src_vmid ) = eval { $class->parse_volname($original_volname) };

    my $code = sub {
        _rename_volume( $class, $ctx, $original_volname, $new_vmid, $new_volname )
    };

    my $res;
    if ( !defined($src_vmid) || !defined($new_vmid) ) {
        # Cannot determine one or both VMIDs: serialise at storage level.
        $res = OpenEJovianDSS::Lock::with_lock(
            $ctx, 'storage', undef, undef, $code,
        );
    } elsif ( $src_vmid == $new_vmid ) {
        # Rename within the same VM: one lock is sufficient.
        $res = OpenEJovianDSS::Lock::with_lock(
            $ctx, 'vm', $new_vmid, undef, $code,
        );
    } elsif ( $src_vmid < $new_vmid ) {
        # Acquire lower vmid first.
        $res = OpenEJovianDSS::Lock::with_lock(
            $ctx, 'vm', $src_vmid, undef,
            sub {
                my $r = OpenEJovianDSS::Lock::with_lock(
                    $ctx, 'vm', $new_vmid, undef, $code,
                );
                die $@ if $@;
                return $r;
            },
        );
    } else {
        # Acquire lower vmid first (new_vmid is lower here).
        $res = OpenEJovianDSS::Lock::with_lock(
            $ctx, 'vm', $new_vmid, undef,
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

sub _rename_volume {
    my ( $class, $ctx, $original_volname, $new_vmid, $new_volname )
      = @_;
    my $scfg    = $ctx->{scfg};
    my $storeid = $ctx->{storeid};

    my $pool = get_pool($ctx);

    my (
        $original_vtype,    $original_volume_name, $original_vmid,
        $original_basename, $original_basedvmid,   $original_isBase,
        $original_format
    ) = $class->parse_volname($original_volname);

    my $new_volname_clustered;

    if ( defined($new_volname) ) {
        $new_volname_clustered = OpenEJovianDSS::Common::volume_name_clustered( $ctx, $new_volname );
    } else {
        my $cluster_prefix = OpenEJovianDSS::Common::get_cluster_prefix($ctx);
        $new_volname_clustered = _find_free_diskname( $class, $ctx, $new_vmid, $original_format,
                                                      undef, $cluster_prefix );
    }

    my $original_volname_clustered = OpenEJovianDSS::Common::volume_name_clustered( $ctx, $original_volname );

    volume_deactivate( $ctx,
        $original_vmid, $original_volname_clustered, undef, undef );

    volume_unpublish( $ctx,
        $original_vmid, $original_volname_clustered, undef, undef );

    my $jscsiid = joviandss_cmd(
            $ctx,
            [
                "pool",   $pool,
                "volume", $original_volname_clustered,
                "get", "-i"
            ],
            118, 5
        );

    $jscsiid = OpenEJovianDSS::Common::clean_word($jscsiid);
    $jscsiid = OpenEJovianDSS::Common::safe_word($jscsiid);
    #TODO: Lock file have to be updated here
    joviandss_cmd( $ctx,
            [ "pool", $pool,
              "volume", $original_volname_clustered,
              "rename", $new_volname_clustered, "--idempotent-scsi-id", $jscsiid ],
            118, 3);

    my $newname = join ':', $storeid , OpenEJovianDSS::Common::volume_name_unclustered( $ctx, $new_volname_clustered );
    return $newname;
}

sub create_base {
    my ( $class, $storeid, $scfg, $volname ) = @_;
    my $ctx = new_ctx($scfg, $storeid);
    return _create_base_lock( $class, $ctx, $volname );
}

sub _create_base_lock {
    my ( $class, $ctx, $volname ) = @_;

    my ( undef, undef, $vmid ) = eval { $class->parse_volname($volname) };
    my $res;
    if ( defined $vmid ) {
        $res = OpenEJovianDSS::Lock::with_lock(
            $ctx, 'vm', $vmid, undef,
            sub { _create_base( $class, $ctx, $volname ) },
        );
    } else {
        $res = OpenEJovianDSS::Lock::with_lock(
            $ctx, 'storage', undef, undef,
            sub { _create_base( $class, $ctx, $volname ) },
        );
    }
    die $@ if $@;
    return $res;
}

sub _create_base {
    my ( $class, $ctx, $volname ) = @_;
    my $scfg    = $ctx->{scfg};
    my $storeid = $ctx->{storeid};

    my ( $vtype, $name, $vmid, $basename, $basevmid, $isBase ) =
      $class->parse_volname($volname);

    die "create_base is not possible with base image\n" if $isBase;

    # Call _deactivate_volume directly to avoid re-acquiring the per-VM lock
    # (pmxcfs mkdir is not re-entrant; the lock is already held here).
    _deactivate_volume( $class, $ctx, $volname, undef, undef );

    my $pool = get_pool($ctx);

    my $newnameprefix = join '', 'base-', $vmid, '-disk-';

    my $max_retries = 10;
    my $newname;
    for my $attempt ( 1 .. $max_retries ) {

        my $getfreename_cmd =
            [ "pool", $pool, "volumes", "getfreename", "--prefix", $newnameprefix ];
        my $cluster_prefix = OpenEJovianDSS::Common::get_cluster_prefix($ctx);

        if ( defined($cluster_prefix) ) {
            push @$getfreename_cmd, '--cluster-prefix', $cluster_prefix;
        }

        $newname = joviandss_cmd( $ctx,
            $getfreename_cmd,
            118, 5
        );
        $newname = clean_word($newname);
        $newname = OpenEJovianDSS::Common::safe_word($newname); 
        my $err;
        eval {
            # Call _rename_volume directly for the same reason.
            _rename_volume( $class, $ctx, $volname, $vmid, $newname );
        };
        $err = $@;
        last unless $err;
        if ( $err =~ /already exists/i && $attempt < $max_retries ) {
            my $delay = 1 + rand(3);
            debugmsg( $ctx, "warn",
                "create_base: volume ${newname} already exists "
              . "(JovianDSS stale list under load), "
              . sprintf( "retrying in %.1fs (attempt %d/%d)\n",
                         $delay, $attempt, $max_retries - 1 ) );
            select( undef, undef, undef, $delay );
            next;
        }
        die $err;
    }

    return $newname;
}

sub clone_image {
    my ( $class, $scfg, $storeid, $volname, $vmid, $snap ) = @_;
    my $ctx = new_ctx($scfg, $storeid);
    return _clone_image_lock( $class, $ctx, $volname, $vmid, $snap );
}

sub _clone_image_lock {
    my ( $class, $ctx, $volname, $vmid, $snap ) = @_;

    my $code = sub {
        _clone_image( $class, $ctx, $volname, $vmid, $snap )
    };

    # Maintainer ruling (review F-22): cloning never modifies the source
    # volume — it only takes an array-side snapshot of it, and snapshot
    # creation is atomic — so the clone's own vmid is the only resource
    # that needs serialising. No source lock, hence no two-lock ordering.
    my $res = OpenEJovianDSS::Lock::with_lock(
        $ctx, 'vm', $vmid, undef, $code,
    );
    die $@ if $@;
    return $res;
}

sub _clone_image {
    my ( $class, $ctx, $volname, $vmid, $snap ) = @_;
    my $scfg    = $ctx->{scfg};
    my $storeid = $ctx->{storeid};

    my $pool = get_pool($ctx);

    my ( undef, undef, undef, undef, undef, undef, $fmt ) =
      $class->parse_volname($volname);

    my $cluster_prefix = OpenEJovianDSS::Common::get_cluster_prefix($ctx);
    my $clone_name_clustered = _find_free_diskname( $class, $ctx, $vmid, $fmt, undef, $cluster_prefix );


    my $volname_clustered = OpenEJovianDSS::Common::volume_name_clustered( $ctx, $volname );
    my $size = joviandss_cmd( $ctx,
        [ "pool", $pool, "volume", $volname_clustered, "get", "-s" ], 118, 3 );

    $size = clean_word($size);

    my $max_retries = 10;
    for my $attempt ( 1 .. $max_retries ) {
        if ( $attempt > 1 ) {
            $clone_name_clustered = _find_free_diskname( $class, $ctx, $vmid, $fmt, undef, $cluster_prefix);
            debugmsg( $ctx, "warn",
                "clone_image retry ${attempt}/${max_retries}: retrying with new candidate name ${clone_name_clustered}\n" );
        }

        debugmsg( $ctx, "debug",
                "Clone ${volname_clustered} with size ${size} to ${clone_name_clustered} "
              . safe_var_print( " with snapshot", $snap )
              . "\n" );

        my $err;
        eval {
            if ($snap) {
                joviandss_cmd(
                    $ctx,
                    [
                        "pool",  $pool,    "volume", $volname_clustered,
                        "clone", "--size", $size,    "--snapshot",
                        $snap,   "-n",     $clone_name_clustered
                    ],
                    118, 3
                );
            }
            else {
                joviandss_cmd(
                    $ctx,
                    [
                        "pool",  $pool,    "volume", $volname_clustered,
                        "clone", "--size", $size,    "-n",
                        $clone_name_clustered
                    ],
                    118, 3
                );
            }
        };
        $err = $@;
        unless ($err) {
            # Best-effort PRE-ACTIVATION publish (maintainer ruling
            # 2026-07-05, review F-07 — not a bug): a failure here is
            # acceptable by design, the authoritative publish happens
            # inside volume_activate. Errors are deliberately not examined
            # or rethrown from this warm-up path.
            eval {
                my $tgname = get_vm_target_group_name($ctx, $vmid);
                my $tinfo = OpenEJovianDSS::Common::volume_publish($ctx, $tgname, $clone_name_clustered, undef, undef);
                # Undo the warm-up if it landed on a target another storage
                # already uses (campaign finding C2-02): same guard as the
                # alloc warm-up, on the REAL target name the array returned.
                # Alloc/clone still succeed; activation refuses the collision.
                if ( defined($tinfo) && defined($tinfo->{target}) ) {
                    my $other_storeid =
                      OpenEJovianDSS::Common::lun_record_local_search_by_target(
                        $ctx, $tinfo->{target} );
                    if ( defined($other_storeid) ) {
                        debugmsg( $ctx, 'warn',
                            "Undoing pre-activation publish of "
                          . "${clone_name_clustered}: target $tinfo->{target} "
                          . "is already used by storage ${other_storeid} "
                          . "(different storages must use different "
                          . "target_prefix)\n" );
                        OpenEJovianDSS::Common::volume_unpublish($ctx, $vmid, $clone_name_clustered, undef, undef);
                    }
                }
            };
            last;
        }
        if ( $err =~ /already exists/i && $attempt < $max_retries ) {
            my $delay = 1 + rand(3);
            debugmsg( $ctx, "warn",
                "clone_image: volume ${clone_name_clustered} already exists "
              . "(JovianDSS stale list under load), "
              . sprintf( "retrying in %.1fs (attempt %d/%d)\n",
                         $delay, $attempt, $max_retries - 1 ) );
            select( undef, undef, undef, $delay );
            next;
        }
        die $err;
    }
    return  OpenEJovianDSS::Common::volume_name_unclustered( $ctx, $clone_name_clustered );
}

sub find_free_diskname {
    my ($class, $storeid, $scfg, $vmid, $fmt, $add_fmt_suffix, $cluster_prefix) = @_;
    # Thin entry point for PVE core: create the per-operation ctx once and
    # delegate. Internal callers must use _find_free_diskname() with the ctx of
    # the volume's own storage so the ctx is built exactly once and threaded down.
    return _find_free_diskname( $class, new_ctx( $scfg, $storeid ),
        $vmid, $fmt, $add_fmt_suffix, $cluster_prefix );
}

sub _find_free_diskname {
    my ($class, $ctx, $vmid, $fmt, $add_fmt_suffix, $cluster_prefix) = @_;

    my $pool = get_pool($ctx);

    $fmt //= '';
    my $prefix = ($fmt eq 'subvol') ? 'subvol-' : 'vm-';
    my $suffix = $add_fmt_suffix ? ".$fmt" : '';

    # TODO: implement suffix support needed for qcow
    my $newnameprefix = join '', $prefix, $vmid, '-disk-';
    if (defined($cluster_prefix)) {
        $newnameprefix = join '_', $cluster_prefix, $newnameprefix;
    }
    my $newname = joviandss_cmd( $ctx,
        [ "pool", $pool, "volumes", "getfreename",
            '--prefix', $newnameprefix, '--suffix', $suffix ],
        118,
        5
    );

    $newname = OpenEJovianDSS::Common::clean_word($newname);
    $newname = OpenEJovianDSS::Common::safe_word($newname);
    return $newname;
}


sub alloc_image {
    my ( $class, $storeid, $scfg, $vmid, $fmt, $name, $size ) = @_;

    # JovianDSS volumes are zvols: raw is the only format the storage can
    # serve (see plugindata). PVE does not enforce the storage's format
    # list at allocation time, so an unsupported format must be refused
    # here — otherwise a raw zvol is created under a name promising a
    # different format and every later consumer misreads it (Issue 8).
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

    # An empty caller-supplied name (`pvesm alloc ... ""`) is a request for
    # auto-naming, exactly like passing no name: normalise it to undef up
    # front so every downstream defined()-gate — the initial
    # _find_free_diskname pick, the stale-list re-query, and the
    # already-exists retry (which checks $name, not $volume_name) — treats
    # it as auto-selected. Previously "" was translated into the bare
    # cluster prefix and minted an invisible orphan zvol (campaign finding
    # C2-01).
    if ( defined($name) && $name !~ /\S/ ) {
        $name = undef;
    }

    my $volume_name = $name;
    my $volume_name_clustered;

    my $cluster_prefix = OpenEJovianDSS::Common::get_cluster_prefix($ctx);

    if ( defined($volume_name) ) {
        $volume_name_clustered = OpenEJovianDSS::Common::volume_name_clustered( $ctx, $volume_name );
    } else {
        $volume_name_clustered =
            _find_free_diskname( $class, $ctx, $vmid, $fmt, undef, $cluster_prefix );
        debugmsg( $ctx, "debug",
            "Searching for free volume name for vm ${vmid} format ${fmt}" );
    }

    if ( 'images' ne "${fmt}" ) {

        my $pool    = get_pool($ctx);
        my $size_assigned = $size * 1024;
        my $block_size = get_block_size($ctx);
        my $block_size_bytes = get_block_size_bytes($ctx);

        # JovianDSS allocates volumes with block sized chunks
        # Volume size is rounded down to the block size
        if ($size_assigned % $block_size_bytes != 0) {
            $size_assigned = ( int($size_assigned / $block_size_bytes) * $block_size_bytes ) + $block_size_bytes;
        }

        my $thin_provisioning =
          get_thin_provisioning($ctx);

        my $max_retries = 5;
        for my $attempt ( 1 .. $max_retries ) {

            # On retry (name was auto-selected), re-query for a free name so we
            # skip any volume that appeared in JovianDSS since the last check.
            if ( $attempt > 1 && !defined($volume_name) ) {
                $volume_name_clustered =
                    _find_free_diskname( $class, $ctx, $vmid, $fmt, undef, $cluster_prefix );
                debugmsg( $ctx, "warn",
                    "alloc_image retry ${attempt}/${max_retries}: "
                  . "retrying with new candidate name ${volume_name_clustered}\n" );
            }

            debugmsg( $ctx, "debug",
                      "Creating volume ${volume_name_clustered} " .
                      " format ${fmt} requested size ${size_assigned}"
            );

            #my $volume_name_clustered = volume_name_clustered( $ctx, $volume_name );
            my $create_vol_cmd = [
                "pool",   $pool,    "volumes", "create",
                "--size", "${size_assigned}", "-n", $volume_name_clustered
            ];

            if ( defined($thin_provisioning) ) {
                push @$create_vol_cmd, '--thin-provisioning', $thin_provisioning;
            }

            if ( defined($block_size) ) {
                push @$create_vol_cmd, '--block-size', $block_size;
            }

            my $err;
            eval {
                joviandss_cmd(
                    $ctx, $create_vol_cmd, 118, 3 );
            };
            $err = $@;

            unless ($err) {
                # Best-effort PRE-ACTIVATION publish (maintainer ruling
                # 2026-07-05, review F-07 — not a bug): a failure here is
                # acceptable by design, the authoritative publish happens
                # inside volume_activate. Errors are deliberately not
                # examined or rethrown from this warm-up path.
                eval {
                    my $tgname = get_vm_target_group_name($ctx, $vmid);
                    my $tinfo = OpenEJovianDSS::Common::volume_publish($ctx, $tgname, $volume_name_clustered, undef, undef);
                    # If this warm-up landed on a target another storage
                    # already uses (campaign finding C2-02), undo it: leaving
                    # our LUN on the shared target is the same contamination
                    # the activation guard prevents. Uses the REAL target name
                    # the array just returned, not a reconstructed one. Alloc
                    # itself still succeeds; activation later refuses the
                    # collision with the actionable message.
                    if ( defined($tinfo) && defined($tinfo->{target}) ) {
                        my $other_storeid =
                          OpenEJovianDSS::Common::lun_record_local_search_by_target(
                            $ctx, $tinfo->{target} );
                        if ( defined($other_storeid) ) {
                            debugmsg( $ctx, 'warn',
                                "Undoing pre-activation publish of "
                              . "${volume_name_clustered}: target "
                              . "$tinfo->{target} is already used by storage "
                              . "${other_storeid} (different storages must "
                              . "use different target_prefix)\n" );
                            OpenEJovianDSS::Common::volume_unpublish($ctx, $vmid, $volume_name_clustered, undef, undef);
                        }
                    }
                };
                last;
            }

            # Only retry "already exists" when the name was auto-selected.
            # A caller-specified name must not be silently changed.
            if ( !defined($name) && $err =~ /already exists/i
                && $attempt < $max_retries )
            {
                my $delay = 1 + rand(3);
                debugmsg( $ctx, "warn",
                    "alloc_image: volume ${volume_name_clustered} already exists "
                  . "(JovianDSS stale list under load), "
                  . sprintf( "retrying in %.1fs (attempt %d/%d)\n",
                        $delay, $attempt, $max_retries - 1 ) );
                select( undef, undef, undef, $delay );
                next;
            }
            die $err;
        }
    }
    return clean_word(OpenEJovianDSS::Common::volume_name_unclustered($ctx, $volume_name_clustered));
}

# cluster_lock_storage — strict no-op pass-through.
#
# Locking is handled inside each plugin method via _method_lock wrappers that
# call Lock::lock_vm directly.  cluster_lock_storage must NOT acquire any lock
# here because the pmxcfs mkdir primitive is not re-entrant: if this function
# acquired a lock and the plugin method it calls also tried to acquire the same
# lock, the inner mkdir would block forever (deadlock).
sub cluster_lock_storage {
    my ($class, $storeid, $shared, $timeout, $func, @param) = @_;
    return $func->(@param);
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

    my $pool = get_pool($ctx);
    my ( $vtype, undef, $vmid, undef, undef, undef, $format ) =
      $class->parse_volname($volname);

    debugmsg( $ctx, "debug",
        "Deleting volume ${volname} format ${format} start" );

    if ( !guest_vtype_is($vtype) ) {
        return $class->SUPER::free_image( $storeid, $scfg, $volname, $isBase,
            $format );
    }

    my $tgname =
      get_vm_target_group_name( $ctx, $vmid );
    my $prefix = get_target_prefix($ctx);
    my $volname_clustered = OpenEJovianDSS::Common::volume_name_clustered( $ctx, $volname );

    # Volume deletion will result in deletetion of all its snapshots
    # Therefore we have to detach all volume snapshots that is expected to be
    # removed along side with volume
    #
    # DELIBERATELY UNGUARDED (maintainer ruling 2026-07-05, review F-09):
    # a volume must NEVER be deleted while its deactivation has not
    # completed — deleting under live node-side state (sessions, maps,
    # LUN records) breaks the node, and once the volume is gone the plugin
    # has nothing left to reference for cleanup. Deactivation retries
    # internally; if it still fails, FAILING THE DELETION is the correct
    # outcome: the volume stays referencable and the deletion can be
    # retried after the cause is fixed. This is the asymmetry with
    # creation-side activation, whose failures leave a referencable
    # object behind. Supersedes the pre-4e6281d PL-13 warn-and-proceed
    # guard — do not restore it.

    volume_deactivate( $ctx, $vmid,
        $volname_clustered, undef, undef );

    # volume_unpublish is intentionally skipped here.  The final
    # "volume delete -c" already handles iSCSI target detachment via
    # _detach_volume() with the --target-group-name filter.  Running
    # volume_unpublish first would (a) duplicate REST calls and
    # (b) delete the target before _detach_volume sees it, forcing an
    # expensive full-pool target scan (~7 s) instead of a single
    # filtered lookup (~0.3 s).  Total free_image time drops from
    # ~22 s to ~9 s, keeping it under the 10 s CFS lock timeout.

    joviandss_cmd(
        $ctx,
        [
            "pool",   $pool, "volume",          $volname_clustered,
            "delete", "-c",  '--target-prefix', $prefix,
            '--target-group-name', $tgname
        ],
        get_delete_timeout($ctx),
        5
    );

    debugmsg( $ctx, "debug",
        "Deleting volume ${volname} format ${format} done" );
    return undef;
}

sub get_nfs_addresses {
    my ( $class, $scfg, $storeid ) = @_;
    my $ctx = new_ctx($scfg, $storeid);

    my $gethostscmd = [ "hosts", '--nfs' ];

    my @hosts = ();
    my $out   = joviandss_cmd( $ctx, $gethostscmd );
    foreach ( split( /\n/, $out ) ) {
        push @hosts, clean_word(split);
    }
    return @hosts;
}

sub list_images {
    my ( $class, $storeid, $scfg, $vmid, $vollist, $cache ) = @_;
    my $ctx = new_ctx($scfg, $storeid);

    my $pool = get_pool($ctx);

    #TODO: rename jdssc variable
    my $list_cmd = [ "pool", $pool, "volumes", "list", "--vmid" ];
    my $cluster_prefix =  OpenEJovianDSS::Common::get_cluster_prefix($ctx);

    if (defined($cluster_prefix)) {
        push @$list_cmd, '--cluster-prefix', $cluster_prefix;
    }
    my $jdssc = joviandss_cmd( $ctx, $list_cmd, 118, 5, undef, 'jdssc_info' );

    my $res = [];
    foreach ( split( /\n/, $jdssc ) ) {
        my ( $raw_volname, $vm, $size, $ctime ) = split;

        my $volname = volume_name_unclustered( $ctx, clean_word($raw_volname) );
        next unless defined($volname);

        $vm   = clean_word($vm);
        $size = clean_word($size);

        my $volid = "$storeid:$volname";

        if ($vollist) {
            my $found = grep { $_ eq $volid } @$vollist;
            next if !$found;
        }
        else {
            next if defined($vmid) && ( $vm ne $vmid );
        }

        push @$res,
          {
            format => 'raw',
            volid  => $volid,
            size   => $size,
            vmid   => $vm,
            ctime  => $ctime,
          };
    }

    return $res;
}

sub volume_snapshot {
    my ( $class, $scfg, $storeid, $volname, $snap ) = @_;
    my $ctx = new_ctx($scfg, $storeid);

    my $pool = get_pool($ctx);

    my ( $vtype, $name, $vmid ) = $class->parse_volname($volname);

    # TODO: make snapshot creation idempotent
    # This will require adding --idempotent flag for jdss cmd
    my $volname_clustered = OpenEJovianDSS::Common::volume_name_clustered( $ctx, $volname );
    joviandss_cmd( $ctx,
        [ "pool", $pool, "volume", $volname_clustered, "snapshots", "create", $snap ], 118 );
}

# Returns a hash with the snapshot names as keys and the following data:
# id           - Unique id to distinguish different snapshots even if the have the same name.
# timestamp    - Creation time of the snapshot (seconds since epoch).
# virtual-size - Volume size at the time the snapshot was taken, in bytes.
#                Best effort: only present when the appliance reports it.
# Returns an empty hash if the volume does not exist.
sub volume_snapshot_info {
    my ( $class, $scfg, $storeid, $volname ) = @_;
    my $ctx = new_ctx($scfg, $storeid);

    my $volname_clustered = OpenEJovianDSS::Common::volume_name_clustered( $ctx, $volname );
    return OpenEJovianDSS::Common::volume_snapshots_info( $ctx, $volname_clustered );
}

sub volume_snapshot_needs_fsfreeze {

    return 0;
}

sub volume_snapshot_rollback {
    my ( $class, $scfg, $storeid, $volname, $snap ) = @_;
    my $ctx = new_ctx($scfg, $storeid);
    return _volume_snapshot_rollback_lock( $class, $ctx, $volname, $snap );
}

sub _volume_snapshot_rollback_lock {
    my ( $class, $ctx, $volname, $snap ) = @_;

    my ( undef, undef, $vmid ) = eval { $class->parse_volname($volname) };
    my $res;
    if ( defined $vmid ) {
        $res = OpenEJovianDSS::Lock::with_lock(
            $ctx, 'vm', $vmid, undef,
            sub { _volume_snapshot_rollback( $class, $ctx, $volname, $snap ) },
        );
    } else {
        $res = OpenEJovianDSS::Lock::with_lock(
            $ctx, 'storage', undef, undef,
            sub { _volume_snapshot_rollback( $class, $ctx, $volname, $snap ) },
        );
    }
    die $@ if $@;
    return $res;
}

sub _volume_snapshot_rollback {
    my ( $class, $ctx, $volname, $snap ) = @_;

    my $pool = get_pool($ctx);

    my ( $vtype, $name, $vmid ) = $class->parse_volname($volname);

    print "Rollback: starting rollback of ${volname} to snapshot ${snap}\n";
    debugmsg( $ctx, "debug",
            "Volume ${volname} "
          . safe_var_print( "snapshot", $snap )
          . " rollback start" );

    # Determine virtualisation type from config file presence — instant file
    # check, no pvesh call needed.  Used only for remove_vm_snapshot_config
    # when blocker snapshots are cleaned up from the Proxmox config.
    my $virt_type =
        -f "/etc/pve/qemu-server/${vmid}.conf" ? 'qemu' :
        -f "/etc/pve/lxc/${vmid}.conf"         ? 'lxc'  : undef;

    # Always use --force-snapshots: volume_rollback_is_possible already
    # verified this rollback is safe.  For VMs without the force-rollback tag,
    # no blockers exist at this point so --force-snapshots is a no-op.
    # For force-rollback VMs the JovianDSS REST API atomically deletes all
    # newer snapshot blockers before restoring the volume.
    # Deleted blocker names are returned as "snap:<name>" tokens; we call
    # remove_vm_snapshot_config for each — it is idempotent, so calling it for
    # unmanaged snapshots is harmless.
    #
    # Rollback itself is IDEMPOTENT on the JovianDSS side (maintainer
    # ruling, 2026-07-05, review F-02): a killed or repeated attempt
    # converges on the same outcome — volume at the snapshot state, newer
    # blocker snapshots removed — so the timeout retries below are safe.
    # (This supersedes the pre-4e6281d "never retry rollback" comment; do
    # not restore retries=0 on the strength of that historical note.)
    my $volname_clustered = OpenEJovianDSS::Common::volume_name_clustered( $ctx, $volname );

    volume_deactivate( $ctx, $vmid, $volname_clustered, undef, undef );

    my $deleted_raw = joviandss_cmd(
        $ctx,
        [
            'pool',     $pool, 'volume',   $volname_clustered,
            'snapshot', $snap, 'rollback', 'do',
            '--force-snapshots',
        ],
        118,
        5
    );

    foreach my $line ( split /\n/, $deleted_raw ) {
        foreach my $token ( split /\s+/, $line ) {
            next unless $token =~ /^snap:(.+)$/;
            my $deleted = $1;
            debugmsg( $ctx, "debug",
                "Rollback: jdssc deleted blocking snapshot '${deleted}'\n" );
            if ( defined $virt_type ) {
                remove_vm_snapshot_config(
                    $ctx, $vmid, $virt_type, $deleted);
            }
        }
    }

    print "Rollback: ${volname} to snapshot ${snap} complete\n";
    debugmsg( $ctx, "debug",
            "Volume ${volname} "
          . safe_var_print( "snapshot", $snap )
          . " rollback done" );

}

sub volume_rollback_is_possible {
    my ( $class, $scfg, $storeid, $volname, $snap, $blockers ) = @_;
    my $ctx = new_ctx($scfg, $storeid);

    my ( $vtype, $name, $vmid ) = $class->parse_volname($volname);

    my $managed_by_ha = ha_state_is_defined($ctx, $vmid);
    if ($managed_by_ha) {
        my $hastate = ha_state_get($ctx, $vmid);

        if (($hastate ne 'ignored')) {
            my $resource_type = ha_type_get($ctx, $vmid);
            print "vmid ${vmid}: HA check failed — managed by HA (state: ${hastate})\n";
            my $msg =
            "Rollback blocked: ${resource_type}:${vmid} is controlled by High Availability (state: ${hastate}).\n"
            . "Rollback requires temporary manual control to prevent HA from restarting or moving the resource.\n"
            . "Disable HA management before retrying:\n"
            . "Web UI: Datacenter -> HA -> Resources -> set state to ignored\n"
            . "CLI: ha-manager set ${resource_type}:${vmid} --state ignored\n";
            die $msg;
        }
    }

    # Compute force-rollback once here so volume_rollback_check does not need
    # to spawn its own pvesh subprocess for the same information.
    my $force_rollback = vm_tag_force_rollback_is_set(
        $ctx, $vmid);

    my $volname_clustered = OpenEJovianDSS::Common::volume_name_clustered( $ctx, $volname );
    my $ok = volume_rollback_check(
        $ctx, $vmid, $volname_clustered, $snap, $blockers,
        $force_rollback);

    return $ok;
}

sub volume_snapshot_delete {
    my ( $class, $scfg, $storeid, $volname, $snap, $running ) = @_;
    my $ctx = new_ctx($scfg, $storeid);
    return _volume_snapshot_delete_lock( $class, $ctx, $volname, $snap, $running );
}

sub _volume_snapshot_delete_lock {
    my ( $class, $ctx, $volname, $snap, $running ) = @_;

    my ( undef, undef, $vmid ) = eval { $class->parse_volname($volname) };
    my $res;
    if ( defined $vmid ) {
        $res = OpenEJovianDSS::Lock::with_lock(
            $ctx, 'vm', $vmid, undef,
            sub { _volume_snapshot_delete( $class, $ctx, $volname, $snap, $running ) },
        );
    } else {
        $res = OpenEJovianDSS::Lock::with_lock(
            $ctx, 'storage', undef, undef,
            sub { _volume_snapshot_delete( $class, $ctx, $volname, $snap, $running ) },
        );
    }
    die $@ if $@;
    return $res;
}

sub _volume_snapshot_delete {
    my ( $class, $ctx, $volname, $snap, $running ) = @_;

    my $pool   = get_pool($ctx);
    my $prefix = get_target_prefix($ctx);

    my ( $vtype, $name, $vmid ) = $class->parse_volname($volname);

    my $tgname =
      get_vm_target_group_name( $ctx, $vmid );

    my $volname_clustered = OpenEJovianDSS::Common::volume_name_clustered( $ctx, $volname );

    volume_deactivate( $ctx, $vmid,
        $volname_clustered, $snap, undef );

    joviandss_cmd(
        $ctx,
        [
            "pool",     $pool,
            "volume",   $volname_clustered,
            "snapshot", $snap,
            "delete",   '--target-prefix',
            $prefix,    '--target-group-name',
            $tgname
        ],
        118,
        5
    );
}

sub volume_snapshot_list {
    my ( $class, $scfg, $storeid, $volname ) = @_;
    my $ctx = new_ctx($scfg, $storeid);

    my $pool = get_pool($ctx);

    my $volname_clustered = OpenEJovianDSS::Common::volume_name_clustered( $ctx, $volname );
    my $jdssc = joviandss_cmd( $ctx,
        [ "pool", $pool, "volume", $volname_clustered, "snapshots", "list" ], 118, 5 );

    my $res = [];
    foreach ( split( /\n/, $jdssc ) ) {
        my ($sname) = split;
        push @$res, { 'name' => "$sname" };
    }

    return $res;
}

sub volume_size_info {
    my ( $class, $scfg, $storeid, $volname, $timeout ) = @_;
    my $ctx = new_ctx($scfg, $storeid);

    my $pool = get_pool($ctx);

    my ( $vtype, $name, $vmid, $parent ) = $class->parse_volname($volname);


    if ( !guest_vtype_is($vtype) ) {
        return $class->SUPER::volume_size_info( $scfg, $storeid, $volname,
            $timeout );
    }

    my $volname_clustered = OpenEJovianDSS::Common::volume_name_clustered( $ctx, $volname );
    my $size = joviandss_cmd( $ctx,
        [ "pool", $pool, "volume", $volname_clustered, "get", "-s" ], 118, 3,
        undef, 'jdssc_info' );
    $size = clean_word($size);

    # The list contract is ($size, $format, $used, $parent); JovianDSS
    # volumes are always raw, and the parent of a linked clone is the base
    # component of its compound volname (parse_volname's 4th field), the
    # same convention ZFSPoolPlugin follows.
    # TODO: investigate parent reporting here alongside parse_volname:
    # _clone_image returns plain names, so the compound base-.../vm-...
    # form parse_volname accepts is never generated by this plugin and
    # $parent is always undef in practice. Decide whether clones should
    # get compound volnames (then _rename_volume must re-attach the base
    # prefix like ZFSPoolPlugin does) or whether parent should come from
    # the appliance-side ZFS origin instead.
    return wantarray ? ( $size, 'raw', $size, $parent ) : $size;
}

sub status {
    my ( $class, $storeid, $scfg, $cache ) = @_;
    my $ctx = new_ctx($scfg, $storeid);

    my $pool = get_pool($ctx);
    my $gb = 1024 * 1024 * 1024;

    for my $attempt (1 .. 3) {
        my $stats = eval {
            joviandss_cmd( $ctx, [ "pool", $pool, "get" ], 118, 3, undef, 'jdssc_info' );
        };
        if ($@) {
            debugmsg( $ctx, 'warn', "Storage status check failed (attempt ${attempt}): $@" );
            next;
        }

        my ( $pool_name, $pool_id, $total, $avail, $used ) = split( " ", $stats );
        unless ( defined($total) && defined($avail) && defined($used) ) {
            debugmsg( $ctx, 'warn', "Unexpected pool info output (attempt ${attempt}): ${stats}\n" );
            next;
        }

        return ( $total * $gb, $avail * $gb, $used * $gb, 1 );
    }

    die "Unable to get storage status for pool ${pool} after 3 attempts\n";
}

sub get_identity {
    my ($class, $scfg, $storeid) = @_;

    my $ctx = new_ctx($scfg, $storeid);

    my $pool = get_pool($ctx);

    for my $attempt (1 .. 3) {
        my $stats = eval {
            joviandss_cmd( $ctx, [ "pool", $pool, "get" ], 118, 3, undef, 'jdssc_info' );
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
        return "${pool_name}-${pool_id}";
    }

    die "Unable to get storage identity for pool ${pool} after 3 attempts\n";
}

sub disk_for_target {
    my ( $class, $storeid, $scfg, $target ) = @_;
    return undef;
}

sub ensure_fs {
    my ( $class, $scfg ) = @_;

    my $ctx  = new_ctx( $scfg, undef );
    my $path = OpenEJovianDSS::Common::get_content_path($ctx);

    if ( defined($path) ) {
        make_path $path, { owner => 'root', group => 'root' };
        my $dir_path = "$path/iso";
        mkdir $dir_path;
        $dir_path = "$path/vztmpl";
        mkdir $dir_path;
        $dir_path = "$path/backup";
        mkdir $dir_path;
        $dir_path = "$path/rootdir";
        mkdir $dir_path;
        $dir_path = "$path/snippets";
        mkdir $dir_path;
        $dir_path = "$path/template";
        mkdir $dir_path;
        $dir_path = "$path/template/cache";
        mkdir $dir_path;
    }
}

sub activate_storage {
    my ( $class, $storeid, $scfg, $cache ) = @_;
    my $ctx = new_ctx($scfg, $storeid);
    debugmsg( $ctx, "debug",
        "Activate storage ${storeid}\n" );

    store_setup( $ctx );

    return undef if !defined( $ctx->{scfg}{content} );

    my %supported_content = (
                images     => 1,
                rootdir    => 1,
                none       => 1,
                'vm-vol'   => 1,
                'vm-state' => 1,
                'ct-vol'   => 1,
            );

    my $enabled_content = get_content($ctx);

    my $content_volume_needed = 0;

    foreach my $enabled_content_type (keys %{$enabled_content}) {
        unless ( exists $supported_content{$enabled_content_type} ) {
            die "Content type ${enabled_content_type} is not supported\n";
        }
    }

    if ( get_create_base_path($ctx) ) {
        my $path = get_path($ctx);
        if (! -d $path) {
            File::Path::make_path($path, { owner => 'root', group => 'root' } );
            chmod 0755, $path;
        }
    }

    return 1;
}

sub deactivate_storage {
    my ( $class, $storeid, $scfg, $cache ) = @_;
    my $ctx = new_ctx($scfg, $storeid);

    debugmsg( $ctx, "debug",
        "Deactivating storage ${storeid}\n" );

    return 1;
}

sub activate_volume {
    my ( $class, $storeid, $scfg, $volname, $snapname, $cache ) = @_;
    my $ctx = new_ctx($scfg, $storeid);
    return _activate_volume_lock( $class, $ctx, $volname, $snapname, $cache );
}

sub _activate_volume_lock {
    my ( $class, $ctx, $volname, $snapname, $cache ) = @_;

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

    debugmsg( $ctx, "debug",
            "Activate volume ${volname} "
          . safe_var_print( "snapshot", $snapname )
          . " start" );

    my ( $vtype, $name, $vmid ) = $class->parse_volname($volname);
    my $volname_clustered = OpenEJovianDSS::Common::volume_name_clustered( $ctx, $volname );

    return 0 if !guest_vtype_is($vtype);

    my $til =
      lun_record_local_get_info_list( $ctx,
        $volname_clustered, $snapname );

    unless (@$til) {
        volume_activate( $ctx, $vmid,
            $volname_clustered, $snapname, undef );
    }
    else {
# If volume was resized on other node we have to make sure that current size is accurate
        my ( $targetname, $lunid, $lunrecpath, $lr ) = @{ $til->[0] };

        my $pathval;
        eval {
            $pathval =
              block_device_path_from_lun_rec( $ctx,
                $targetname, $lunid, $lr );
            $pathval =~ m{^([\:\w\-/\.]+)$}
              or die "Invalid source path '$pathval'";
        };

        unless (-b $pathval) {
            debugmsg( $ctx, "debug",
                    "Block device with given path ${pathval} for volume ${volname} "
                  . safe_var_print( "snapshot", $snapname )
                  . " not found. Re-activating." );
            volume_deactivate( $ctx,
                $vmid, $volname_clustered, $snapname, undef );
            volume_activate( $ctx,
                $vmid, $volname_clustered, $snapname, undef );
        }

        my $current_size =
          volume_get_size( $ctx, $volname_clustered );
        if ( @$til == 1 ) {
            my ( $targetname, $lunid, $lunrecpath, $lr ) = @{ $til->[0] };
            # Records created by activation store size as null since the
            # F-04 change (no exact size is enforced there) — treat an
            # unknown recorded size as "needs update" instead of warning on
            # undef (review N-16).
            if ( !defined( $lr->{size} ) || $current_size > $lr->{size} ) {
                volume_update_size( $ctx,
                    $vmid, $volname_clustered, $current_size );
            }
        }
        else {
            die "Unable to identify lun record.\n";
        }
    }

    debugmsg( $ctx, "debug",
            "Activate volume ${volname} "
          . safe_var_print( "snapshot", $snapname )
          . " done" );
}

sub deactivate_volume {
    my ( $class, $storeid, $scfg, $volname, $snapname, $cache ) = @_;
    my $ctx = new_ctx($scfg, $storeid);
    return _deactivate_volume_lock( $class, $ctx, $volname, $snapname, $cache );
}

sub _deactivate_volume_lock {
    my ( $class, $ctx, $volname, $snapname, $cache ) = @_;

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

    debugmsg( $ctx, "debug",
            "Deactivate volume ${volname} "
          . safe_var_print( "snapshot", $snapname )
          . " start" );
    my $pool   = get_pool($ctx);
    my $prefix = get_target_prefix($ctx);

    my ( $vtype, $name, $vmid ) = $class->parse_volname($volname);
    my $volname_clustered = OpenEJovianDSS::Common::volume_name_clustered( $ctx, $volname );

    my $tgname =
      get_vm_target_group_name( $ctx, $vmid );

    return 0 if !guest_vtype_is($vtype);

    my $had_lun_record = undef;
    if ( $volname =~ m!^vm-(\d+)-state-(.+)$! ) {
        my $lunrecs = lun_record_local_get_info_list( $ctx, $volname_clustered, $snapname );
        $had_lun_record = scalar(@$lunrecs) > 0;
    }
    volume_deactivate( $ctx, $vmid,
        $volname_clustered, $snapname, undef );

    # Unpublish VM state volumes only when no other initiator holds an active session
    if ( $had_lun_record ) {
        volume_unpublish($ctx, $vmid, $volname_clustered, $snapname, undef);
    }

    debugmsg( $ctx, "debug",
            "Deactivate volume ${volname} "
          . safe_var_print( "snapshot", $snapname )
          . " done" );

    return 1;
}

sub volume_resize {
    my ( $class, $scfg, $storeid, $volname, $size, $running, $snapname ) = @_;

    if ( defined( $snapname ) ) {
        die "resizing a snapshot is not supported for joviandss plugin\n";
    };

    my $ctx = new_ctx($scfg, $storeid);
    _volume_resize_lock( $class, $ctx, $volname, $size, $running, $snapname );
    return;
}

sub _volume_resize_lock {
    my ( $class, $ctx, $volname, $size, $running, $snapname ) = @_;

    my ( undef, undef, $vmid ) = eval { $class->parse_volname($volname) };
    my $res;
    if ( defined $vmid ) {
        $res = OpenEJovianDSS::Lock::with_lock(
            $ctx, 'vm', $vmid, undef,
            sub { _volume_resize( $class, $ctx, $volname, $size, $running, $snapname ) },
        );
    } else {
        $res = OpenEJovianDSS::Lock::with_lock(
            $ctx, 'storage', undef, undef,
            sub { _volume_resize( $class, $ctx, $volname, $size, $running, $snapname ) },
        );
    }
    die $@ if $@;
    return $res;
}

sub _volume_resize {
    my ( $class, $ctx, $volname, $size, $running, $snapname ) = @_;

    my $pool = get_pool($ctx);
    my $resizeok = 0;
    debugmsg( $ctx, "debug",
        "Resize volume ${volname} to size ${size}" );

    # Sanitize everything that enters the command line (house rule: argv
    # values pass safe_word / a strict untaint at the trust boundary).
    my $volname_clustered = OpenEJovianDSS::Common::safe_word(
        OpenEJovianDSS::Common::volume_name_clustered( $ctx, $volname ), 'volume name' );

    if ( $size =~ /^(\d+)$/ ) {
        $size = $1;    # untainted, strictly numeric
    }
    else {
        die "Volume resize size must be a positive integer, got '${size}'\n";
    }

    eval {
        joviandss_cmd( $ctx,
            [ "pool", "${pool}", "volume", $volname_clustered, "resize", "${size}" ], 118, 3 );
    };
    my $rerr = $@;
    if ($rerr && $rerr !~ /got timeout/ ) {
        die $rerr;
    }
    my $retry_count = 0;

    while ( $retry_count <= 10 ) {

        if ( !$rerr ) {
            # Previous attempt (pre-loop or in-loop) completed cleanly.
            $resizeok = 1;
            last;
        }

        debugmsg( $ctx, "debug",
            "Resize volume ${volname} attempt error: ${rerr}" );

        if ( OpenEJovianDSS::Lock::lock_error_fatal($rerr) ) {
            # Hold-cap death: the locks protecting this operation can no
            # longer be trusted - never absorbed into a retry (the same
            # rethrow every comparable wrapper performs first).
            die $rerr;
        }

        if ( $rerr =~ /got timeout/ ) {
            sleep( 10 );
        }

        # The whole recovery step runs inside one eval (review F-19): a
        # transient failure of the size probe is recorded and retried like
        # any resize failure, instead of aborting the recovery the loop
        # exists to perform. $resizeok is set INSIDE the eval but the loop
        # exit happens OUTSIDE it - 'last' from within an eval block is an
        # "Exiting eval via last" trap.
        local $@;
        eval {
            my $cursize = OpenEJovianDSS::Common::volume_get_size( $ctx, $volname_clustered );
            $cursize = OpenEJovianDSS::Common::clean_word($cursize);

            if ( int($cursize) >= int($size) ) {
                $resizeok = 1;
            }
            else {
                joviandss_cmd( $ctx,
                    [ "pool", "${pool}", "volume", "${volname_clustered}", "resize", "${size}" ], 118, 3);
            }
            1;
        };
        $rerr = $@;

        if ( $resizeok ) {
            last;
        }
        $retry_count++;
    }

    if ($resizeok) {
        my $til = lun_record_local_get_info_list( $ctx, $volname_clustered, undef );
        if ( @$til == 1 ) {
            my ( $targetname, $lunid, $lunrecpath, $lunrecord ) = @{ $til->[0] };
            lun_record_update_device( $ctx,
                $targetname, $lunid, $lunrecpath, $lunrecord, $size );
        }
        return ;
    }
    die $rerr;
}

sub parse_volname {
    my ( $class, $volname ) = @_;

    # PVE composes volnames for storages with a `path` property in directory
    # style, "$vmid/$name.$format" (Storage.pm, $volname_for_storage) — e.g.
    # the import target of an offline migration.  JovianDSS volume names are
    # flat and cannot contain a directory component, so drop the "<vmid>/"
    # prefix here, at the plugin's single name-interpretation point.  The
    # file name itself is preserved exactly as requested, format suffix
    # included: a volume named "vm-100-disk-0.raw" is a legitimate name and
    # is never aliased onto its suffixless twin.
    if ( $volname =~ m!^(\d+)/(.+)$! ) {
        my $dir_vmid  = $1;    # "<vmid>/" directory component added by PVE
        my $file_name = $2;    # the volume name, kept verbatim

        $volname = $file_name;
    }

    my $iso_re;

    if ( defined($PVE::Storage::iso_extension_re) ) {
        $iso_re = $PVE::Storage::iso_extension_re;
    }
    elsif ( defined($PVE::Storage::ISO_EXT_RE_0) ) {
        $iso_re = $PVE::Storage::ISO_EXT_RE_0;
    }
    else {
        $iso_re = qr/\.(?:iso|img)/i;
    }

    my $vztmpl_re;
    if ( defined($PVE::Storage::vztmpl_extension_re) ) {
        $vztmpl_re = $PVE::Storage::vztmpl_extension_re;
    }
    elsif ( defined($PVE::Storage::VZTMPL_EXT_RE_1) ) {
        $vztmpl_re = $PVE::Storage::VZTMPL_EXT_RE_1;
    }
    else {
        $vztmpl_re = qr/\.tar\.(gz|xz|zst)/i;
    }

    if ( $volname =~ m/^((base-(\d+)-\S+)\/)?((base)?(vm)?-(\d+)-\S+)$/ ) {
        return ( guest_vtype_for( $class, 'raw', $4 ), $4, $7, $2, $3, $5, 'raw' );
    }
    elsif ( $volname =~ m!^iso/([^/]+$iso_re)$! ) {
        return ( 'iso', $1 );
    }
    elsif ( $volname =~ m!^vztmpl/([^/]+$vztmpl_re)$! ) {
        return ( 'vztmpl', $1 );
    }
    elsif ( $volname =~ m!^rootdir/(\d+)$! ) {
        return ( 'rootdir', $1, $1 );
    }
    elsif ( $volname =~
m!^backup/([^/]+(?:\.(?:tgz|(?:(?:tar|vma)(?:\.(?:${\COMPRESSOR_RE}))?))))$!
      )
    {
        my $fn = $1;
        if ( $fn =~ m/^vzdump-(openvz|lxc|qemu)-(\d+)-.+/ ) {
            return ( 'backup', $fn, $2 );
        }
        return ( 'backup', $fn );
    }

    die "unable to parse joviandss volume name '$volname'\n";
}

sub storage_can_replicate {
    my ( $class, $scfg, $storeid, $format ) = @_;

    return 0;
}

sub volume_has_feature {
    my (
        $class,   $scfg,     $feature, $storeid,
        $volname, $snapname, $running, $opts
    ) = @_;

    my $features = {
        snapshot => {
            base    => 1,
            current => 1,
            snap    => 1
        },
        clone => {
            base    => 1,
            current => 1,
            snap    => 1,
            images  => 1
        },
        template => {
            current => 1
        },
        copy => {
            base    => 1,
            current => 1,
            snap    => 1
        },
        sparseinit => {
            base => {
                raw => 1
            },
            current => {
                raw => 1
            }
        },
        rename => {
            current => {
                raw => 1
            },
        }
    };

    my ( $vtype, $name, $vmid, $basename, $basevmid, $isBase ) =
      $class->parse_volname($volname);

    my $key = undef;
    if ($snapname) {
        $key = 'snap';
    }
    else {
        $key = $isBase ? 'base' : 'current';
    }
    return 1 if $features->{$feature}->{$key};

    return undef;
}

sub get_volume_attribute {
    my ( $class, $scfg, $storeid, $volname, $attribute ) = @_;
    return undef;
}

sub update_volume_attribute {
    my ( $class, $scfg, $storeid, $volname, $attribute, $value ) = @_;
    return undef;
}

sub qemu_blockdev_options {
    my ($class, $scfg, $storeid, $volname, $machine_version, $options) = @_;

    my $ctx      = new_ctx($scfg, $storeid);
    my $snapname = $options->{'snapshot-name'};

    # _path returns a fixed [$path, $vmid, $vtype] arrayref; only the
    # block-device path is needed here.
    my ( $path, $vmid, $vtype ) = @{ _path( $class, $ctx, $volname, $snapname ) };

    my $blockdev = { driver => 'host_device', filename => $path };
    return $blockdev;
}

sub volume_qemu_snapshot_method {
    my ($class, $storeid, $scfg, $volname) = @_;

    return 'storage';
}

sub on_add_hook {
    my ($class, $storeid, $scfg, %sensitive) = @_;
    my $ctx = new_ctx($scfg, $storeid);

    if ( get_create_base_path($ctx) ) {
        my $path = get_path($ctx);
        if (! -d $path) {
            File::Path::make_path($path, { owner => 'root', group => 'root' } );
            chmod 0755, $path;
        }
    }
    # ---------------
    # CHAP validation
    if ( defined( $scfg->{chap_user_name} ) ) {
        OpenEJovianDSS::Common::chap_user_name_validate(
            $scfg->{chap_user_name} );
    }

    if (exists($sensitive{chap_user_password})) {
        if (defined($sensitive{chap_user_password})) {
            OpenEJovianDSS::Common::chap_user_password_validate(
                $sensitive{chap_user_password} );
        }
    }
    if (exists($scfg->{chap_user_password})) {
        if (defined($scfg->{chap_user_password})) {
            OpenEJovianDSS::Common::chap_user_password_validate(
                $scfg->{chap_user_password} );
        }
    }

    if (OpenEJovianDSS::Common::get_chap_enabled($ctx)) {
        my $chap_user_name = $scfg->{chap_user_name};
        if ( !defined($chap_user_name) || length($chap_user_name) == 0 ) {
            die "chap_user_name is required when chap_enabled is set\n";
        }
        if ( !defined($sensitive{chap_user_password}) && !defined($scfg->{chap_user_password}) ) {
            die "chap_user_password is required when chap_enabled is set\n";
        }
    }
    # -----------------

    # -----------------
    # REST API password
    if (exists($sensitive{user_password})) {
        if (defined($sensitive{user_password})) {
            OpenEJovianDSS::Common::password_file_set_password(
                $class->type(), $storeid, $sensitive{user_password});
        }
    }
    if (exists($scfg->{user_password})) {
        if (defined($scfg->{user_password})) {
            OpenEJovianDSS::Common::password_file_set_password(
                $class->type(), $storeid, $scfg->{user_password});
        }
    }
    OpenEJovianDSS::Common::password_file_require_user_password($ctx, $storeid);
    # -----------------

    # -----------------
    # CHAP password
    if (exists($sensitive{chap_user_password})) {
        if (defined($sensitive{chap_user_password})) {
            OpenEJovianDSS::Common::password_file_set_chap_password(
                $class->type(), $storeid, $sensitive{chap_user_password});
        }
    }
    if (exists($scfg->{chap_user_password})) {
        if (defined($scfg->{chap_user_password})) {
            OpenEJovianDSS::Common::password_file_set_chap_password(
                $class->type(), $storeid, $scfg->{chap_user_password});
        }
    }
    # -----------------

    # undef is the correct return value here (same as PVE's base Plugin.pm default).
    # Config.pm only sets $res->{config} = $returned_config if $returned_config,
    # so undef means the 'config' key is simply omitted from the API response —
    # it never becomes JSON null. Only plugins that generate server-side properties
    # (e.g. PBS encryption-key) return a hashref here.
    return undef;
}

sub on_delete_hook {
    my ($class, $storeid, $scfg) = @_;
    my $ctx = new_ctx($scfg, $storeid);

    debugmsg( $ctx, "debug",
        "Delete storage ${storeid} start, removing password file "
      . OpenEJovianDSS::Common::get_password_file_path( $class->type(),
            $storeid ) );
    OpenEJovianDSS::Common::password_file_delete( $class->type(), $storeid );
    debugmsg( $ctx, "debug", "Delete storage ${storeid} done" );
}

sub on_update_hook {
    my ($class, $storeid, $opts_update, %opts_sensitive) = @_;

    my $storage_type = $class->type();

    # Check update
    foreach my $opt ( keys %{ $opts_update } ) {
        if ($opt eq 'chap_user_name') {
            if ( defined( $opts_update->{'chap_user_name'} ) ) {
                OpenEJovianDSS::Common::chap_user_name_validate(
                    $opts_update->{'chap_user_name'} );
            }
        }

        if ($opt eq 'chap_user_password') {
            if ( defined( $opts_update->{'chap_user_password'} ) ) {
                # CHAP user password update
                OpenEJovianDSS::Common::chap_user_password_validate(
                    $opts_update->{'chap_user_password'} );
                OpenEJovianDSS::Common::password_file_set_chap_password(
                    $storage_type, $storeid,
                    $opts_update->{'chap_user_password'} );
            }
        }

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
        if ($opt eq 'chap_user_password') {
            if ( defined( $opts_sensitive{'chap_user_password'} ) ) {
                # CHAP user password update
                OpenEJovianDSS::Common::chap_user_password_validate(
                    $opts_sensitive{'chap_user_password'} );
                OpenEJovianDSS::Common::password_file_set_chap_password(
                    $storage_type, $storeid,
                    $opts_sensitive{'chap_user_password'} );
            } else {
                OpenEJovianDSS::Common::password_file_delete_chap_password(
                    $storage_type, $storeid );
            }
        }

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

    foreach my $opt ( keys %{ $prop_update } ) {

        # CHAP
        if ($opt =~ /^chap_(\w+)/) {

            if ( $opt eq 'chap_user_name' ) {
                if ( defined( $prop_update->{'chap_user_name'} ) ) {
                    OpenEJovianDSS::Common::chap_user_name_validate(
                        $prop_update->{'chap_user_name'} );
                }
            }

            if ( $opt eq 'chap_enabled' ) {
                my $chap_enabled = OpenEJovianDSS::Common::get_chap_enabled($ctx);
                if ( $chap_enabled == 1 ) {
                    # We have to ensure that both chap user password and user name is present
                    # before enabling chap
                    my $chap_user_name_current = OpenEJovianDSS::Common::get_chap_user_name($ctx);
                    if (!defined($chap_user_name_current) || !length($chap_user_name_current)) {
                        die "Both chap_user_name and chap_user_password is required " .
                                "to enable CHAP\n";
                    }

                    my $chap_user_password_was_set = OpenEJovianDSS::Common::check_chap_user_password($ctx);

                    my $chap_user_password_is_set = (exists(  $prop_sensitive->{'chap_user_password'} ) &&
                                                     defined( $prop_sensitive->{'chap_user_password'} ));
                    my $chap_user_password_delete = (
                        grep( { $_ eq 'chap_user_password' } @{ $prop_delete } ) ||
                        ( exists(  $prop_sensitive->{'chap_user_password'} ) &&
                          !defined($prop_sensitive->{'chap_user_password'}) )
                    );

                    my $chap_user_password_check = (
                        $chap_user_password_delete ||
                        !( $chap_user_password_was_set || $chap_user_password_is_set)
                    );
                    if ($chap_user_password_check) {
                        die "Both chap_user_name and chap_user_password is required " .
                                "to enable CHAP\n";
                    }
                 }
            }
        }
    }
}

sub _storage_property_update_apply {
    my($class, $ctx, $prop_update, $prop_delete, $prop_sensitive) = @_;
    return;
}

sub _storage_property_sensitive_check {
    my($class, $ctx, $prop_update, $prop_delete, $prop_sensitive) = @_;

    foreach my $opt ( keys %{ $prop_sensitive } ) {
        if ($opt eq 'chap_user_password') {
            if (! defined( $prop_sensitive->{'chap_user_password'} ) ) {
                if (OpenEJovianDSS::Common::get_chap_enabled($ctx)) {
                    die "CHAP credentials should not be removed " .
                        "with enabled CHAP\n";
                }
            } else {
                OpenEJovianDSS::Common::chap_user_password_validate(
                    $prop_sensitive->{'chap_user_password'} );
            }
        }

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
        if ($opt eq 'chap_user_password') {
            if ( defined( $prop_sensitive->{'chap_user_password'} ) ) {
                # CHAP user password update
                OpenEJovianDSS::Common::password_file_set_chap_password(
                    $class->type(), $ctx->{storeid},
                    $prop_sensitive->{'chap_user_password'} );
            }
        }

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
        # CHAP check
        if ($opt =~ /^chap_user_(\w+)/) {
            # The refusal and the cleanup are both decided by the chap
            # state of the configuration this update produces: removing
            # credentials is refused while chap stays enabled, and the
            # stored chap secret is removed whenever it is not — also
            # when chap_enabled itself is deleted in the same request,
            # so retiring chap never leaves a leftover secret behind.
            if ( OpenEJovianDSS::Common::get_chap_enabled($ctx) == 1 ) {
                die "CHAP credentials should not be removed " .
                    "with enabled CHAP\n";
            }
        }

        # REST API credentials check
        if ($opt =~ /^user_(\w+)/) {
            die "Both user_name and user_password is required and should not be removed\n";
        }
    }
}

sub _storage_property_delete_apply {
    my($class, $ctx, $prop_update, $prop_delete, $prop_sensitive) = @_;

    foreach my $opt (@{ $prop_delete} ) {
        if ($opt eq 'chap_user_password') {
            OpenEJovianDSS::Common::password_file_delete_chap_password(
                $class->type(), $ctx->{storeid} );
            next;
        }
    }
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

    debugmsg( $ctx, "debug", "Update storage ${storeid} done" );
    return undef;
}

1;
