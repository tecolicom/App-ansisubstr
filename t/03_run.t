use v5.14;
use warnings;
use utf8;
use open IO => ':utf8', ':std';

use Test::More;
use lib '.';
use t::Util;

test option => q(4 0 X),               stdin => "あいうえお\n", expect => "あいXうえお\n";
test option => q(-4),                  stdin => "abcdefgh\n",   expect => "efgh\n";
test option => q(-4 2 -- -x),          stdin => "abcdefgh\n",   expect => "abcd-xgh\n";
test option => q(0 0 -- -x),           stdin => "ab\n",         expect => "-xab\n";
test option => q(1 0 X -p),            stdin => "ab\n",         expect => "aXb\n";
test option => q(--splitwide='<>' 5 2), stdin => "あいうえお\n", expect => "><\n";
test option => q(--splitwide=: 5 2),   stdin => "あいうえお\n", expect => "::\n";
test option => q(--splitwide= 5 2),    stdin => "あいうえお\n", expect => "◗◖\n";
test option => q(--splitwide=NBSP 5 2), stdin => "あいうえお\n", expect => "\N{NO-BREAK SPACE}\N{NO-BREAK SPACE}\n";
test option => q(--splitwide='LEFT HALF BLACK CIRCLE,BLACK CIRCLE' 5 2), stdin => "あいうえお\n", expect => "●◖\n";
test option => q(20 0 X),              stdin => "ab\ncd",       expect => "ab\ncd";
test option => q(-p 4 0 X),            stdin => "ab\n",         expect => "ab  X\n";
test option => q(9),                   stdin => "abc\n",        expect => "\n";
test option => q(1 1 X),               stdin => "ab\ncd",       expect => "aX\ncX";
test option => q(0 0 X),               stdin => "\n",           expect => "X\n";
test option => q(4 0 X),               stdin => "abcd\r\n",     expect => "abcdX\r\n";
test option => q(-1 1 X),              stdin => "abcd\r\n",     expect => "abcX\r\n";

for my $args ([], ['a'], [1, 2, 3, 4], ['--undefined', 1], [0, 0, '-x'], [1, 'b'], ['--splitwide=NO SUCH NAME', 1]) {
    is ansisubstr(@$args)->setstdin("abc\n")->run->status, 2, "status 2: @$args";
}

{
    my $r = ansisubstr(0, 1, 'X')->setstdin("ok\n")->run;
    is $r->status, 0, "status 0";
}

{
    # invalid UTF-8 is passed through with a warning
    open my $fh, '>:raw', "t/invalid.tmp" or die;
    print $fh "\xff\nab\n";
    close $fh;
    open my $p, '-|:raw', "$^X -Ilib script/ansisubstr 0 0 X < t/invalid.tmp 2>/dev/null" or die;
    my $out = do { local $/; <$p> };
    close $p;
    is $?, 0, "invalid UTF-8: status 0";
    is $out, "\xff\nXab\n", "invalid UTF-8: passed through";
    unlink "t/invalid.tmp";
}

done_testing;
