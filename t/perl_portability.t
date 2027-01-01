use strict;
use warnings;
use Test::More tests => 12;
use JQ::Lite;

my $jq = JQ::Lite->new;
is_deeply([$jq->run_query('{"a":0}', '.a // 1')], [0], 'zero is defined');
is_deeply([$jq->run_query('{"a":false}', '.a // 1')], [1], 'false uses fallback');
is_deeply([$jq->run_query('null', '"https://example.org"')], ['https://example.org'], 'quoted URL');
is_deeply([$jq->run_query('null', '"a\\"//b"')], ['a"//b'], 'escaped quote');
is_deeply([$jq->run_query('{"a":[0,1,2,3]}', '[.a[(1+1):3]]')], [[[2]]], 'recursive addition in a bound');
is_deeply([$jq->run_query('null', '[.a[(1+1):3]]')], [[undef]], 'null root');
is_deeply([$jq->run_query('5', '. == (10 - (3 + 2))')], [JSON::PP::true], 'nested operands');
is_deeply([$jq->run_query('{"a":false}', '[.a == null // if true then .a else null end == null]')],
    [[JSON::PP::false]], 'conditional comparison');
eval { $jq->run_query('{"a":[{"b":5}]}', '[.a[0:("1")?][0]."b"]') };
my $error = $@;
isa_ok($error, 'JQ::Lite::Error::Evaluation');
isa_ok($error, 'JQ::Lite::Error');
is_deeply([$jq->run_query('{"a":"\\u6771"}', '.a')], [chr(0x6771)], 'Unicode escape');
is_deeply([$jq->run_query('{"a":[1,2]}', '.a[]')], [1,2], 'ordered results after an exception');
