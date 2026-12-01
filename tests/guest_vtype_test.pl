#!/usr/bin/perl

# Unit tests for the guest volume type helpers of OpenEJovianDSS::Common.
#
# From storage API 17 (libpve-storage-perl 9.1.17) a guest volume has the
# type 'vm-vol', 'vm-state' or 'ct-vol' where it had 'images' before.
# guest_vtype_is() says whether a type is a guest type, and
# guest_vtype_for() gives a guest volume its type. Each asks pve-storage
# where pve-storage has the function, and otherwise answers as an older
# pve-storage expects.
#
# The first half runs with no pve-storage helper, as below 9.1.17. The second
# half defines copies of the 9.1.17 helpers and checks that both follow them.
#
# See docs/adr/0009-pve-storage-api-v17-support.md,
# impl_plugin_common_guest_volume_type_helpers.

use strict;
use warnings;

use FindBin ();
use lib "$FindBin::Bin/..";

BEGIN {
    $INC{'String/Util.pm'} = __FILE__;
    $INC{'PVE/INotify.pm'} = __FILE__;
    $INC{'PVE/Tools.pm'}   = __FILE__;
    $INC{'JSON.pm'}        = __FILE__;
}
{
    package String::Util;
    sub import { }
}
{
    package PVE::INotify;
    sub import   { }
    sub nodename { 'testnode' }
}
{
    package PVE::Tools;
    sub import {
        my $caller = caller;
        no strict 'refs';
        *{"${caller}::run_command"}       = sub { die "unexpected run_command\n" };
        *{"${caller}::file_set_contents"} = sub { die "unexpected file_set_contents\n" };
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

use OpenEJovianDSS::Common qw(guest_vtype_is guest_vtype_for);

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

# A plugin class without guest_volume_vtype, as below pve-storage 9.1.17.
{
    package Test::OldPlugin;
    sub api { 15 }
}

# ---------------------------------------------------------------------------
# Below libpve-storage-perl 9.1.17: neither pve-storage helper exists
# ---------------------------------------------------------------------------

ok( !defined(&PVE::Storage::Common::is_guest_vtype),
    'old: pve-storage has no is_guest_vtype' );
is( guest_vtype_is('images'), 1, 'old: images is a guest type' );
is( guest_vtype_is($_), 0, "old: $_ is not a guest type" )
  for qw(vm-vol vm-state ct-vol rootdir iso vztmpl backup);
is( guest_vtype_is(undef), 0, 'old: an undefined type is not a guest type' );

my $type = eval { guest_vtype_for( 'Test::OldPlugin', 'raw', 'vm-100-state-snap1' ) };
is( $@, '', 'old: guest_vtype_for calls no missing method' );
is( $type, 'images', 'old: a VM state is images' );
is( guest_vtype_for( 'Test::OldPlugin', 'raw', 'vm-100-disk-0' ), 'images',
    'old: a VM disk is images' );

# ---------------------------------------------------------------------------
# libpve-storage-perl 9.1.17 and later: copies of its helpers
# (pve-storage src/PVE/Storage/Common.pm:165-167,
#  src/PVE/Storage/Plugin.pm:905-913)
# ---------------------------------------------------------------------------

{
    no warnings 'once';
    *PVE::Storage::Common::is_guest_vtype = sub {
        my ($vtype) = @_;
        return $vtype eq 'images'
          || $vtype eq 'vm-vol'
          || $vtype eq 'vm-state'
          || $vtype eq 'ct-vol';
    };
}
{
    package Test::BasePlugin;
    sub guest_volume_vtype {
        my ( $class, $format, $name ) = @_;
        return 'images' if $class->can('api') && $class->api() < 17;
        return 'ct-vol' if $format eq 'subvol';
        return 'vm-state' if defined($name) && $name =~ m/^vm-\d+-state-/;
        return 'vm-vol';
    }
}
{
    package Test::Plugin17;
    our @ISA = ('Test::BasePlugin');
    sub api { 17 }
}
{
    package Test::Plugin15;
    our @ISA = ('Test::BasePlugin');
    sub api { 15 }
}

is( guest_vtype_is($_), 1, "new: $_ is a guest type" )
  for qw(images vm-vol vm-state ct-vol);
is( guest_vtype_is($_), 0, "new: $_ is not a guest type" )
  for qw(rootdir iso vztmpl backup);
is( guest_vtype_is(undef), 0, 'new: an undefined type is not a guest type' );

is( guest_vtype_for( 'Test::Plugin17', 'raw', 'vm-100-state-snap1' ), 'vm-state',
    'new, version 17: a VM state is vm-state' );
is( guest_vtype_for( 'Test::Plugin17', 'raw', 'vm-100-disk-0' ), 'vm-vol',
    'new, version 17: a VM disk is vm-vol' );
is( guest_vtype_for( 'Test::Plugin17', 'raw', 'base-100-disk-0' ), 'vm-vol',
    'new, version 17: a template disk is vm-vol' );
is( guest_vtype_for( 'Test::Plugin17', 'subvol', 'subvol-105-disk-0' ), 'ct-vol',
    'new, version 17: a subvolume is ct-vol' );
is( guest_vtype_for( 'Test::Plugin15', 'raw', 'vm-100-state-snap1' ), 'images',
    'new, version 15: pve-storage answers images to a plugin below 17' );

print "1..$tests\n";
if ($failures) {
    print "FAILED $failures/$tests\n";
    exit 1;
}
print "PASSED $tests/$tests\n";
exit 0;
