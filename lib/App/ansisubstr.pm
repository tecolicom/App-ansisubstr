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

use charnames ":full";
use Text::ANSI::Fold qw(ansi_fold);

sub ansi_width { (ansi_fold($_[0], -1))[2] }

##
## Apply substr to TEXT by screen columns.  Return the part in the
## range, or the whole text with the range replaced if REPLACEMENT is
## given.  Return undef if the range is outside of the text.
##
sub ansi_substr_line {
    my($text, $offset, $length, $replacement, %opt) = @_;
    my $width = ansi_width($text);
    if ($opt{pad} and $offset > $width) {
	$text .= ' ' x ($offset - $width);
	$width = $offset;
    }
    my($start, $len) = range($width, $offset, $length) or return undef;
    my $fold = Text::ANSI::Fold->new(
	splitwide => 1,
	lefthalf  => $opt{lefthalf}  // "\N{LEFT HALF BLACK CIRCLE}",
	righthalf => $opt{righthalf} // "\N{RIGHT HALF BLACK CIRCLE}",
    );
    my @part = map $_ // '',
	($fold->text($text)->chops(width => [ $start, $len, -1 ]))[0..2];
    defined $replacement ? join('', $part[0], $replacement, $part[2]) : $part[1];
}

1;
