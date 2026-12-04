#!/usr/bin/perl -w
use strict;
#@ @I { escaped into Lout }
my $x = "interp $y and \"q\"";   # comment
my @a = qw(a b c); my %h = (k => 'v\'s');
print STDOUT `ls -l`, q{brace {nested} q}, qq/slash/;
if ($x =~ m/^a.*b$/i && $x !~ /c\/d/) { s/foo/bar/g; tr/a-z/A-Z/; }
split /,/, $x; y/a/b/;
print <<EOT;
here document $x
EOT
print <<"END", <<'EOF2';
double $x
END
single $x
EOF2
$_ = -e $file ? 1 : 0; @ARGV; $#a; ${x}; &f(1); $h{k}->[0]
__END__
this is ignored
