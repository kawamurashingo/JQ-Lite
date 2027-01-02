use strict; use warnings; use Test::More; use JQ::Lite; use Scalar::Util qw(refaddr);
my $j=JQ::Lite->new;
sub chain {my ($n,$v)=@_; $v=[] unless defined $v; $v=[$v] for 2..$n; return $v;}
for my $len (500..515) {
 my $v=chain($len);
 for my $d (1,2,3,5,10,12) {
   my $tail=$v; $tail=[$tail] for 1..($d-1); my $root=[$v,$tail];
   my $ok=eval {$j->run_data($root,'.');1};
   is($ok?1:0,$len+$d<=512?1:0,"shared chain length=$len depth=$d");
   isa_ok($@,'JQ::Lite::Error::Input') unless $ok;
 }
}
srand(42);
for my $i (1..180) {
 my $n=450+int(rand(180));my @nodes=([]);my @height=(1);
 for my $k (1..$n) {
   my @idx=($k-1); push @idx,int(rand($k)) if rand()<0.4;
   push @idx,int(rand($k)) if rand()<0.08;
   my $h=0;for(@idx){$h=$height[$_] if $height[$_]>$h}
   my @children=@nodes[@idx];
   my $v=$k%4 ? [@children] : {map{("k".$_=>$children[$_])} 0..$#children};
   push @nodes,$v;push @height,1+$h;
 }
 # Force shallow shared references to be visited before the deep chain.
 my ($idx1,$idx2)=(int(rand($n)),$n);
 my $root=[$nodes[$idx1],$nodes[$idx2]];
 my $h=1+($height[$idx1]>$height[$idx2]?$height[$idx1]:$height[$idx2]);
 my $ok=eval {$j->run_data($root,'.');1};
 is($ok?1:0,$h<=512?1:0,"DAG oracle $i height=$h");
}
my $v=chain(510);my $r=[$v,[$v]];
my($copy)=$j->run_data($r,'.');
is(refaddr($copy->[0]),refaddr($copy->[1][0]),'shared copy preserved');
isnt(refaddr($copy->[0]),refaddr($v),'caller copy not retained');
done_testing;
