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
        my $known = $memo->{Scalar::Util::refaddr($value)};
        last if defined($known) && $known <= $budget;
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
# Tail-copy a deep chain of ordinary, one-element arrays. Keep the same
# active-path markers until its terminating child has been fully validated.
sub copy_chain {
    no warnings 'recursion';
    my ($value, $seen, $depth, $id) = @_;
    my @ids = ($id);
    my ($copy, $tail_height);
    while (1) {
        my $child = $value->[0];
        if ($depth < 511 && ref($child) eq 'ARRAY' && !Scalar::Util::blessed($child)
                && !tied(@$child) && @$child == 1) {
            my $child_id = Scalar::Util::refaddr($child);
            if (!exists $seen->{$child_id}) {
                $seen->{$child_id} = undef;
                push @ids, $child_id;
                $value = $child;
                ++$depth;
                next;
            }
        }
        $copy = ref($child) ? JQ::Lite::_copy_data($child, $seen, $depth+1) : $child;
        my $kind=ref($copy);
        $tail_height=0 if !$kind || $kind eq 'JSON::PP::Boolean';
        $tail_height=1 if ($kind eq 'ARRAY' && !@$copy) || ($kind eq 'HASH' && !keys %$copy);
        last;
    }
    for my $key (reverse @ids) {
        $copy = [$copy];
        $seen->{$key} = $copy;
    }
    # An exactly known chain height gives a cheap proof for future reuse.
    # Only cache meaningful long chains to avoid per-node metadata.
    if (defined($tail_height) && @ids >= 16) {
        ($seen->{budget} ||= {})->{Scalar::Util::refaddr($copy)} = scalar(@ids) + $tail_height;
    }
    return $copy;
}
1;
