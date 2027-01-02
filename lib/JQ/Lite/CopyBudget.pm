package JQ::Lite::CopyBudget;
use strict;
use warnings;
use JQ::Lite::Error ();
use Scalar::Util ();
sub verify {
    no warnings 'recursion';
    my ($value, $budget, $memo) = @_;
    my $start = Scalar::Util::refaddr($value);
    my $initial = $budget;
    return if exists($memo->{$start}) && $memo->{$start} <= $budget;
    while (1) {
        die JQ::Lite::Error::Input->new(message => 'Data exceeds 512 nested containers')
            if $budget-- <= 0;
        my $kind=ref($value);
        # Walk a one-child chain without recursive frames or height entries.
        if ($kind eq 'ARRAY' && @$value == 1) {
            my $child=$value->[0];
            my $k=ref($child);
            last unless $k eq 'ARRAY' || $k eq 'HASH';
            $value=$child;
            next;
        }
        my @children=grep { my $k=ref($_); $k eq 'ARRAY' || $k eq 'HASH' }
            ($kind eq 'ARRAY' ? @$value : values %$value);
        last unless @children;
        if (@children==1) { $value=$children[0]; next; }
        # Branch-node memo prevents expansion of shared DAG branches.
        my $id=Scalar::Util::refaddr($value);
        if (!exists($memo->{$id}) || $memo->{$id} > $budget+1) {
            verify($_,$budget,$memo) for @children;
            $memo->{$id}=$budget+1;
        }
        last;
    }
    $memo->{$start}=$initial;
    return;
}
1;
