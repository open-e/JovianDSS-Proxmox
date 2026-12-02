#!/usr/bin/perl

# Unit tests for the content types both plugins offer.
#
# Both plugins offer 'vm-vol', 'vm-state' and 'ct-vol' next to their content
# types of today, whatever the version. An older pve-storage uses the list
# only to filter a storage's content, and refuses the three wherever they are
# given. The defaults stay as they are. The iSCSI plugin's activate_storage
# accepts the three too.
#
# This test runs at storage API 15, so it also shows that the three are
# listed below version 17.
#
# See docs/adr/0009-pve-storage-api-v17-support.md,
# impl_plugin_content_types_vm_vol_vm_state_ct_vol_offered.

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
    use constant APIVER => 15;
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

sub keys_of { join( ',', sort keys %{ $_[0] } ) }

# ---------------------------------------------------------------------------
# plugindata
# ---------------------------------------------------------------------------

is( $ISCSI->api(), 15, 'the plugins report 15 here' );

my ( $offered, $default ) = @{ $ISCSI->plugindata()->{content} };
is( keys_of($offered), 'ct-vol,images,none,rootdir,vm-state,vm-vol',
    'iSCSI: offers vm-vol, vm-state and ct-vol below version 17' );
is( keys_of($default), 'images,rootdir', 'iSCSI: the defaults stay images and rootdir' );

( $offered, $default ) = @{ $NFS->plugindata()->{content} };
is( keys_of($offered), 'backup,ct-vol,images,import,iso,rootdir,snippets,vm-state,vm-vol,vztmpl',
    'NFS: offers vm-vol, vm-state and ct-vol below version 17' );
is( keys_of($default), 'images', 'NFS: the default stays images' );

# ---------------------------------------------------------------------------
# The iSCSI plugin's activate_storage
# ---------------------------------------------------------------------------

{
    no strict 'refs';
    no warnings qw(redefine once);
    *{"${ISCSI}::debugmsg"}             = sub { };
    *{"${ISCSI}::store_setup"}          = sub { };
    *{"${ISCSI}::get_create_base_path"} = sub { 0 };
}

sub activate_with {
    my (@types) = @_;
    my $scfg = { pool_name => 'Pool-0', content => { map { $_ => 1 } @types } };
    my $ret  = eval { $ISCSI->activate_storage( 'jdss', $scfg, {} ) };
    return $@ ne '' ? "died: $@" : $ret;
}

is( activate_with($_), 1, "iSCSI: a storage restricted to $_ activates" )
  for qw(vm-vol vm-state ct-vol);
is( activate_with(qw(images rootdir vm-state)), 1, 'iSCSI: a mix with images and rootdir activates' );
is( activate_with(qw(images rootdir)), 1, 'iSCSI: images and rootdir activate, as today' );
is( activate_with('none'), 1, 'iSCSI: a storage with content none activates' );
is( activate_with('iso'), "died: Content type iso is not supported\n",
    'iSCSI: a content type it cannot hold is still refused' );

print "1..$tests\n";
if ($failures) {
    print "FAILED $failures/$tests\n";
    exit 1;
}
print "PASSED $tests/$tests\n";
exit 0;
