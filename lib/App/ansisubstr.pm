package App::ansisubstr;
our $VERSION = "0.01";

use v5.14;
use warnings;

sub new {
    my $class = shift;
    bless {}, $class;
}

##
## Translate OFFSET and LENGTH of substr into a range within a text of
## WIDTH columns by the rules of Perl's substr.  Return (start, length),
## or nothing if the range is outside of the text.
##
sub range {
    my($width, $offset, $length) = @_;
    my $start = $offset < 0 ? $width + $offset : $offset;
    my $end = !defined $length ? $width
	    : $length < 0      ? $width + $length
	    :                    $start + $length;
    return if $start > $width;
    if ($start < 0) {
	return if $end < 0;
	$start = 0;
    }
    $end = $width if $end > $width;
    $end = $start if $end < $start;
    ($start, $end - $start);
}

1;
