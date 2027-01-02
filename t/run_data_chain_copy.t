use strict;use warnings;use Test::More;use JQ::Lite;use Scalar::Util qw(refaddr);
my $j=JQ::Lite->new;
sub wrap {my($v,$n)=@_;$v=[$v] for 1..$n;return $v}
my $c=[];push @$c,$c;my $root=wrap($c,128);
eval{$j->run_data($root,'.')};isa_ok($@,'JQ::Lite::Error::Input');like("$@",qr/Cyclic Perl data/,'deep cycle still detected');pop @$c;
my $bad=wrap(bless([], 'ARRAY'),128);eval{$j->run_data($bad,'.')};isa_ok($@,'JQ::Lite::Error::Input');
my $t=[];tie @$t,'TieChain';$root=wrap($t,128);
my($copy)=$j->run_data($root,'.');$copy=$copy->[0] for 1..128;
is_deeply($copy,[7],'tied array fallback still works');
isnt(refaddr($copy),refaddr($t),'tied source not retained');
done_testing;
package TieChain;
sub TIEARRAY {bless {},$_[0]}
sub FETCHSIZE {1}
sub FETCH {7}
