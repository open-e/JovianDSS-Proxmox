#!/usr/bin/perl

# Unit tests for the storage API version both plugins report.
#
# Both plugins answer the version of pve-storage where it lies between 9 and
# 17, and 17 above that. So they answer 17 from libpve-storage-perl 9.1.17 on,
# 16 on 9.1.12 to 9.1.16, and the version of pve-storage below that.
#
# PVE::Storage::APIVER is fixed when a plugin compiles, so this test runs
# itself once per version, as a child with TEST_APIVER set. Each child loads
# both plugins and prints what they report. At version 17 it also prints the
# type the iSCSI parser gives a VM state, which is vm-state only once the
# plugin reports 17.
#
# See docs/adr/0009-pve-storage-api-v17-support.md,
# impl_plugin_api_version_17_reported.

use strict;
use warnings;

use FindBin ();
use lib "$FindBin::Bin/..";

my $CHILD;
BEGIN { $CHILD = defined $ENV{TEST_APIVER} }

BEGIN {
    if ($CHILD) {
        $INC{$_} = __FILE__ for qw(
          String/Util.pm Net/IP.pm IO/File.pm PVE/INotify.pm PVE/Tools.pm
          PVE/Cluster.pm PVE/Network.pm PVE/ProcFSTools.pm PVE/JSONSchema.pm
          PVE/Storage.pm PVE/Storage/Plugin.pm PVE/Storage/DirPlugin.pm JSON.pm
        );
    }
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
    use constant APIVER => $ENV{TEST_APIVER} // 0;
    use constant APIAGE => 6;
    sub import { }
}
{
    # A copy of pve-storage 1b20a75, src/PVE/Storage/Plugin.pm:905-913.
    package PVE::Storage::Plugin;
    sub import { }

    sub guest_volume_vtype {
        my ( $class, $format, $name ) = @_;
        return 'images' if $class->can('api') && $class->api() < 17;
        return 'ct-vol' if $format eq 'subvol';
        return 'vm-state' if defined($name) && $name =~ m/^vm-\d+-state-/;
        return 'vm-vol';
    }
}
{
    package PVE::Storage::DirPlugin;
    sub import { }
}

BEGIN {
    if ($CHILD) {
        require "$FindBin::Bin/../OpenEJovianDSSPlugin.pm";
        require "$FindBin::Bin/../OpenEJovianDSSNFSPlugin.pm";
    }
}

if ($CHILD) {
    my $iscsi = PVE::Storage::Custom::OpenEJovianDSSPlugin->api();
    my $nfs   = PVE::Storage::Custom::OpenEJovianDSSNFSPlugin->api();
    my ($state) = PVE::Storage::Custom::OpenEJovianDSSPlugin->parse_volname('vm-100-state-before_upgrade');
    print "$iscsi $nfs $state\n";
    exit 0;
}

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

sub report_at {
    my ($apiver) = @_;
    local $ENV{TEST_APIVER} = $apiver;
    my $out = qx{"$^X" "$0" 2>&1};
    chomp $out;
    return $out;
}

# pve-storage version => what both plugins answer, and the type of a VM state
my @cases = (
    [ 9,  '9 9 images',   'the lowest version both plugins answer' ],
    [ 10, '10 10 images', 'libpve-storage-perl 8.0.0~1, Proxmox VE 8' ],
    [ 12, '12 12 images', 'an API below 15' ],
    [ 15, '15 15 images', 'as today' ],
    [ 16, '16 16 images', 'libpve-storage-perl 9.1.12 to 9.1.16, 16 where 15 was' ],
    [ 17, '17 17 vm-state', 'libpve-storage-perl 9.1.17 and later, and a VM state is vm-state' ],
    [ 18, '17 17 vm-state', 'a later version, answered with 17' ],
    [ 19, '17 17 vm-state', 'a later version, answered with 17' ],
);
for my $case (@cases) {
    my ( $apiver, $want, $what ) = @$case;
    is( report_at($apiver), $want, "pve-storage at $apiver: $what" );
}

print "1..$tests\n";
if ($failures) {
    print "FAILED $failures/$tests\n";
    exit 1;
}
print "PASSED $tests/$tests\n";
exit 0;
