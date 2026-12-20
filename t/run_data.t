use strict;
use warnings;
use Test::More;
use JQ::Lite;
use JSON::PP ();

my $jq = JQ::Lite->new(vars => { wanted => 7 });
my $json = '{"users":[{"name":"Ada","id":7},{"name":"Tom","id":8}],"ok":false,"n":null}';
my $data = JSON::PP->new->decode($json);
for my $filter ('.', '.users[].name', '.ok', '.n', 'empty', '$wanted',
                '.users[] | select(.id == 7) | .name', '.users[0].name = "Bob"') {
    is_deeply([$jq->run_data($data, $filter)], [$jq->run_query($json, $filter)],
        "matches text API for $filter");
}
is_deeply($data, JSON::PP->new->decode($json), 'assignment leaves input unchanged');
my ($copy) = $jq->run_data($data, '.');
$copy->{users}[0]{name} = 'changed';
is($data->{users}[0]{name}, 'Ada', 'identity result owns nested containers');
is_deeply([$jq->run_data(undef, '.')], [undef], 'null is one result');
is_deeply([$jq->run_data('{"a":1}', '.')], ['{"a":1}'], 'no implicit JSON decoding');
is_deeply([$jq->run_data(42, '.')], [42], 'number');
is_deeply([$jq->run_data('42', 'type')], ['string'], 'numeric string retains type');
is_deeply([$jq->run_data([1,2], '.[]')], [1,2], 'ordered array stream');
is_deeply([$jq->run_data(JSON::PP::true, 'type')], ['boolean'], 'boolean');
my $shared = [1];
is_deeply([$jq->run_data([$shared,$shared], '.[] | .[]')], [1,1], 'shared child');
my $boundary = $shared;
$boundary = [$boundary] for 1..510;
my ($boundary_copy) = $jq->run_data([$shared, $boundary], '.');
my $deepest = $boundary_copy->[1];
$deepest = $deepest->[0] for 1..510;
is($deepest, $boundary_copy->[0], '512 containers are permitted and sharing is preserved');
isnt($deepest, $shared, 'boundary result does not retain caller references');
my $cycle = [];
push @$cycle, $cycle;
my $deep = [];
$deep = [$deep] for 1..512;
for my $bad ($cycle, $deep, { nested => [sub {}] }, bless({}, 'Example'), \'scalar') {
    eval { $jq->run_data($bad, '.') };
    isa_ok($@, 'JQ::Lite::Error::Input');
}
pop @$cycle;
eval { $jq->run_data({}, '.foo |') };
isa_ok($@, 'JQ::Lite::Error::Parse');
eval { $jq->run_data({}, '1/0') };
isa_ok($@, 'JQ::Lite::Error::Evaluation');
is_deeply([$jq->run_data({}, '$wanted')], [7], 'reusable after errors');
done_testing;
