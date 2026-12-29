use strict;
use warnings;
use Test::More;
use JSON::PP ();
use Encode qw(encode);
use IPC::Open3 qw(open3);
use Symbol qw(gensym);
use FindBin;
use File::Spec;

# The distribution test suite must remain independent of upstream jq.
plan skip_all => 'Set JQ_DIFFERENTIAL=1 to compare against jq 1.7'
    unless $ENV{JQ_DIFFERENTIAL};

my $jq_bin  = $ENV{JQ_BIN} || 'jq';
my $lib_dir = File::Spec->catdir($FindBin::Bin, '..', 'lib');
my $lite_bin = $ENV{JQ_LITE_BIN} || File::Spec->catfile($FindBin::Bin, '..', 'bin', 'jq-lite');
my $fixtures = File::Spec->catfile($FindBin::Bin, 'data', 'jq-differential.jsonl');
# Fixtures and subprocess streams contain UTF-8 bytes, including Latin-1
# characters that Perl would otherwise print as single-byte values.
my $json = JSON::PP->new->allow_nonref->canonical->utf8;

# CLI fixture options are deliberately a small, explicit subset. Consume
# variable-binding operands before identifying null-input switches: "-n"
# can also be an ordinary string supplied via --arg.
sub fixture_uses_null_input {
    my (@args) = @_;
    my $null_input = 0;
    while (@args) {
        my $option = shift @args;
        if ($option eq '-n' || $option eq '--null-input') {
            $null_input = 1;
        }
        elsif ($option =~ /\A(?:--arg|--argjson|--rawfile|--slurpfile)\z/) {
            die "Missing operands for $option" if @args < 2;
            splice @args, 0, 2;
        }
        else {
            die "Unsupported fixture CLI option: $option";
        }
    }
    return $null_input;
}

sub fixture_stdin {
    my ($case, $null_input) = @_;
    if ($null_input) {
        die "Null-input fixture must use JSON null without raw input or slurp"
            if defined($case->{input}) || $case->{raw_input} || $case->{slurp};
        # jq -n does not read stdin and can exit before the parent writes.
        return '';
    }
    return $case->{raw_input} ? encode('UTF-8', $case->{input})
        : $json->encode($case->{input}) . "\n";
}

sub run_command {
    my ($cmd, $input) = @_;
    my $err = gensym;
    my $pid = open3(my $in, my $out, $err, @$cmd);
    if (defined $input && length $input) {
        local $SIG{PIPE} = 'IGNORE';
        print {$in} $input or die "Could not write command stdin: $!";
    }
    close $in;
    my $stdout = do { local $/; <$out> };
    my $stderr = do { local $/; <$err> };
    close $out;
    close $err;
    waitpid($pid, 0);
    return {
        rc     => ($? >> 8),
        stdout => defined($stdout) ? $stdout : '',
        stderr => defined($stderr) ? $stderr : '',
    };
}

# External jq-lite output is captured by run_command(), so a successful
# subprocess warning never reaches the surrounding CI stderr gate unless
# the differential test checks that captured stream explicitly.
sub successful_run_has_stderr {
    my ($result) = @_;
    return $result->{rc} == 0 && length($result->{stderr}) > 0;
}

# Exercise the subprocess capture path without letting the intentional
# warning leak into the parent process's stderr (which CI must keep clean).
my $warning_probe = run_command([
    $^X, '-we',
    'warn "intentional child stderr probe\\n"; print "ok\\n";',
], '');
is($warning_probe->{rc}, 0, 'warning probe child exits successfully');
is($warning_probe->{stdout}, "ok\n",
    'warning probe still returns its successful stdout');
ok(successful_run_has_stderr($warning_probe),
    'warning on successful child is visible to the differential gate');
ok(!successful_run_has_stderr({
    rc => 3, stderr => "[RUNTIME] intentional failure\n"
}), 'expected runtime-error stderr is not classified as success warning');

sub result_kind {
    my ($result, $lite) = @_;
    return 'ok' if $result->{rc} == 0;
    return 'runtime-error' if $lite && $result->{rc} == 3;
    # jq 1.7 emits nonzero on runtime failures; do not compare its
    # numeric exit code or diagnostic wording to jq-lite's CLI contract.
    return 'runtime-error' if !$lite && $result->{rc} == 5;
    return 'other-error';
}

sub canonical_output {
    my ($result) = @_;
    my @values;
    for my $line (split /\n/, $result->{stdout}) {
        next unless $line =~ /\S/;
        push @values, $json->encode($json->decode($line));
    }
    return \@values;
}

my $version = eval { run_command([$jq_bin, '--version'], '') };
BAIL_OUT('jq is required when JQ_DIFFERENTIAL=1: ' . $@) if $@;
BAIL_OUT('Require jq 1.7.x; found ' . $version->{stdout})
    unless $version->{rc} == 0 && $version->{stdout} =~ /^jq-1\.7(?:\.\d+)?\s*$/;

# Exercise the actual argument classification and stream construction, not
# merely equality of two possibly empty CLI output streams.
is(fixture_stdin({ input => undef }, fixture_uses_null_input('-n')), '',
    'short null-input option sends no stdin');
is(fixture_stdin({ input => undef }, fixture_uses_null_input('--null-input')), '',
    'long null-input option sends no stdin');
is(fixture_stdin({ input => undef }, fixture_uses_null_input()), "null\n",
    'ordinary JSON null is still sent to stdin');
is(fixture_stdin({ input => 42 }, fixture_uses_null_input('--arg', 'doc', '-n')), "42\n",
    'literal -n option operand does not suppress JSON stdin');
