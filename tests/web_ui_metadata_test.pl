#!/usr/bin/perl

# Unit tests for what both plugins tell the web UI about their properties.
#
# The plugin metadata of both storage types carries a display name, the title
# of each of the 40 properties the plugins declare, and which options the
# dialog shows under Advanced or leaves out. The expected values below are
# those of Table 12 of the ADR (column Title for the titles, column Shown for
# the flags). The schemas of delete_timeout, luns_per_target, control_port and
# data_port have the type integer, delete_timeout gives the default and the
# limit that the code applies, and ssl_cert_verify has the default 1.
#
# See docs/adr/0009-pve-storage-api-v17-support.md,
# impl_plugin_web_ui_metadata_display_name_titles_advanced, and its
# Appendix section UI-Options (Table 12).

use strict;
use warnings;

use FindBin ();
use lib "$FindBin::Bin/..";

BEGIN {
    $INC{$_} = __FILE__ for qw(
      String/Util.pm Net/IP.pm IO/File.pm PVE/INotify.pm PVE/Tools.pm
      PVE/Cluster.pm PVE/Network.pm PVE/ProcFSTools.pm PVE/JSONSchema.pm
      PVE/Storage.pm PVE/Storage/Plugin.pm PVE/Storage/DirPlugin.pm JSON.pm
    );
}
{
    # Imported but unused on the paths under test.
    package String::Util;
    sub import { }
}
{
    package Net::IP;
    sub import { }
}
{
    package PVE::INotify;
    sub import   { }
    sub nodename { 'testnode' }
}
{
    package PVE::Cluster;
    sub import { }
}
{
    package PVE::Network;
    sub import { }
}
{
    package PVE::ProcFSTools;
    sub import { }
}
{
    package PVE::JSONSchema;
    sub get_standard_option { return {} }

    sub import {
        my $caller = caller;
        no strict 'refs';
        *{"${caller}::get_standard_option"} = \&get_standard_option;
    }
}
{
    package PVE::Tools;
    our $IPV4RE = qr/\d+\.\d+\.\d+\.\d+/;
    our $IPV6RE = qr/[0-9a-fA-F:]+/;

    sub run_command       { die "unexpected run_command in this suite\n" }
    sub file_set_contents { }
    sub file_get_contents { '' }

    sub import {
        my $caller = caller;
        no strict 'refs';
        no warnings 'once';
        *{"${caller}::run_command"}       = \&run_command;
        *{"${caller}::file_set_contents"} = \&file_set_contents;
        *{"${caller}::file_get_contents"} = \&file_get_contents;
        ${"${caller}::IPV4RE"}            = $IPV4RE;
        ${"${caller}::IPV6RE"}            = $IPV6RE;
    }
}
{
    package JSON;
    use JSON::PP ();

    sub import {
        my $caller = caller;
        no strict 'refs';
        *{"${caller}::decode_json"} = \&JSON::PP::decode_json;
        *{"${caller}::from_json"}   = \&JSON::PP::decode_json;
        *{"${caller}::to_json"}     = \&JSON::PP::encode_json;
    }
}
{
    package PVE::Storage;
    use constant APIVER => 17;
    use constant APIAGE => 6;
    sub import { }
}
{
    package PVE::Storage::Plugin;
    sub import { }
}
{
    package PVE::Storage::DirPlugin;
    sub import { }
}

BEGIN {
    require "$FindBin::Bin/../OpenEJovianDSSPlugin.pm";
    require "$FindBin::Bin/../OpenEJovianDSSNFSPlugin.pm";
}

my $ISCSI = 'PVE::Storage::Custom::OpenEJovianDSSPlugin';
my $NFS   = 'PVE::Storage::Custom::OpenEJovianDSSNFSPlugin';

# ---------------------------------------------------------------------------
# Table 12
# ---------------------------------------------------------------------------

