use strict;
use warnings;
use Test::More;
use File::Temp qw(tempfile);
use IPC::Open3 qw(open3);
use Symbol qw(gensym);
use POSIX ();

my $bin = 'bin/jq-lite';
sub capture {
    my ($input, @args) = @_;
    my ($file, $path) = tempfile(UNLINK => 1);
    binmode($file, ':raw');
    print {$file} $input or die $!;
    close $file or die $!;
    my ($in, $out); my $err = gensym;
    my $pid = open3($in, $out, $err, $^X, $bin, '--json-lines', @args, $path);
    close $in;
    binmode($out, ':raw');
    local $/;
    my $stdout = <$out>; my $stderr = <$err>;
    waitpid($pid, 0);
    return [$? >> 8, defined($stdout) ? $stdout : '', defined($stderr) ? $stderr : ''];
}

for my $case (
    ['numbers and final record', "1\n2\n3", ['-c','.'], 0,"1\n2\n3\n",qr/^$/],
    ['CRLF', "1\r\n2\r\n", ['-c','.'],0,"1\n2\n",qr/^$/],
    ['boolean, null, number and string', "false\nnull\n0\n\"0\"\n", ['-c','.'],0,"false\nnull\n0\n\"0\"\n",qr/^$/],
    ['Unicode', "\"\xe6\x97\xa5\"\n", ['-c','.'],0,"\"\xe6\x97\xa5\"\n",qr/^$/],
    ['ASCII escaped', "\"\xe6\x97\xa5\"\n", ['-ac','.'],0,"\"\\u65e5\"\n",qr/^$/],
    ['raw strings', "\"a\\nb\"\n", ['-r','.'],0,"a\nb\n",qr/^$/],
    ['order of multiple results', "[1,2]\n[3,4]\n", ['-c','.[]'],0,"1\n2\n3\n4\n",qr/^$/],
    ['last emitted result', "1\nfalse\n", ['-ce','select(. == 1)'],0,"1\n",qr/^$/],
    ['false exit status', "1\nfalse\n", ['-ce','.'],1,"1\nfalse\n",qr/^$/],
    ['null exit status', "null\n", ['-ce','.'],1,"null\n",qr/^$/],
    ['empty output status', "1\n2\n", ['-ce','empty'],1,'',qr/^$/],
    ['empty stream', '', ['-c','.'],0,'',qr/^$/],
    ['empty stream status', '', ['-ce','.'],1,'',qr/^$/],
    ['malformed later record', "1\n{\n", ['-c','.'],4,"1\n",qr/^\[INPUT\]Invalid JSON on line 2:/],
    ['blank line', "1\n\n", ['-c','.'],4,"1\n",qr/^\[INPUT\]Invalid JSON on line 2:/],
    ['multiple values on line', "1 2\n", ['-c','.'],4,'',qr/^\[INPUT\]Invalid JSON on line 1:/],
    ['invalid query brackets', "1\n", ['-c','.['],2,'',qr/^\[COMPILE\]/],
    ['null input conflict', "1\n", ['-n','.'],5,'',qr/^\[USAGE\]/],
    ['query evaluation error', "1\n", ['-c','1/0'],3,'',qr/^\[RUNTIME\]/],
    ['argument variable', "1\n2\n", ['-c','--arg','v','hello','$v'],0,"\"hello\"\n\"hello\"\n",qr/^$/],
    ['explicit decoder', "1\n", ['-c','--use','JSON::PP','--debug','.'],0,"1\n",qr/^\[DEBUG\] Using JSON::PP\n$/],
    ['raw conflict', "1\n", ['-R','.'],5,'',qr/^\[USAGE\]/],
    ['slurp conflict', "1\n", ['-s','.'],5,'',qr/^\[USAGE\]/],
    ['YAML conflict', "1\n", ['--yaml','.'],5,'',qr/^\[USAGE\]/],
    ['alternative decoder conflict', "1\n", ['--use','JSON::XS','.'],5,'',qr/^\[USAGE\]/],
) {
    my ($name,$input,$args,$rc,$stdout,$stderr) = @$case;
    my $ret = capture($input,@$args);
    is_deeply([$ret->[0],$ret->[1], $ret->[2] =~ $stderr ? 1 : 0],
              [$rc,$stdout,1],$name) or diag($ret->[2]);
}
for my $n (8189,8190,8191,8192,8193,16381,16382,16383,24576) {
    my $row = '"' . ('x' x $n) . '"';
    is_deeply(capture("$row\n1\n",'-c','length'), [0,"$n\n1\n",''], "record of $n bytes across chunk boundaries");
}
SKIP: {
    skip 'Linux-specific read and write failure tests', 6 unless $^O eq 'linux' && -c '/dev/full';
    for my $case (
        ["1\n2\n",'-c','.'], ["null\n",'-c','.'],
        ["\"a\"\n",'-r','.'], ["{\"id\":1}\n",'.'],
        ["false\n",'-ce','.']
    ) {
        my ($data,@args) = @$case;
        my ($input,$path) = tempfile(UNLINK=>1);
        print {$input} $data; seek($input,0,0) or die $!;
        open my $full,'>','/dev/full' or die $!;
        my ($err,$epath) = tempfile(UNLINK=>1);
        my $pid = fork(); die $! unless defined $pid;
        if (!$pid) {
            open(STDIN,'<&',$input) or POSIX::_exit(126);
            open(STDOUT,'>&',$full) or POSIX::_exit(126);
            open(STDERR,'>&',$err) or POSIX::_exit(126);
            exec {$^X} $^X,$bin,'--json-lines',@args or POSIX::_exit(127);
        }
        waitpid($pid,0); my $rc = $? >> 8;
        seek($err,0,0) or die $!; local $/; my $stderr=<$err>;
        is_deeply([$rc,$stderr =~ /^\[RUNTIME\]Failed to write JSON Lines output:/ && $stderr !~ /Unable to flush stdout/ ? 1:0],[3,1],"write error @args");
    }
    open my $directory,'<','.' or die $!;
    my ($err,$epath) = tempfile(UNLINK=>1);
    my $pid = fork(); die $! unless defined $pid;
    if (!$pid) {
        open(STDIN,'<&',$directory) or POSIX::_exit(126);
        open(STDERR,'>&',$err) or POSIX::_exit(126);
        exec {$^X} $^X,$bin,'--json-lines','-c','.' or POSIX::_exit(127);
    }
    waitpid($pid,0); my $rc = $? >> 8;
    seek($err,0,0) or die $!; local $/; my $stderr=<$err>;
    is_deeply([$rc,$stderr =~ /^\[INPUT\]Failed to read JSON Lines input:/ ? 1:0],[4,1],'read failure is not EOF');
}
SKIP: {
    skip 'select on pipes unavailable on Windows', 2 if $^O eq 'MSWin32';
    my ($in,$out);my $err=gensym;
    my $pid=open3($in,$out,$err,$^X,$bin,'--json-lines','-c','.');
    select((select($in),$|=1)[0]);
    print {$in} "1\n";
    my $rin=''; vec($rin,fileno($out),1)=1;
    my $ready=select(my $rout=$rin,undef,undef,5);
    ok($ready>0,'emits before EOF');
    my $first='';
    sysread($out,$first,2) if $ready>0;
    close $in; waitpid($pid,0);
    is_deeply([$first,$? >> 8],["1\n",0],'result and exit status');
}
done_testing;
