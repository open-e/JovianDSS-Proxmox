#!/usr/bin/perl

# Unit tests for the volume types of the iSCSI plugin.
#
# From storage API 17 the parser answers the guest type of each volume:
# 'vm-state' for a volume named vm-<VMID>-state-<NAME>, and 'vm-vol' for
# every other guest volume. Six other places read that type. Each now
# compares it through guest_vtype_is, and takes the branch it takes today
# for 'images' for every guest type.
#
# The plugin reports at most the version it implements, so the parser tests
# use subclasses that report 17 and 15. The place tests replace the first
# call of each branch with a marker: GUEST for the branch of a guest volume,
# OTHER for the branch of any other type.
#
# See docs/adr/0009-pve-storage-api-v17-support.md,
# impl_plugin_iscsi_guest_volume_type_reported.

use strict;
use warnings;

use FindBin ();
use lib "$FindBin::Bin/..";

BEGIN {
    $INC{'String/Util.pm'}        = __FILE__;
    $INC{'PVE/INotify.pm'}        = __FILE__;
    $INC{'PVE/Tools.pm'}          = __FILE__;
    $INC{'PVE/Cluster.pm'}        = __FILE__;
    $INC{'PVE/Storage.pm'}        = __FILE__;
    $INC{'PVE/Storage/Plugin.pm'} = __FILE__;
    $INC{'JSON.pm'}               = __FILE__;
}
{
    # Imported but unused on the paths under test.
    package String::Util;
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
    package PVE::Tools;
    our $IPV4RE = qr/\d+\.\d+\.\d+\.\d+/;
    our $IPV6RE = qr/[0-9a-fA-F:]+/;

    sub run_command       { die "unexpected run_command in this suite\n" }
    sub file_set_contents { }
    sub run_with_timeout  { my ( $t, $code, @a ) = @_; return $code->(@a) }

    sub import {
        my $caller = caller;
        no strict 'refs';
        no warnings 'once';
        *{"${caller}::run_command"}       = \&run_command;
        *{"${caller}::file_set_contents"} = \&file_set_contents;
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
    # The base plugin as libpve-storage-perl 9.1.17 has it: a copy of
    # pve-storage 1b20a75, src/PVE/Storage/Plugin.pm:905-913, and the other
    # branch of each place as the marker OTHER.
    package PVE::Storage::Plugin;
    sub import { }

    sub guest_volume_vtype {
        my ( $class, $format, $name ) = @_;
        return 'images' if $class->can('api') && $class->api() < 17;
        return 'ct-vol' if $format eq 'subvol';
        return 'vm-state' if defined($name) && $name =~ m/^vm-\d+-state-/;
        return 'vm-vol';
    }

    sub filesystem_path    { die "OTHER\n" }
    sub free_image         { die "OTHER\n" }
    sub volume_size_info   { die "OTHER\n" }
    sub read_common_header { die "GUEST\n" }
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
BEGIN { require "$FindBin::Bin/../OpenEJovianDSSPlugin.pm"; }

my $PLUGIN = 'PVE::Storage::Custom::OpenEJovianDSSPlugin';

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

sub list_is {
    my ( $got, $want, $desc ) = @_;
    my $g = join( ',', map { $_ // 'undef' } @$got );
    my $w = join( ',', map { $_ // 'undef' } @$want );
    is( $g, $w, $desc );
}

{
    package Test::Iscsi17;
    our @ISA = ('PVE::Storage::Custom::OpenEJovianDSSPlugin');
    sub api { 17 }
}
{
    package Test::Iscsi15;
    our @ISA = ('PVE::Storage::Custom::OpenEJovianDSSPlugin');
    sub api { 15 }
}

# ---------------------------------------------------------------------------
# parse_volname
# ---------------------------------------------------------------------------

list_is( [ ( Test::Iscsi17->parse_volname('vm-100-disk-0') )[ 0 .. 2 ] ],
    [ 'vm-vol', 'vm-100-disk-0', 100 ], 'version 17: a VM disk is vm-vol' );
list_is( [ ( Test::Iscsi17->parse_volname('vm-100-state-before_upgrade') )[ 0 .. 2 ] ],
    [ 'vm-state', 'vm-100-state-before_upgrade', 100 ], 'version 17: a VM state is vm-state' );
list_is( [ ( Test::Iscsi17->parse_volname('base-100-disk-0') )[ 0 .. 2 ] ],
    [ 'vm-vol', 'base-100-disk-0', 100 ], 'version 17: a template disk is vm-vol' );
list_is( [ Test::Iscsi17->parse_volname('base-101-disk-0/vm-102-disk-1') ],
    [ 'vm-vol', 'vm-102-disk-1', 102, 'base-101-disk-0', 101, undef, 'raw' ],
    'version 17: a linked clone keeps its base fields' );
is( ( Test::Iscsi17->parse_volname('rootdir/105') )[0], 'rootdir',
    'version 17: rootdir/<vmid> stays rootdir' );
is( ( Test::Iscsi17->parse_volname('iso/install.iso') )[0], 'iso',
    'version 17: an ISO stays iso' );
is( ( Test::Iscsi15->parse_volname('vm-100-state-before_upgrade') )[0], 'images',
    'version 15: a VM state is images, as today' );
is( ( Test::Iscsi15->parse_volname('vm-100-disk-0') )[0], 'images',
    'version 15: a VM disk is images, as today' );

# ---------------------------------------------------------------------------
# The six places
# ---------------------------------------------------------------------------

our $VTYPE;
{
    package Test::IscsiTyped;
    our @ISA = ('PVE::Storage::Custom::OpenEJovianDSSPlugin');
    sub parse_volname {
        return ( $main::VTYPE, 'vm-100-disk-0', 100, undef, undef, undef, 'raw' );
    }
}

{
    no strict 'refs';
    no warnings qw(redefine once);
    *{"${PLUGIN}::debugmsg"}          = sub { };
    *{"${PLUGIN}::get_pool"}          = sub { 'Pool-0' };
    *{"${PLUGIN}::get_target_prefix"} = sub { 'iqn.2025-04.proxmox.joviandss.iscsi:' };
}

# Runs $code with the plugin's functions of %stubs replaced, and answers the
# marker it died with, or its return value.
sub branch_of {
    my ( $vtype, $stubs, $code ) = @_;
    local $VTYPE = $vtype;
    no strict 'refs';
    no warnings 'redefine';
    my %saved = map { $_ => \&{"${PLUGIN}::$_"} } keys %$stubs;
    *{"${PLUGIN}::$_"} = $stubs->{$_} for keys %$stubs;
    my $ret = eval { $code->() };
    my $err = $@;
    *{"${PLUGIN}::$_"} = $saved{$_} for keys %saved;
    return $err =~ /^(GUEST|OTHER)$/m ? $1 : $err ne '' ? "died: $err" : "returned " . ( $ret // 'undef' );
}

my $GUEST = sub { die "GUEST\n" };
my $ctx   = { scfg => { pool_name => 'Pool-0' }, storeid => 'jdss' };
my $scfg  = { pool_name => 'Pool-0' };

my %places = (
    '_path' => [
        { lun_record_local_get_info_list => $GUEST },
        sub { PVE::Storage::Custom::OpenEJovianDSSPlugin::_path( 'Test::IscsiTyped', $ctx, 'vm-100-disk-0', undef ) },
        'OTHER',
    ],
    'volume_import' => [
        {},
        sub { Test::IscsiTyped->volume_import( $scfg, 'jdss', undef, 'vm-100-disk-0', 'raw+size', undef, undef, 0, 0 ) },
        "died: cannot import volume type '%s'\n",
    ],
    '_free_image' => [
        { get_vm_target_group_name => $GUEST },
        sub { PVE::Storage::Custom::OpenEJovianDSSPlugin::_free_image( 'Test::IscsiTyped', $ctx, 'vm-100-disk-0', 0, 'raw' ) },
        'OTHER',
    ],
    'volume_size_info' => [
        { joviandss_cmd => $GUEST },
        sub { Test::IscsiTyped->volume_size_info( $scfg, 'jdss', 'vm-100-disk-0', 5 ) },
        'OTHER',
    ],
    '_activate_volume' => [
        { lun_record_local_get_info_list => $GUEST },
        sub { PVE::Storage::Custom::OpenEJovianDSSPlugin::_activate_volume( 'Test::IscsiTyped', $ctx, 'vm-100-disk-0', undef, {} ) },
        'returned 0',
    ],
    '_deactivate_volume' => [
        { get_vm_target_group_name => sub { 'tg' }, volume_deactivate => $GUEST },
        sub { PVE::Storage::Custom::OpenEJovianDSSPlugin::_deactivate_volume( 'Test::IscsiTyped', $ctx, 'vm-100-disk-0', undef, {} ) },
        'returned 0',
    ],
);

for my $place ( sort keys %places ) {
    my ( $stubs, $code, $other ) = @{ $places{$place} };
    for my $vtype (qw(images vm-vol vm-state ct-vol)) {
        is( branch_of( $vtype, $stubs, $code ), 'GUEST',
            "$place: a $vtype volume takes the branch of a guest volume" );
    }
    for my $vtype (qw(rootdir iso)) {
        my $want = $other =~ /%s/ ? sprintf( $other, $vtype ) : $other;
        is( branch_of( $vtype, $stubs, $code ), $want,
            "$place: a $vtype volume takes the other branch, as today" );
    }
}

# ---------------------------------------------------------------------------
# No type is compared with an images literal outside the helpers
# ---------------------------------------------------------------------------

my @compares;
for my $file (qw(OpenEJovianDSSPlugin.pm OpenEJovianDSSNFSPlugin.pm),
    glob("$FindBin::Bin/../OpenEJovianDSS/*.pm"))
{
    my $path = $file =~ m{/} ? $file : "$FindBin::Bin/../$file";
    open( my $fh, '<', $path ) or die "open $path: $!\n";
    while ( my $line = <$fh> ) {
        next if $line =~ /^\s*#/;
        push @compares, ( $path =~ s{.*/}{}r ) . ": " . ( $line =~ s/^\s+|\s+$//gr )
          if $line =~ /(?:eq|ne|cmp)\s*['"]images['"]|['"]images['"]\s*(?:eq|ne|cmp)/;
    }
    close $fh;
}
list_is( [ sort @compares ],
    [ q~Common.pm: return $vtype eq 'images' ? 1 : 0;~,
      q~OpenEJovianDSSPlugin.pm: if ( 'images' ne "${fmt}" ) {~ ],
    'only the helper and the format check of _alloc_image compare with images' );

print "1..$tests\n";
if ($failures) {
    print "FAILED $failures/$tests\n";
    exit 1;
}
print "PASSED $tests/$tests\n";
exit 0;