my %TITLE = (
    block_size                             => 'Block Size',
    chap_enabled                           => 'CHAP Authentication',
    chap_user_name                         => 'CHAP User',
    chap_user_password                     => 'CHAP Password',
    cluster_prefix                         => 'Cluster Prefix',
    config                                 => 'jdssc Config File',
    control_addresses                      => 'Control Addresses',
    control_port                           => 'Control Port',
    data_addresses                         => 'Data Addresses',
    data_copy_bs                           => 'Copy Block Size',
    data_port                              => 'Data Port',
    debug                                  => 'Debug Logging',
    delete_timeout                         => 'Delete Timeout',
    jdssc_general_lock_acquire_timeout     => 'General Lock Wait',
    jdssc_general_lock_hold_timeout        => 'General Lock Hold Limit',
    jdssc_general_lock_path                => 'General Lock Directory',
    jdssc_general_lock_type                => 'General Lock Scope',
    jdssc_info_lock_acquire_timeout        => 'Info Lock Wait',
    jdssc_info_lock_hold_timeout           => 'Info Lock Hold Limit',
    jdssc_info_lock_path                   => 'Info Lock Directory',
    jdssc_info_lock_type                   => 'Info Lock Scope',
    jdssc_rest_connect_timeout             => 'REST Connect Timeout',
    jdssc_rest_read_timeout                => 'REST Read Timeout',
    jdssc_rest_request_send_cycle_attempts => 'REST Retry Rounds',
    jdssc_rest_request_send_cycle_delay    => 'REST Retry Delay',
    jdssc_rest_send_retry_on_decode_error_attempts => 'REST Resends on Bad Reply',
    jdssc_timeout                          => 'jdssc Timeout',
    log_file                               => 'Log File',
    luns_per_target                        => 'LUNs per Target',
    multipath                              => 'Multipath',
    multipath_lock_acquire_timeout         => 'Multipath Lock Wait',
    multipath_lock_hold_timeout            => 'Multipath Lock Hold Limit',
    multipath_lock_path                    => 'Multipath Lock Directory',
    multipath_lock_type                    => 'Multipath Lock Scope',
    pool_name                              => 'Pool',
    ssl_cert_verify                        => 'Verify TLS Certificate',
    target_prefix                          => 'Target Prefix',
    thin_provisioning                      => 'Thin Provisioning',
    user_name                              => 'REST User',
    user_password                          => 'REST Password',
);

my %FLAGGED = (
    iSCSI => {
        hidden => [ qw(
            config create-subdirs delete_timeout
            jdssc_general_lock_acquire_timeout
            jdssc_general_lock_hold_timeout jdssc_general_lock_path
            jdssc_general_lock_type jdssc_info_lock_acquire_timeout
            jdssc_info_lock_hold_timeout jdssc_info_lock_path
            jdssc_info_lock_type jdssc_rest_connect_timeout
            jdssc_rest_read_timeout jdssc_rest_request_send_cycle_attempts
            jdssc_rest_request_send_cycle_delay
            jdssc_rest_send_retry_on_decode_error_attempts jdssc_timeout
            multipath_lock_acquire_timeout multipath_lock_hold_timeout
            multipath_lock_path multipath_lock_type
        ) ],
        advanced => [ qw(
            block_size cluster_prefix content-dirs control_port data_copy_bs
            data_port debug log_file luns_per_target
        ) ],
    },
    NFS => {
        hidden => [ qw(
            jdssc_general_lock_acquire_timeout
            jdssc_general_lock_hold_timeout jdssc_general_lock_path
            jdssc_general_lock_type jdssc_info_lock_acquire_timeout
            jdssc_info_lock_hold_timeout jdssc_info_lock_path
            jdssc_info_lock_type jdssc_rest_connect_timeout
            jdssc_rest_read_timeout jdssc_rest_request_send_cycle_attempts
            jdssc_rest_request_send_cycle_delay
            jdssc_rest_send_retry_on_decode_error_attempts server
        ) ],
        advanced => [ qw(
            bwlimit control_port debug log_file
        ) ],
    },
);

