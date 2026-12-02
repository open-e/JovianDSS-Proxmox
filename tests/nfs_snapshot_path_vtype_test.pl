#!/usr/bin/perl

# Unit tests for the NFS plugin's two places that turn a volume type into a
# directory: the path of a volume inside its mounted snapshot
# (volume_snapshot_mount_private_path), and the diagnostic of a rollback
# that finds no snapshot file (_volume_snapshot_rollback).
#
# From storage API 17 the inherited parser answers 'vm-vol', 'vm-state' or
# 'ct-vol' for a guest volume. pve-storage's table of directories by content
# type has none of them. Both places now treat every guest type as 'images',
# as pve-storage's get_subdir does.
#
# See docs/adr/0009-pve-storage-api-v17-support.md,
# impl_plugin_nfs_snapshot_paths_guest_volume_type_normalised.

use strict;
use warnings;

use File::Path ();
use File::Temp ();
use FindBin ();
use lib "$FindBin::Bin/..";

BEGIN {
    $INC{'String/Util.pm'}           = __FILE__;
    $INC{'Net/IP.pm'}                = __FILE__;
    $INC{'IO/File.pm'}               = __FILE__;
    $INC{'PVE/INotify.pm'}           = __FILE__;
    $INC{'PVE/Tools.pm'}             = __FILE__;
    $INC{'PVE/Cluster.pm'}           = __FILE__;
    $INC{'PVE/Network.pm'}           = __FILE__;
    $INC{'PVE/ProcFSTools.pm'}       = __FILE__;
    $INC{'PVE/JSONSchema.pm'}        = __FILE__;
    $INC{'PVE/Storage.pm'}           = __FILE__;
    $INC{'PVE/Storage/Plugin.pm'}    = __FILE__;
    $INC{'PVE/Storage/DirPlugin.pm'} = __FILE__;
    $INC{'JSON.pm'}                  = __FILE__;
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
    package IO::File;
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
    sub run_with_timeout  { my ( $t, $code, @a ) = @_; return $code->(@a) }

    sub import {
        my $caller = caller;
        no strict 'refs';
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
    # A copy of pve-storage 1b20a75, src/PVE/Storage/Plugin.pm:1052-1063,
    # and a volume path as the base plugin gives it.
    package PVE::Storage::Plugin;
    sub import { }

    sub get_vtype_subdirs {
        return {
            images   => 'images',
            rootdir  => 'private',
            iso      => 'template/iso',
            vztmpl   => 'template/cache',
            backup   => 'dump',
            snippets => 'snippets',
            import   => 'import',
        };
    }

    sub filesystem_path {
        my ( $class, $scfg, $volname ) = @_;
        return "$scfg->{path}/images/$volname";
    }
}
{
    package PVE::Storage::DirPlugin;
    sub import { }
}
{
    # A copy of pve-storage 1b20a75, src/PVE/Storage/Common.pm:165-167.
    package PVE::Storage::Common;
    sub is_guest_vtype {
        my ($vtype) = @_;
        return $vtype eq 'images'
          || $vtype eq 'vm-vol'
          || $vtype eq 'vm-state'
          || $vtype eq 'ct-vol';
    }
}

# The plugin lives at the repo root but declares a PVE::Storage::Custom::
# package, so it is loaded by path rather than by module name.
BEGIN { require "$FindBin::Bin/../OpenEJovianDSSNFSPlugin.pm"; }

my $PLUGIN = 'PVE::Storage::Custom::OpenEJovianDSSNFSPlugin';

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

sub like {
    my ( $got, $re, $desc ) = @_;
    ok( defined $got && $got =~ $re, $desc ) or print "#   got: '" . ( $got // 'undef' ) . "'\n";
}

# ---------------------------------------------------------------------------
# volume_snapshot_mount_private_path
# ---------------------------------------------------------------------------

my $NAME = 'vm-100-disk-0.raw';
my $SNAP = 'before_upgrade';
my $TODAY = "private/mounts/100/$NAME/$SNAP/images/100/$NAME";

for my $vtype (qw(images vm-vol vm-state ct-vol)) {
    my $path = eval { $PLUGIN->volume_snapshot_mount_private_path( {}, $vtype, 100, $NAME, $SNAP ) };
    is( $path // "died: $@", $TODAY, "snapshot path of a $vtype volume is under images, as today" );
}

my $dirs = { 'content-dirs' => { images => 'vmdisks' } };
for my $vtype (qw(images vm-vol vm-state ct-vol)) {
    my $path = eval { $PLUGIN->volume_snapshot_mount_private_path( $dirs, $vtype, 100, $NAME, $SNAP ) };
    is( $path // "died: $@", "private/mounts/100/$NAME/$SNAP/vmdisks/100/$NAME",
        "snapshot path of a $vtype volume follows the images entry of content-dirs" );
}

is( $PLUGIN->volume_snapshot_mount_private_path( {}, 'rootdir', 105, 'subvol-105-disk-0', $SNAP ),
    "private/mounts/105/subvol-105-disk-0/$SNAP/private/105/subvol-105-disk-0",
    'rootdir keeps its own directory, private' );

eval { $PLUGIN->volume_snapshot_mount_private_path( {}, 'no-such-type', 100, $NAME, $SNAP ) };
like( $@, qr/^unknown vtype 'no-such-type'/, 'a type neither guest nor in the table still dies' );

# ---------------------------------------------------------------------------
# The diagnostic of a rollback that finds no snapshot file
# ---------------------------------------------------------------------------

my @LOG;
{
    no warnings qw(redefine once);
    *OpenEJovianDSS::Common::debugmsg = sub { my ( $ctx, $level, $msg ) = @_; push @LOG, $msg };
    *OpenEJovianDSS::NFSCommon::pool_name_get       = sub { 'Pool-0' };
    *OpenEJovianDSS::NFSCommon::dataset_name_get    = sub { 'ds' };
    *OpenEJovianDSS::NFSCommon::snapshot_publish    = sub { '/Pools/Pool-0/clone' };
    *OpenEJovianDSS::NFSCommon::snapshot_unpublish  = sub { };
    *OpenEJovianDSS::NFSCommon::snapshot_deactivate = sub { };
}

# The mount of the snapshot: a directory with images/100, and no file in it.
my $tmp     = File::Temp::tempdir( CLEANUP => 1 );
my $snapmnt = "$tmp/snapmnt";
File::Path::make_path("$snapmnt/images/100");
{
    no warnings qw(redefine once);
    *OpenEJovianDSS::NFSCommon::snapshot_activate = sub { $snapmnt };
}

# A plugin whose parser answers a chosen type. Test::NFSNoLookup also skips
# the snapshot lookup, which dies on a type that is not in the table, so that
# the diagnostic itself meets such a type.
our $VTYPE;
{
    package Test::NFS;
    our @ISA = ('PVE::Storage::Custom::OpenEJovianDSSNFSPlugin');
    sub parse_volname {
        my ( $class, $volname ) = @_;
        return ( $main::VTYPE, $NAME, 100, undef, undef, undef, 'raw' );
    }
}
{
    package Test::NFSNoLookup;
    our @ISA = ('Test::NFS');
    sub volume_snapshot_mount_private_path { "private/mounts/100/$NAME/$SNAP/x/100/$NAME" }
}

sub diagnostic_for {
    my ( $class, $vtype ) = @_;
    local $VTYPE = $vtype;
    @LOG = ();
    my $ctx = { scfg => { path => "$tmp/storage" }, storeid => 'jnfs' };
    eval {
        PVE::Storage::Custom::OpenEJovianDSSNFSPlugin::_volume_snapshot_rollback(
            $class, $ctx, "100/$NAME", $SNAP );
    };
    my ($report) = grep { /diagnostic report/ } @LOG;
    return ( $@, $report );
}

for my $vtype (qw(images vm-vol vm-state ct-vol)) {
    my ( $err, $report ) = diagnostic_for( 'Test::NFS', $vtype );
    like( $err, qr/Unable to identify volume/, "rollback of a $vtype volume without a file still fails" );
    like( $report, qr/subdir 'images': '\Q$snapmnt\E\/images' \[EXISTS\]/,
        "the diagnostic of a $vtype volume walks images" );
    like( $report, qr/vmid dir 'images\/100': '\Q$snapmnt\E\/images\/100' \[EXISTS\]/,
        "the diagnostic of a $vtype volume walks images/100" );
}

my ( $err, $report ) = diagnostic_for( 'Test::NFSNoLookup', 'no-such-type' );
like( $report, qr/subdir 'no-such-type'/,
    'the diagnostic falls back to the name of a type that is not in the table' );

# A path lookup that dies after the clone is shared and mounted: the clone is
# unmounted and unpublished before the rollback reports the error.
my @CLEANUP;
{
    no warnings qw(redefine once);
    *OpenEJovianDSS::NFSCommon::snapshot_deactivate = sub { push @CLEANUP, 'deactivate' };
    *OpenEJovianDSS::NFSCommon::snapshot_unpublish  = sub { push @CLEANUP, 'unpublish' };
}
{
    package Test::NFSPathDies;
    our @ISA = ('Test::NFS');
    sub volume_snapshot_mount_private_path { die "path lookup failed\n" }
}
my ($path_err) = diagnostic_for( 'Test::NFSPathDies', 'vm-vol' );
like( $path_err, qr/path lookup failed/, 'a rollback whose path lookup dies reports that error' );
is( "@CLEANUP", 'deactivate unpublish', 'the clone of the snapshot is unmounted and unpublished' );

print "1..$tests\n";
if ($failures) {
    print "FAILED $failures/$tests\n";
    exit 1;
}
print "PASSED $tests/$tests\n";
exit 0;
