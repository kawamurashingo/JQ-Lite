use strict;
use warnings;
use Test::More tests => 8;
use JQ::Lite;

# A tied FETCH may compute a different value each time. Copy the value
# already fetched for the ref check; never read the input slot twice.
my $jq = JQ::Lite->new;
for my $reference (0, 1) {
    my @a;
    my $a = tie @a, 'CountingArray', $reference;
    my ($ac) = $jq->run_data(\@a, '.');
    is_deeply($ac, [$reference ? [1] : 1], 'array preserves first fetch');
    is($a->{n}, 1, 'array slot fetched once');

    my %h;
    my $h = tie %h, 'CountingHash', $reference;
    my ($hc) = $jq->run_data(\%h, '.');
    is_deeply($hc, { x => ($reference ? [1] : 1) }, 'hash preserves first fetch');
    is($h->{n}, 1, 'hash slot fetched once');
}

package CountingArray;
sub TIEARRAY { bless { n => 0, reference => $_[1] }, $_[0] }
sub FETCHSIZE { 1 }
sub FETCH {
    my $n = ++$_[0]{n};
    return $_[0]{reference} ? [$n] : $n;
}

package CountingHash;
sub TIEHASH { bless { n => 0, reference => $_[1] }, $_[0] }
sub FIRSTKEY { 'x' }
sub NEXTKEY { undef }
sub FETCH {
    my $n = ++$_[0]{n};
    return $_[0]{reference} ? [$n] : $n;
}