is(fixture_uses_null_input('--rawfile', 'doc', '-n', '--null-input'), 1,
    'null-input switch after binding operands is detected');
ok(!eval { fixture_uses_null_input('--arg', 'doc'); 1 },
    'incomplete binding is rejected');
ok(!eval { fixture_uses_null_input('--unknown'); 1 },
    'unsupported fixture option is rejected rather than guessed');
ok(!eval { fixture_stdin({ input => 42 }, 1); 1 },
    'null-input fixture cannot silently discard non-null JSON');
for my $command ([$jq_bin], [$^X, '-I' . $lib_dir, $lite_bin]) {
    my $probe = run_command([@$command, '-c', '--arg', 'doc', '-n',
        '--', '[., $doc]'], fixture_stdin({ input => 42 },
            fixture_uses_null_input('--arg', 'doc', '-n')));
    is($probe->{rc}, 0, 'literal argument subprocess exits successfully');
    is($probe->{stdout}, "[42,\"-n\"]\n", 'literal argument and JSON input both survive');
    is($probe->{stderr}, '', 'literal argument subprocess has no stderr');
}

open my $fh, '<', $fixtures or BAIL_OUT("Cannot read $fixtures: $!");
my %seen;
my $line_no = 0;
while (my $line = <$fh>) {
    ++$line_no;
    next if $line =~ /^\s*(?:#|$)/;
    my $case = eval { $json->decode($line) };
    BAIL_OUT("Invalid fixture JSON at line $line_no: $@") if $@;
    for my $field (qw(name input filter status expected)) {
        BAIL_OUT("Fixture line $line_no missing '$field'")
            unless exists $case->{$field};
    }
    BAIL_OUT("Duplicate fixture name: $case->{name}") if $seen{$case->{name}}++;
    BAIL_OUT("Invalid fixture status: $case->{status}")
        unless $case->{status} =~ /\A(?:compatible|planned|known-difference|unsupported)\z/;
    BAIL_OUT("Invalid fixture expected: $case->{expected}")
        unless $case->{expected} =~ /\A(?:ok|runtime-error)\z/;

    if ($case->{status} eq 'unsupported') {
        pass("$case->{name}: unsupported feature explicitly tracked (not compared)");
        next;
    }

    # Raw text fixtures cover the public CLI input boundary as well as JSON.
    BAIL_OUT("Raw fixture $case->{name} needs scalar text input")
        if $case->{raw_input} && (!defined($case->{input}) || ref($case->{input}));
    my $cli_args = $case->{cli_args} || [];
    BAIL_OUT("Fixture $case->{name} needs a scalar CLI argument array")
        if ref($cli_args) ne 'ARRAY' || grep { !defined($_) || ref($_) } @$cli_args;
    my @input_args = $case->{raw_input} ? ('-R') : ();
    push @input_args, '-s' if $case->{raw_input} && $case->{slurp};
    push @input_args, map { encode('UTF-8', $_) } @$cli_args;
    my $input = eval { fixture_stdin($case, fixture_uses_null_input(@$cli_args)) };
    BAIL_OUT("Invalid CLI input for $case->{name}: $@") if $@;
    my $jq = run_command([$jq_bin, '-c', @input_args, '--', $case->{filter}], $input);
    my $lite = run_command([$^X, '-I' . $lib_dir, $lite_bin, '-c', @input_args, '--', $case->{filter}], $input);
    my $jq_kind = result_kind($jq, 0);
    my $lite_kind = result_kind($lite, 1);

    # Gate every successful jq-lite invocation, including intentionally
    # non-gating jq-difference fixtures. A runtime-error's [RUNTIME]
    # diagnostic is expected and must remain available to the caller.
    if ($lite->{rc} == 0) {
        ok(!successful_run_has_stderr($lite),
            "$case->{name}: successful jq-lite child has no stderr")
            or diag("unexpected successful jq-lite stderr: $lite->{stderr}");
    }

    if ($case->{status} ne 'compatible') {
        is($jq_kind, $case->{expected}, "$case->{name}: upstream reference outcome");
        pass("$case->{name}: $case->{status} (jq-lite non-gating)");
        my $match = $jq_kind eq $lite_kind;
        if ($match && $jq_kind eq 'ok') {
            my $jq_out = eval { canonical_output($jq) };
            my $jq_error = $@;
            my $lite_out = eval { canonical_output($lite) };
            my $lite_error = $@;
            $match = !$jq_error && !$lite_error
                && join("\n", @$jq_out) eq join("\n", @$lite_out);
        }
        # An intentional known-difference is TAP information, not a
        # warning: keep it visible on stdout for the clean-stderr CI gate.
        note("$case->{name}: " . ($match ? 'now matches jq; review fixture status' : 'difference remains'));
        next;
    }

    is($jq_kind, $case->{expected}, "$case->{name}: upstream outcome");
    is($lite_kind, $case->{expected}, "$case->{name}: jq-lite outcome")
        or diag("jq-lite stderr: $lite->{stderr}");
    if ($jq_kind eq 'ok' && $lite_kind eq 'ok') {
        my $jq_out = eval { canonical_output($jq) };
        my $jq_decode_err = $@;
        my $lite_out = eval { canonical_output($lite) };
        my $lite_decode_err = $@;
        ok(!$jq_decode_err && !$lite_decode_err, "$case->{name}: valid compact JSON output")
            or diag("jq: $jq_decode_err; jq-lite: $lite_decode_err");
        is_deeply($lite_out, $jq_out, "$case->{name}: ordered JSON results")
            unless $jq_decode_err || $lite_decode_err;
    }
}
close $fh;
done_testing;