# ---------------------------------------------------------------------------
# Test harness
# ---------------------------------------------------------------------------

my ( $tests, $failures ) = ( 0, 0 );

sub ok {
    my ( $cond, $desc ) = @_;
    $tests++;
    if ($cond) {
        print "ok $tests - $desc\n";
        return 1;
    }
    $failures++;
    print "not ok $tests - $desc\n";
    return 0;
}

sub is {
    my ( $got, $want, $desc ) = @_;
    my $pass = ( !defined $got && !defined $want )
      || ( defined $got && defined $want && $got eq $want );
    ok( $pass, $desc ) or print "#   got: '" . ( $got // 'undef' ) . "', want: '" . ( $want // 'undef' ) . "'\n";
}

# ---------------------------------------------------------------------------
# Display name, and the advanced and hidden flags
# ---------------------------------------------------------------------------

for my $case ( [ 'iSCSI', $ISCSI, 'Open-E JovianDSS iSCSI' ], [ 'NFS', $NFS, 'Open-E JovianDSS NFS' ] ) {
    my ( $label, $plugin, $name ) = @$case;
    my $pd      = $plugin->plugindata();
    my $options = $plugin->options();
    is( $pd->{meta}{'display-name'}, $name, "$label: display name" );
    for my $kind (qw(hidden advanced)) {
        my $flags = $pd->{"$kind-properties"};
        is( ref($flags), 'HASH', "$label: $kind-properties is a hash, as pve-storage needs" );
        is( join( ' ', sort keys %{ $flags // {} } ), join( ' ', @{ $FLAGGED{$label}{$kind} } ),
            "$label: the $kind options are those of Table 12" );
        my @foreign = grep { !exists $options->{$_} } keys %{ $flags // {} };
        is( "@foreign", '', "$label: every $kind option is one of its options()" );
    }
}

# ---------------------------------------------------------------------------
# Titles and schemas
# ---------------------------------------------------------------------------

my $props = $ISCSI->properties();
is( scalar( keys %$props ), 40, 'the plugins declare 40 properties' );
for my $name ( sort keys %TITLE ) {
    is( $props->{$name}{title}, $TITLE{$name}, "title of $name" );
}
is( scalar( keys %{ $NFS->properties() } ), 0, 'the NFS plugin uses the declarations of the iSCSI plugin' );

for my $name (qw(delete_timeout luns_per_target control_port data_port)) {
    is( $props->{$name}{type}, 'integer', "$name has the type integer" );
}
is( $props->{delete_timeout}{default}, 117, 'delete_timeout has the default 117, the limit of every jdssc call' );
ok( $props->{delete_timeout}{description} =~ /117 seconds/, 'delete_timeout names the limit of every jdssc call' );
ok( !exists $props->{delete_timeout}{maximum}, 'delete_timeout has no maximum, so a stored 600 still loads' );
is( $props->{$_}{minimum}, 1, "$_ is at least 1" ) for qw(delete_timeout luns_per_target control_port data_port);
is( $props->{$_}{maximum}, 65535, "$_ is a TCP port" ) for qw(control_port data_port);
is( $props->{ssl_cert_verify}{default}, 1, 'ssl_cert_verify has the default the code applies, 1' );

is( join( ' ', sort keys %{ $ISCSI->plugindata()->{'sensitive-properties'} } ), 'chap_user_password user_password',
    'iSCSI: the sensitive properties are as today' );
is( join( ' ', sort keys %{ $NFS->plugindata()->{'sensitive-properties'} } ), 'user_password',
    'NFS: the sensitive property is as today' );

print "1..$tests\n";
if ($failures) {
    print "FAILED $failures/$tests\n";
    exit 1;
}
print "PASSED $tests/$tests\n";
exit 0;
