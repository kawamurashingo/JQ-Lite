#!/usr/bin/env perl
use strict;
use warnings;
use Digest::SHA ();
use File::Copy qw(copy);
use File::Basename qw(dirname);
use File::Path qw(make_path);
use FindBin;

# Run on the build host, never on the target. The private lib directory
# travels with the executable and must not be installed in system @INC.
@ARGV == 2 or die "Usage: perl maint/build-portable.pl JSON-PP-source new-directory\n";
my ($source, $dest) = @ARGV;
my $root = "$FindBin::Bin/..";

# Unmodified files from makamaka/JSON-PP 4.19, commit
# a76d1fd40e5b092da4c880a5edb417e6f8443568. Retain the upstream POD.
my %expected = (
    'lib/JSON/PP.pm' => '621dcc8d4432825698bc551a34b1e221bfe34cfb590490bc9eed3734d1475f04',
    'lib/JSON/PP/Boolean.pm' => '840509cded15715932a04ac49c6d9fc27fff939a5ef7b1df11e26b2699d156ed',
);

sub verify {
    my ($base, $path) = @_;
    my $sha = Digest::SHA->new(256);
    $sha->addfile("$base/$path", 'b');
    die "Unexpected JSON::PP source: $path\n" unless $sha->hexdigest eq $expected{$path};
}
verify($source, $_) for keys %expected;
mkdir $dest or die "Cannot create $dest: $!\n";
open my $manifest, '<', "$root/MANIFEST" or die "$!";
while (my $line = <$manifest>) {
    my ($path) = split ' ', $line;
    next unless defined $path && $path =~ m{\A(?:lib/JQ/[\w/]+\.pm|bin/jq-lite|LICENSE)\z};
    make_path(dirname("$dest/$path"));
    copy("$root/$path", "$dest/$path") or die "Cannot copy $path: $!";
}
close $manifest or die "$!";
for my $path (sort keys %expected) {
    make_path(dirname("$dest/$path"));
    copy("$source/$path", "$dest/$path") or die "Cannot copy $path: $!";
    verify($dest, $path);
}
open my $notice, '>', "$dest/NOTICE" or die "$!";
print {$notice} <<'NOTICE';
Experimental portable jq-lite. Keep bin and lib together.
Use bin/jq-lite or perl -I/path/to/bundle/lib -MJQ::Lite in a dedicated process.
Do not copy the bundled JSON modules into system Perl directories.

JSON::PP 4.19, copyright 2007-2016 Makamaka Hannyaharamitu.
Distributed under the same terms as Perl itself. See lib/JSON/PP.pm
and lib/JSON/PP/Boolean.pm for full upstream notices.
https://github.com/makamaka/JSON-PP/tree/a76d1fd40e5b092da4c880a5edb417e6f8443568
NOTICE
close $notice or die "$!";
chmod 0755, "$dest/bin/jq-lite" or die "$!";
